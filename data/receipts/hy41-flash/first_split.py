#!/usr/bin/env python3
"""first_split.py A.txt B.txt: walk two llama-eval-callback traces in order and list where a tensor's sum starts to differ. Reads the "NAME = (type) OP(...)" lines and the "sum = X" line that follows each."""
import re, sys
def load(p):
    out, cur, seen = [], None, {}
    for l in open(p, errors="replace"):
        m = re.search(r"(?:common_debug_cb_eval|ggml_debug|cb_eval)?:?\s*(\S.*?) = \((\w+)\)\s+(\w+)\((.*)", l)
        if m: cur = (m[1].strip(), m[3], m[4][:150]); continue
        m = re.search(r"sum = (-?[\d.]+(?:e[+-]?\d+)?|-?nan|-?inf)", l)
        if m and cur:
            k = cur[0]; seen[k] = seen.get(k, 0) + 1; out.append((f"{k}#{seen[k]}", cur[1], cur[2], float(m[1]))); cur = None
    return out
A, B = load(sys.argv[1]), {n: (o, v) for n, o, _, v in load(sys.argv[2])}; print("tensors", len(A), len(B)); shown = 0
for n, op, src, v in A:
    if n not in B: continue
    w = B[n][1]; r = abs(v - w) / max(abs(v), abs(w), 1e-6)
    if r > float(sys.argv[3] if len(sys.argv) > 3 else 0.02) and max(abs(v), abs(w)) > 1:
        print(f"{n:34s} {op:18s} {v:16.5f} {w:16.5f}  {r:7.2%}  {src[:90]}"); shown += 1
        if shown >= int(sys.argv[4] if len(sys.argv) > 4 else 40): break
