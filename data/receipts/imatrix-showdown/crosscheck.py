#!/usr/bin/env python3
"""PREREG_IMATRIX.md stop check, on the desktop's CPU: quantize the same sample rows of the BF16 weights to IQ3_XXS under each matrix and compare
the results pairwise. If the code matrices differ from the encyclopedia ones no more than the replicates differ from each other, text type cannot matter.
Usage: crosscheck.py DIR   (DIR holds C1.gguf C2.gguf E1.gguf E2.gguf F.gguf U.gguf). Prints a table and STOP or GO."""
import ctypes as C, itertools, json, os, sys
from concurrent.futures import ProcessPoolExecutor
L = "/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac"; sys.path.insert(0, L + "/gguf-py")
import numpy as np, gguf
BF = "/mnt/TG_2TB/AI/Models/Qwen 3.8/27B/bf16/Qwen3.8-27B-bf16-%s-of-00002.gguf"; THRESH = 1.25
ARMS = tuple(a for a in ("C1", "C2", "E1", "E2", "F", "U") if a != "U" or os.path.exists(f"{sys.argv[1]}/U.gguf"))
KINDS = ("ffn_down", "ffn_gate", "ffn_up", "attn_output", "attn_q", "attn_qkv", "ssm_out", "attn_gate"); LAYERS = range(1, 64, 6)
def job(a):
    name, x, imps = a
    G = C.CDLL(L + "/build_cpu/bin/libggml-base.so"); P = C.POINTER(C.c_float); T = int(gguf.GGMLQuantizationType.IQ3_XXS)
    G.ggml_quantize_chunk.restype = C.c_size_t; G.ggml_quantize_chunk.argtypes = [C.c_int, P, C.c_void_p, C.c_int64, C.c_int64, C.c_int64, P]
    G.ggml_row_size.restype = C.c_size_t; G.ggml_row_size.argtypes = [C.c_int, C.c_int64]; f = G.dequantize_row_iq3_xxs; f.argtypes = [C.c_void_p, P, C.c_int64]; f.restype = None
    q = {}; n, m = x.shape
    for k, w in imps.items():
        b = C.create_string_buffer(G.ggml_row_size(T, m) * n); w = np.ascontiguousarray(w, np.float32); G.ggml_quantize_chunk(T, x.ctypes.data_as(P), b, 0, n, m, w.ctypes.data_as(P))
        o = np.empty_like(x); f(b, o.ctypes.data_as(P), n * m); q[k] = o
    p = float((x ** 2).sum()); return name, {f"{a}-{b}": float(((q[a] - q[b]) ** 2).sum()) / p for a, b in itertools.combinations(ARMS, 2)}, {k: float(((q[k] - x) ** 2).sum()) / p for k in ARMS}
if __name__ == "__main__":
    I = {}
    for k in ARMS:
        t = {t.name: t for t in gguf.GGUFReader(f"{sys.argv[1]}/{k}.gguf").tensors}; I[k] = lambda n, t=t: np.array(t[n + ".in_sum2"].data, dtype=np.float64).ravel() / float(np.array(t[n + ".counts"].data).ravel()[0])
    W = {t.name: t for s in ("00001", "00002") for t in gguf.GGUFReader(BF % s).tensors}; J = []
    for k in KINDS:
        for l in LAYERS:
            n = f"blk.{l}.{k}.weight"
            if n not in W: continue
            t = W[n]; nc, nr = int(t.shape[0]), int(t.shape[1]); raw = t.data.reshape(nr, nc * 2).view(np.uint16) if t.data.dtype == np.uint8 else t.data.reshape(nr, nc)
            i = np.sort(np.random.default_rng(0).choice(nr, 24, replace=False)); J.append((n, (raw[i].astype(np.uint32) << 16).view(np.float32).reshape(24, nc).copy(), {a: I[a](n) for a in ARMS}))
    with ProcessPoolExecutor(12) as ex: R = list(ex.map(job, J))
    m = {p: float(np.mean([r[1][p] for r in R])) for p in R[0][1]}; rep = (m["C1-C2"] + m["E1-E2"]) / 2; cross = np.mean([m[p] for p in ("C1-E1", "C1-E2", "C2-E1", "C2-E2")])
    rng = np.random.default_rng(1); r_ = [np.mean([R[i][1][p] for i in s for p in ("C1-E1", "C1-E2", "C2-E1", "C2-E2")]) / np.mean([R[i][1][p] for i in s for p in ("C1-C2", "E1-E2")]) for s in rng.integers(0, len(R), (2000, len(R)))]
    print(json.dumps({"tensors": len(R), "difference_between_files": {k: round(v, 5) for k, v in m.items()}, "own_error": {k: round(float(np.mean([r[2][k] for r in R])), 5) for k in ARMS},
          "cross_over_replicate": round(float(cross / rep), 3), "ci95": [round(float(np.quantile(r_, .025)), 3), round(float(np.quantile(r_, .975)), 3)]}, indent=1)); print("BAD: replicates are identical" if not rep > 0 else "GO" if cross / rep > THRESH else "STOP")
