#!/usr/bin/env python3
"""Multi-step puzzles with the written thinking taken away (PREREG_PUZZLES.md). Usage:
  puzzles.py make SEED PER_CELL OUT.jsonl      puzzles.py run URL ITEMS OUT.jsonl [--think] [--first N] [--par P]      puzzles.py score OUT.jsonl... [--json F]
Two kinds, answers computed by the generator: CHAIN (n small sums in a row) and ARROWS (follow n pointers among 10 names, listed in random order).
Without --think the reply is held to a bare number or a bare name by a grammar, so nothing can be worked out on the page. One row per item, flushed; a re-run skips finished ids."""
import json, os, random, re, sys, time, urllib.request
from concurrent.futures import ThreadPoolExecutor
NAMES = ["Anna", "Ben", "Carl", "Dora", "Emil", "Fay", "Gus", "Hana", "Ivan", "Jane"]; STEPS = (1, 2, 3, 4, 6, 8)


def chain(rng, n):
    while True:
        v = s = rng.randint(2, 20); T = []
        for _ in range(n):
            op = rng.choice("+-*"); a = rng.randint(2, 9) if op != "*" else rng.randint(2, 3)
            v = v + a if op == "+" else v - a if op == "-" else v * a; T.append({"+": f"Add {a}.", "-": f"Subtract {a}.", "*": f"Multiply by {a}."}[op])
            if not 1 <= v <= 99: break
        else:
            if v != s: return f"Start with {s}. {' '.join(T)} What number do you have now? Reply with only the number.", str(v)


def arrows(rng, n):
    c = rng.sample(NAMES, 10); L = [f"{c[i]} points to {c[(i + 1) % 10]}." for i in range(10)]; rng.shuffle(L)
    return f"{' '.join(L)} Start at {c[0]} and follow the pointers {n} time{'s' * (n > 1)}. Who do you end at? Reply with only the name.", c[n]


def make(seed, per, out):
    rng = random.Random(seed); seen = set()
    with open(out, "w") as f:
        for k in range(per):
            for n in STEPS:
                for kind, g in (("chain", chain), ("arrows", arrows)):
                    q, a = g(rng, n)
                    while q in seen: q, a = g(rng, n)
                    seen.add(q); f.write(json.dumps({"id": f"{kind}-{n}-{k:03d}", "kind": kind, "steps": n, "q": q, "a": a}) + "\n")


def run(url, items, out, think, first, par):
    I = [json.loads(l) for l in open(items)]; I = [x for x in I if first is None or int(x["id"][-3:]) < first]
    done = {json.loads(l)["id"] for l in open(out)} if os.path.exists(out) else set(); f = open(out, "a")
    def one(x):
        b = {"messages": [{"role": "user", "content": x["q"]}], "chat_template_kwargs": {"enable_thinking": think}, "cache_prompt": False, "temperature": 0, "max_tokens": 8192 if think else 8}
        if think: b.update(temperature=1.0, top_p=0.95, top_k=0, min_p=0.0, seed=20261224 + int(x["id"][-3:]))
        else: b["grammar"] = 'root ::= [0-9]+' if x["kind"] == "chain" else "root ::= " + " | ".join(f'"{n}"' for n in NAMES)
        r = json.load(urllib.request.urlopen(urllib.request.Request(url + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=3600)); m = r["choices"][0]
        t = (m["message"].get("content") or "").strip(); g = re.findall(r"\d+" if x["kind"] == "chain" else "|".join(NAMES), t); got = g[-1] if g else None
        return {**x, "content": t, "got": got, "ok": got == x["a"], "finish": m["finish_reason"], "tokens": r["usage"]["completion_tokens"], "thought": len(m["message"].get("reasoning_content") or "")}
    with ThreadPoolExecutor(par) as P:
        for r in P.map(one, [x for x in I if x["id"] not in done]): f.write(json.dumps(r) + "\n"); f.flush(); os.fsync(f.fileno())


def score(files, js):
    A = {os.path.basename(p)[:-6]: {r["id"]: r for r in map(json.loads, open(p))} for p in files}; out = {}
    for a, R in A.items():
        cell = lambda k, n: [r["ok"] for r in R.values() if r["kind"] == k and r["steps"] == n]
        out[a] = {k: {n: [sum(cell(k, n)), len(cell(k, n))] for n in STEPS} for k in ("chain", "arrows")}
        print(f"{a:14s}", " | ".join(k + " " + " ".join(f"{n}:{c[0]}/{c[1]}" for n, c in out[a][k].items()) for k in out[a]), "| thought in", sum(r["thought"] > 0 for r in R.values()), "| median tokens", sorted(r["tokens"] for r in R.values())[len(R) // 2])
    rng = random.Random(20261224); out["pairs"] = {}
    def diff(a, b, ids):
        d = [A[a][i]["ok"] - A[b][i]["ok"] for i in ids]; B = sorted(sum(rng.choices(d, k=len(d))) / len(d) for _ in range(10000)); return [round(sum(d) / len(d), 4), round(B[250], 4), round(B[9749], 4), len(d)]
    N = sorted(A)
    for a in N:
        for b in N:
            ids = sorted(set(A[a]) & set(A[b]))
            if a <= b or not ids: continue
            r = out["pairs"][f"{a} minus {b}"] = {name: diff(a, b, s) for name, s in (("1 step", [i for i in ids if A[a][i]["steps"] == 1]), ("2 steps", [i for i in ids if A[a][i]["steps"] == 2]), ("3+ steps", [i for i in ids if A[a][i]["steps"] >= 3]),
                ("3+ chain", [i for i in ids if A[a][i]["steps"] >= 3 and "chain" in i]), ("3+ arrows", [i for i in ids if A[a][i]["steps"] >= 3 and "arrows" in i])) if s}
            print(f"{a} minus {b}:", "  ".join(f"{k} {v[0]:+.2f} [{v[1]:+.2f}, {v[2]:+.2f}]" for k, v in r.items()))
    if js: json.dump(out, open(js, "w"), indent=1)


if __name__ == "__main__":
    c, a = sys.argv[1], sys.argv[2:]; opt = lambda n, d=None: a[a.index(n) + 1] if n in a else d
    if c == "make": make(int(a[0]), int(a[1]), a[2])
    elif c == "run": run(a[0], a[1], a[2], "--think" in a, int(opt("--first")) if opt("--first") else None, int(opt("--par", 1)))
    else: score([x for x in a if x.endswith(".jsonl")], opt("--json"))
