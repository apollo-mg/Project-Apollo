#!/usr/bin/env python3
"""kl_four.py DIR A B C D: from llama-perplexity --save-all-logits files (same tokens): perplexity of each, mean KL(A || X), and paired differences by chunk with a bootstrap. Reads the files position by position (memory-mapped)."""
import json, random, struct, sys
import numpy as np
D, N = sys.argv[1], sys.argv[2:]
def op(p):
    h = open(p, "rb").read(20); assert h[:8] == b"_logits_"; c, v, k = struct.unpack("<iii", h[8:]); w = 2 * ((v + 1) // 2) + 4; o = 20 + 4 * c * k
    return c, v, k, np.fromfile(p, np.int32, c * k, offset=20), np.memmap(p, np.uint16, "r", offset=o).reshape(k, -1, w)
F = {n: op(f"{D}/{n}") for n in N}; c, v, k, tok, _ = F[N[0]]
for n in N: assert (F[n][3] == tok).all() and F[n][:3] == (c, v, k), "tokens differ: " + n
P = F[N[0]][4].shape[1]; first = c - 1 - P; kl = {n: np.zeros(k) for n in N}; nll = {n: np.zeros(k) for n in N}; top = {n: 0 for n in N}
def lp(m): h = np.array(m[:, :4]).view(np.float32); return h[:, :1] * m[:, 4:4 + v].astype(np.float32) + h[:, 1:2]
for i in range(k):
    t = tok[i * c + first + 1: i * c + first + 1 + P]
    for s in range(0, P, 64):
        a = lp(F[N[0]][4][i, s:s + 64]); p = np.exp(a); q = t[s:s + 64]
        for n in N:
            b = a if n == N[0] else lp(F[n][4][i, s:s + 64]); kl[n][i] += (p * (a - b)).sum(); nll[n][i] -= b[np.arange(len(q)), q].sum(); top[n] += int((a.argmax(1) == b.argmax(1)).sum())
rng = random.Random(20261226)
def d(x, y): z = (x - y) / P; B = sorted(sum(rng.choices(list(z), k=k)) / k for _ in range(10000)); return [round(float(z.mean()), 5), round(float(B[250]), 5), round(float(B[9749]), 5)]
R = {"positions": k * P, "ppl": {n: round(float(np.exp(nll[n].sum() / (k * P))), 4) for n in N}, "kl_from_" + N[0]: {n: round(float(kl[n].sum() / (k * P)), 5) for n in N}, "same_top": {n: round(top[n] / (k * P), 4) for n in N}}
if len(N) == 4: a, b, c_, e = N; R["kl D-C"] = d(kl[e], kl[c_]); R["kl D-B"] = d(kl[e], kl[b]); R["nll D-C"] = d(nll[e], nll[c_]); R["nll B-A"] = d(nll[b], nll[a]); R["nll D-A"] = d(nll[e], nll[a])
print(json.dumps(R, indent=1))
