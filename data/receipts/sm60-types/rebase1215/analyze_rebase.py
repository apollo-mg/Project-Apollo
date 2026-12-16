#!/usr/bin/env python3
"""PREREG_MMVF_REBASE.md analysis. usage: analyze_rebase.py RAW_DIR
Decode: median pass-2 predicted_per_second pooled per configuration (A, M, P; 2 servers x 6 prompts); ratios M/A, P/A, P/M.
Correctness: the 'N/N tests passed' line of each test_<c>.txt. Kernel timings: us/run per perf case, A vs M vs P."""
import json, re, statistics, sys
from pathlib import Path
RAW = Path(sys.argv[1])
rows = [json.loads(l) for l in (RAW / "decode.jsonl").read_text().splitlines() if l.strip()]
def med(c, rep=2):
    v = [r["predicted_per_second"] for r in rows if r["arm"].startswith(c + "_") and r["rep"] == rep]
    return (statistics.median(v), len(v)) if v else (float("nan"), 0)
res = {c: med(c) for c in "AMP"}
print("decode, pass 2, pooled:", {c: (round(v, 3), n) for c, (v, n) in res.items()})
for tag in sorted({r["arm"] for r in rows}):
    print(f"  {tag}: pass1 {statistics.median([r['predicted_per_second'] for r in rows if r['arm']==tag and r['rep']==1]):.3f}"
          f"  pass2 {statistics.median([r['predicted_per_second'] for r in rows if r['arm']==tag and r['rep']==2]):.3f}")
a, m, p = res["A"][0], res["M"][0], res["P"][0]
print(f"M/A {m/a:.4f}   P/A {p/a:.4f}   P/M {p/m:.4f}")
def text(tag, pid):
    return next((r["content"] for r in rows if r["arm"] == tag and r["rep"] == 2 and r["prompt"] == pid), None)
pids = sorted({r["prompt"] for r in rows})
for x, y in (("A_s1", "M_s1"), ("A_s1", "P_s1"), ("A_s1", "A_s2"), ("M_s1", "M_s2"), ("P_s1", "P_s2")):
    print(f"greedy identical {x} vs {y}: {sum(text(x, q) == text(y, q) for q in pids)}/{len(pids)}")
for c in "AMP":
    t = (RAW / f"test_{c}.txt").read_text() if (RAW / f"test_{c}.txt").exists() else ""
    mm = re.findall(r"(\d+)/(\d+) tests passed", t)
    print(f"correctness {c}: {mm[-1] if mm else 'none'}; FAIL lines {t.count('FAIL')}")
perf = {}
for c in "AMP":
    f = RAW / f"perf_{c}.txt"
    if f.exists():
        for line in f.read_text().splitlines():
            g = re.search(r"MUL_MAT\((.*?)\):.*?([\d.]+) us/run", line)
            if g:
                perf.setdefault(g.group(1), {})[c] = float(g.group(2))
print("\nkernel us/run (A / M / P, P/A):")
for k, v in perf.items():
    if all(c in v for c in "AMP"):
        print(f"  {k[:90]:90s} {v['A']:8.1f} {v['M']:8.1f} {v['P']:8.1f}  {v['A']/v['P']:.2f}x")
holds = {"R1 M/A>=1.02": m / a >= 1.02, "R2 P/A>=1.02": p / a >= 1.02, "R3 M/A within 1.5%": 0.985 <= m / a <= 1.015}
print(holds)
