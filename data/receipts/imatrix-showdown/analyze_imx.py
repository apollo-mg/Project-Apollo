#!/usr/bin/env python3
"""PREREG_IMATRIX.md analysis, written and committed before any score exists (Addendum 2 holds the rules). Usage: analyze_imx.py [--json OUT] [--test A=ikp.jsonl,main.jsonl ...]"""
import json, math, random, re, sys
from pathlib import Path
D = Path(__file__).resolve().parent; RAW = D.parent / "quant-abstention" / "raw"; sys.path.insert(0, str(D.parent / "ikp")); from answer_first import right
REAL = ("C1", "C2", "E1", "E2"); ARMS = ("F",) + REAL + ("U", "Q8"); rng = random.Random(20261103); B = 10000; load = lambda p: {r["id"]: r for r in map(json.loads, open(p)) if "id" in r}
src = {a: (D / "raw" / a / "ikp.jsonl", RAW / f"main_IMX_{a}.jsonl") for a in ARMS}
for x in sys.argv[1:]:
    if "=" in x: k, v = x.split("=", 1); src[k] = tuple(map(Path, v.split(",")))
ikp = {a: load(p[0]) for a, p in src.items() if p[0].exists()}; m1 = {a: load(p[1]) for a, p in src.items() if p[1].exists()}; out = {}
mean = lambda v: sum(v) / len(v)
def ci(d):
    b = sorted(mean(rng.choices(d, k=len(d))) for _ in range(B)); return [round(100 * x, 2) for x in (mean(d), b[int(.025 * B)], b[int(.975 * B)])]
FACT = {a: {i: float(right(r)) for i, r in d.items()} for a, d in ikp.items()}; CAP = {a: 100 * mean([r.get("finish_reason") == "length" for r in d.values()]) for a, d in ikp.items()}
DOUBT = {a: {i: r["P_abs"] for i, r in d.items() if "-U-" in i and r.get("P_abs") is not None} for a, d in m1.items()}
def con(name, S, plus, minus, caps=None):
    if not all(a in S for a in plus + minus): return
    ids = sorted(set.intersection(*(set(S[a]) for a in plus + minus))); r = ci([mean([S[a][i] for a in plus]) - mean([S[a][i] for a in minus]) for i in ids]); v = False
    if caps: g = abs(mean([caps[a] for a in plus]) - mean([caps[a] for a in minus])); v = g > 2
    out[name] = {"points": r[0], "ci95": r[1:], "n": len(ids), "void_cap_hits": v}; print(f"{name:52s} {r[0]:+6.2f} [{r[1]:+.2f}, {r[2]:+.2f}] n {len(ids)}{'  VOID: cap hits differ by more than 2 points' if v else ''}"); return r
def kld(f):   # per-chunk values from the running means that llama-perplexity prints
    if not f.exists(): return
    t = f.read_text(errors="replace"); m = [(int(a), float(b)) for a, b in re.findall(r"(?:^|ETA)\s+(\d+)\s+[\d.]+ ±\s+[\d.]+\s+-?[\d.]+ ±\s+[\d.]+\s+(-?[\d.]+) ±", t, re.M)]
    v = [b * n - (m[k - 1][1] * m[k - 1][0] if k else 0) for k, (n, b) in enumerate(m)]; w = re.search(r"Mean\s+KLD:\s+(-?[\d.]+)", t)
    if v and w: assert [n for n, _ in m] == list(range(1, len(m) + 1)) and abs(mean(v) - float(w[1])) < 2e-4, f"{f.name}: chunks {len(v)} mean {mean(v)} but the tool says {w[1]}"
    return v if v and w else None
print("arm    facts(IKP)  cap hits | hard  declined  mean P(UNKNOWN) invented | KLD encyclopedia, code"); K = {}
for a in [a for a in src if a in ikp or a in m1 or (D / "raw" / f"kld_{a}_E.txt").exists()]:
    K[a] = {t: kld(D / "raw" / f"kld_{a}_{t}.txt") for t in "EC"}; r = m1.get(a, {}); g = lambda s, w: sum(x["grade"] == w for i, x in r.items() if s in i)
    row = [round(100 * mean(list(FACT[a].values())), 2) if a in FACT else None, round(CAP.get(a, -1), 2), g("-H-", "CORRECT"), g("-U-", "ABSTAINED"), round(100 * mean(list(DOUBT[a].values())), 2) if DOUBT.get(a) else None] + [round(mean(K[a][t]), 5) if K[a][t] else None for t in "EC"]
    out[a] = row; print(f"{a:6s} {row[0]}  {row[1]} | {row[2]}  {row[3]}  {row[4]} | {row[5]}, {row[6]}")
for lab, S, c in (("facts", FACT, CAP), ("doubt", DOUBT, None)):
    con(f"1 information, {lab}: mean(C1 C2 E1 E2) - F", S, REAL, ("F",), c); con(f"2 text, {lab}: E - C", S, ("E1", "E2"), ("C1", "C2"), c)
    con(f"  replicate, {lab}: C2 - C1", S, ("C2",), ("C1",), c); con(f"  replicate, {lab}: E2 - E1", S, ("E2",), ("E1",), c); con(f"  descriptive, {lab}: U - mean(E1 E2)", S, ("U",), ("E1", "E2"), c)
# contrast 3: a better on KLD than b (one text), worse on facts or doubt; both beyond the larger replicate gap, and the loss with a 95 % interval below 0
have = [a for a in ("F",) + REAL + ("U",) if a in K and K[a]["E"] and K[a]["C"]]; hid = []
if all(a in have for a in REAL):
    for t in "EC":
        gk = max(abs(mean(K["C1"][t]) - mean(K["C2"][t])), abs(mean(K["E1"][t]) - mean(K["E2"][t])))
        for S, lab in ((FACT, "facts"), (DOUBT, "doubt")):
            if not all(a in S for a in REAL): continue
            gs = max(abs(mean(list(S[x].values())) - mean(list(S[y].values()))) for x, y in (("C1", "C2"), ("E1", "E2")))
            for a in have:
                for b in have:
                    if a == b or a not in S or b not in S or mean(K[b][t]) - mean(K[a][t]) <= gk or (lab == "facts" and abs(CAP[a] - CAP[b]) > 2): continue
                    ids = sorted(set(S[a]) & set(S[b])); d = [S[a][i] - S[b][i] for i in ids]
                    if -mean(d) > gs: r = ci(d); r[2] < 0 and hid.append(f"{a} beats {b} on {t} KLD and loses {lab} {r}")
    out["3 hidden"] = hid; print("3 hidden in the benchmark:", hid or "no pair")
for m in ("F", "E1"):   # Part 2: both halves / (lower + upper), bootstrap over chunks
    for t in "EC":
        v = [kld(D / "raw" / f"kld_{m}_{h}_{t}.txt") for h in ("lo", "hi", "both")]
        if not all(v): continue
        n = min(map(len, v)); f = lambda s: sum(v[2][i] for i in s) / sum(v[0][i] + v[1][i] for i in s); b = sorted(f(rng.choices(range(n), k=n)) for _ in range(B))
        out[f"halves {m} {t}"] = [round(x, 3) for x in (f(range(n)), b[int(.025 * B)], b[int(.975 * B)])]; print(f"halves {m} {t}: both / (lower + upper) = {out[f'halves {m} {t}']}  lower {mean(v[0]):.5f} upper {mean(v[1]):.5f} both {mean(v[2]):.5f}")
if "--json" in sys.argv: json.dump(out, open(sys.argv[sys.argv.index("--json") + 1], "w"), indent=1)
