#!/usr/bin/env python3
"""walk_values.py A.txt B.txt [FROM TO] [MIN]: per tensor, the relative L2 difference over the values llama-eval-callback prints (three from each end of every axis), in order. Sums can cancel; these cannot."""
import re, sys
import math
def load(p):
    out, cur, vals = [], None, []
    for l in open(p, errors="replace"):
        m = re.search(r"cb_eval:\s*(\S.*?) = \((\w+)\)\s+(\w+)\((.*)", l)
        if m: cur = (m[1].strip(), m[3], m[4].strip()[:170]); vals = []; continue
        if cur is None: continue
        if "sum =" in l: out.append((*cur, vals)); cur = None; continue
        vals += [float(x) for x in re.findall(r"-?\d+\.\d+(?:e[+-]?\d+)?", l)]
    return out
A, B = load(sys.argv[1]), load(sys.argv[2]); lo, hi = (int(x) for x in (sys.argv[3:5] or (0, 200))); mn = float(sys.argv[5]) if len(sys.argv) > 5 else 0
assert [a[:2] for a in A] == [b[:2] for b in B], "traces differ in order"
for i, (a, b) in enumerate(zip(A, B)):
    if not lo <= i < hi or len(a[3]) != len(b[3]) or not a[3]: continue
    d = math.sqrt(sum((x - y) ** 2 for x, y in zip(a[3], b[3]))); s = math.sqrt(sum(x * x for x in a[3])) or 1e-9
    if d / s >= mn: print(f"{i:5d} {a[0][:30]:30s} {a[1]:16s} {d / s:8.3%}  {a[2][:120]}")
