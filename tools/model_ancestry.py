#!/usr/bin/env python3
"""Does one published model carry another's weights? Compares small samples over HTTP; downloads no whole file.

    tools/model_ancestry.py CHILD PARENT [PARENT ...] [--json OUT]        names as on Hugging Face, e.g. Qwen/Qwen4-35B-A3B

For each parent: the weight names both have, the similarity of sampled pieces part by part, and for every layer of the child the parent layer it
resembles most (so repeated, dropped or moved layers show). Mismatched layers of the same pair serve as the control: two models of one shape that were
trained separately look as different as two wrong layers do.
What it cannot see: a model trained on another's ANSWERS, a parent with another shape, or weights published only in compressed form (GGUF, EXL3, FP8).
It says what the samples show, not who did what or why. Needs numpy; only unpacked safetensors (BF16, F16, F32)."""
import argparse, collections, json, re, statistics, struct, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
import numpy as np

N = 65536                                                                   # bytes read from the middle of a tensor
LAYER = re.compile(r"^(.*?\.?(?:layers|blocks|h)\.)(\d+)\.(.+)$")


def fetch(url, a=None, b=None):
    for left in (3, 2, 1, 0):
        try:
            q = urllib.request.Request(url, headers={} if a is None else {"Range": f"bytes={a}-{b - 1}"})
            with urllib.request.urlopen(q, timeout=30) as r:
                d = r.read() if a is None else r.read(b - a)
            if a is not None and len(d) != b - a: raise OSError("short read")
            return d
        except urllib.error.HTTPError as e:
            if e.code in (401, 403, 404) or not left: raise
        except OSError:
            if not left: raise


class Model:
    def __init__(self, name):
        self.name, self.base, self.heads = name, f"https://huggingface.co/{name}", {}
        try: self.files = json.loads(fetch(f"{self.base}/raw/main/model.safetensors.index.json"))["weight_map"]
        except urllib.error.HTTPError as e:
            if e.code != 404: raise
            self.files = {k: "model.safetensors" for k in self.head("model.safetensors")[1] if k != "__metadata__"}
        try: card = fetch(f"{self.base}/raw/main/README.md").decode(errors="replace")
        except urllib.error.HTTPError: card = ""
        m = re.match(r"(?s)^---\n(.*?)\n---", card); m = re.search(r"(?m)^base_model:[ \t]*((?:\S.*)|(?:\n(?:[ \t]*- .*\n?)+))", m.group(1) + "\n") if m else None
        self.says = " ".join(m.group(1).split()).replace("- ", "") if m else None

    def head(self, f):
        if f not in self.heads:
            u = f"{self.base}/resolve/main/{f}"; n = struct.unpack("<Q", fetch(u, 0, 8))[0]; self.heads[f] = (8 + n, json.loads(fetch(u, 8, 8 + n)))
        return self.heads[f]

    def shape(self, t): return self.head(self.files[t])[1][t]["shape"]

    def piece(self, t):
        off, h = self.head(self.files[t]); i = h[t]; a, b = i["data_offsets"]; a += (b - a) // 2 // 4096 * 4096 if b - a > 2 * N else 0
        if i["dtype"] not in ("BF16", "F16", "F32"): raise ValueError(f"{i['dtype']} weights are not read")
        d = fetch(f"{self.base}/resolve/main/{self.files[t]}", off + a, off + min(b, a + N))
        x = (np.frombuffer(d, np.uint16).astype(np.uint32) << 16).view(np.float32) if i["dtype"] == "BF16" else np.frombuffer(d, np.float16 if i["dtype"] == "F16" else np.float32)
        return x.astype(np.float64)


def alike(x, y):
    n = min(len(x), len(y)); x, y = x[:n], y[:n]; return float(x @ y / (np.linalg.norm(x) * np.linalg.norm(y) + 1e-30)), float(np.mean(x == y))


def part(t):
    return ("image or sound part" if re.search(r"visual|vision|audio", t) else "drafter" if re.search(r"(^|\.)mtp|nextn", t) else "lookup table" if "ngram" in t
            else "layers" if LAYER.match(t) else "word table and output")


def compare(c, p, pool):
    both = [t for t in c.files if t in p.files]; out = {"parent": p.name, "names_child": len(c.files), "names_parent": len(p.files), "names_shared": len(both)}
    L = collections.defaultdict(dict); P = collections.defaultdict(set)
    for t in c.files:
        m = LAYER.match(t)
        if m and part(t) == "layers" and t.endswith("weight") and not re.search(r"norm|expert(s|)\.\d|conv", t): L[m[1], m[3]][int(m[2])] = t
    for t in p.files:
        m = LAYER.match(t)
        if m: P[m[1], m[3]].add(int(m[2]))
    kinds = sorted((k for k in L if k in P), key=lambda k: (-len(L[k]), "mlp" not in k[1], k[1]))[:2]
    if not kinds: return out | {"verdict": "no layers with the same names: nothing to compare"}
    list(pool.map(lambda x: x[0].head(x[1]), {(m, f) for m in (c, p) for f in m.files.values()}))   # all file headers first, in parallel
    rest = collections.defaultdict(list)
    for t in both:
        if part(t) != "layers" and t.endswith("weight") and "norm" not in t: rest[part(t)].append(t)
    want = {(c, L[k][n]) for k in kinds for n in L[k]} | {(p, f"{k[0]}{n}.{k[1]}") for k in kinds for n in P[k]}
    pick = {k: [v[i * (len(v) - 1) // 4] for i in range(5)] if len(v) > 5 else v for k, v in rest.items()}; want |= {(m, t) for v in pick.values() for t in v for m in (c, p)}
    want = list(want); got = dict(zip(want, pool.map(lambda x: x[0].piece(x[1]), want)))
    best, right, wrong = {}, [], []
    for k in kinds:
        for n, t in L[k].items():
            if c.shape(t)[1:] != p.shape(f"{k[0]}{min(P[k])}.{k[1]}")[1:]: continue
            s = sorted(((alike(got[c, t], got[p, f"{k[0]}{m}.{k[1]}"])[0], m) for m in P[k]), reverse=True); right.append(s[0][0]); wrong += [abs(a) for a, _ in s[1:]]; best.setdefault(n, []).append(s[0])
    if not right: return out | {"verdict": "same names, but other shapes: no weights to compare"}
    out["layer_map"] = {n: max(v)[1] for n, v in sorted(best.items())}; agree = sum(len({m for _, m in v}) == 1 for v in best.values()) / len(best)
    out |= {"layers_best_median": statistics.median(right), "layers_best_lowest": min(right), "wrong_layers_median": statistics.median(wrong), "kinds_agree_on_layer": agree}
    out["parts"] = {k: {"similarity": statistics.median(a[0] for a in r), "identical": statistics.mean(a[1] for a in r)} for k, v in pick.items() if (r := [alike(got[c, t], got[p, t]) for t in v if c.shape(t) == p.shape(t)])}
    gap = out["layers_best_median"] - out["wrong_layers_median"]
    out["verdict"] = ("inherited: its layers match this parent's" if out["layers_best_median"] > 0.9 and gap > 0.3 and agree > 0.9 else "no inherited layers seen" if out["layers_best_median"] < 0.5 and agree < 0.5
                      else "unclear: partly alike, read the numbers")
    return out


def runs(m):   # {0: 0, 1: 1, 2: 1} -> "0-1 = 0-1, 2 = 1"
    o = []
    for n, k in m.items():
        if o and n == o[-1][1] + 1 and k == o[-1][3] + 1: o[-1][1], o[-1][3] = n, k
        else: o.append([n, n, k, k])
    f = lambda a, b: f"{a}" if a == b else f"{a}-{b}"; return ", ".join(f"{f(a, b)} = {f(x, y)}" for a, b, x, y in o)


def main():
    a = argparse.ArgumentParser(); a.add_argument("child"); a.add_argument("parents", nargs="+"); a.add_argument("--json"); a = a.parse_args(); res = []
    with ThreadPoolExecutor(12) as pool:
        c = Model(a.child); print(f"{c.name}\n  its page names as base: {c.says or 'nothing'}")
        for q in a.parents:
            r = compare(c, Model(q), pool); res.append(r); print(f"against {q}\n  {r['verdict']}\n  weight names shared: {r['names_shared']} of {r['names_child']} (parent has {r['names_parent']})")
            if "layer_map" in r:
                print(f"  layers: best match {r['layers_best_median']:.4f} (lowest {r['layers_best_lowest']:.4f}), wrong layers {r['wrong_layers_median']:.4f}"); m = r["layer_map"]
                if r["verdict"].startswith("inherited"): print(f"  layer map, child = parent: {runs(m)}")
                for k, v in r["parts"].items(): print(f"  {k}: similarity {v['similarity']:.4f}, {100 * v['identical']:.0f} % identical values")
    if a.json: json.dump({"child": c.name, "says": c.says, "against": res}, open(a.json, "w"), indent=1)


if __name__ == "__main__": main()
