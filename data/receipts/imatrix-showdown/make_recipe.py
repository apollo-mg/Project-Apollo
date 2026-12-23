#!/usr/bin/env python3
"""PREREG_IMATRIX.md recipe files from the source's own tensor list, and the all-ones matrix.
  make_recipe.py types GGUF_PY SOURCE.gguf OUT [LO HI]   one exact line per tensor: 2-D weights of blocks LO..HI-1 (default 0..63) IQ3_XXS; ssm_alpha/beta, the
                                                         unused MTP block 64 and every block outside LO..HI as in the source; embedding Q4_K, output Q5_K
                                                         (with LO HI given, embedding and output also stay as in the source: Part 2)
  make_recipe.py ones GGUF_PY IMATRIX.gguf OUT.gguf      the same entries with every column's importance equal to 1"""
import re, sys
sys.path.insert(0, sys.argv[2]); import gguf, numpy as np
if sys.argv[1] == "types":
    r = gguf.GGUFReader(sys.argv[3]); part = len(sys.argv) > 5; lo, hi = (int(sys.argv[5]), int(sys.argv[6])) if part else (0, 64); n = {}
    with open(sys.argv[4], "w") as f:
        for t in r.tensors:
            if len([d for d in t.shape if d > 1]) < 2 or not t.name.endswith(".weight"): continue
            if t.tensor_type.name in ("F32", "F16", "BF16"): continue   # small full-precision weights stay as they are
            m = re.match(r"blk\.(\d+)\.(.+)\.weight$", t.name); ty = t.tensor_type.name.lower()
            if m and lo <= int(m[1]) < hi and m[2] not in ("ssm_alpha", "ssm_beta"): ty = "iq3_xxs"
            elif not m and not part: ty = {"token_embd.weight": "q4_k", "output.weight": "q5_k"}.get(t.name, ty)
            f.write(f"^{re.escape(t.name)}$={ty}\n"); n[ty] = n.get(ty, 0) + 1
    print(sys.argv[4], n)
else:
    r = gguf.GGUFReader(sys.argv[3]); w = gguf.GGUFWriter(sys.argv[4], "imatrix")
    for k, f in r.fields.items():
        if k.startswith(("GGUF.", "general.architecture")): continue
        v = ["all-ones"] if k == "imatrix.datasets" else f.contents(); w.add_key_value(k, v, f.types[0], f.types[-1] if f.types[0] == gguf.GGUFValueType.ARRAY else None)
    counts = {t.name[:-7]: np.array(t.data) for t in r.tensors if t.name.endswith(".counts")}
    for t in r.tensors:
        d = np.array(t.data)
        if t.name.endswith(".in_sum2"): c = counts[t.name[:-8]].reshape(-1, 1); d = np.broadcast_to(c.reshape(c.shape[0], 1), (c.shape[0], d.size // c.shape[0])).astype(np.float32).reshape(d.shape).copy()
        w.add_tensor(t.name, d)
    w.write_header_to_file(); w.write_kv_data_to_file(); w.write_tensors_to_file(); w.close(); print(sys.argv[4], len(counts), "entries of ones")
