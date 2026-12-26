#!/usr/bin/env python3
"""pairwise_kl.py DIR NAME...: mean KL(row || column) in nats between the logit files llama-perplexity --save-all-logits wrote (uint16 log-probabilities with a scale and a floor per position)."""
import struct, sys
import numpy as np
def load(p):
    b = open(p, "rb").read(); assert b[:8] == b"_logits_", p; n_ctx, nv, nc = struct.unpack_from("<iii", b, 8); o = 20 + 4 * n_ctx * nc; w = 2 * ((nv + 1) // 2) + 4
    a = np.frombuffer(b, np.uint16, offset=o).reshape(-1, w); h = a[:, :4].copy().view(np.float32); return h[:, :1] * a[:, 4:4 + nv].astype(np.float32) + h[:, 1:2]
D, N = sys.argv[1], sys.argv[2:]; L = {}
for n in N:
    try: L[n] = load(f"{D}/{n}")
    except Exception as e: print("no logits:", n, type(e).__name__, e)
N = list(L); print("positions", len(L[N[0]])); print(" " * 17 + " ".join(f"{i:>7d}" for i in range(len(N))))
for i, a in enumerate(N):
    p = np.exp(L[a]); print(f"{i:2d} {a:14s}" + " ".join(f"{float((p * (L[a] - L[b])).sum(1).mean()):7.4f}" for b in N))
print("same top token as the first:", {b: round(float((L[N[0]].argmax(1) == L[b].argmax(1)).mean()), 3) for b in N})
