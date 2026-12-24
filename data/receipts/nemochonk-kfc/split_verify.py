#!/usr/bin/env python3
"""split_verify.py FULL.gguf PART1 [PART2...]: every tensor of FULL is in exactly one part, with the same type, shape and bytes, and the metadata agree (split.* aside). Reads only. Prints OK or DIFFERENT."""
import hashlib, sys
import numpy as np
from gguf import GGUFReader
def meta(r): return {k: bytes(b"".join(np.asarray(p).tobytes() for p in f.parts[3:])) for k, f in r.fields.items() if not k.startswith(("split.", "GGUF."))}
full = GGUFReader(sys.argv[1]); parts = [GGUFReader(p) for p in sys.argv[2:]]; T = {}
for i, r in enumerate(parts):
    for t in r.tensors:
        if t.name in T: sys.exit(f"DIFFERENT: {t.name} twice")
        T[t.name] = t
bad = [t.name for t in full.tensors if t.name not in T or T[t.name].tensor_type != t.tensor_type or list(T[t.name].shape) != list(t.shape) or hashlib.blake2b(t.data).digest() != hashlib.blake2b(T[t.name].data).digest()]
m, p = meta(full), meta(parts[0]); mb = [k for k in set(m) | set(p) if m.get(k) != p.get(k)]
print("OK" if not bad and not mb and len(T) == len(full.tensors) else "DIFFERENT", len(full.tensors), "tensors in", [len(r.tensors) for r in parts], "different:", bad[:5], "metadata:", mb[:5])
