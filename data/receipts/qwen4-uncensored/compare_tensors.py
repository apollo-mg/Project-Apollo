#!/usr/bin/env python3
"""PREREG_QWEN4_UNCENSORED.md check C1: compare two GGUF models tensor by tensor (either may be split across files).
Same name: type, shape and sha256 of the raw bytes. Prints a summary and every differing tensor, grouped by layer-free name.
Usage: compare_tensors.py GGUF_PY_DIR BASE.gguf[,BASE2.gguf] OTHER.gguf[,OTHER2.gguf]   (reads both files fully)"""
import collections, hashlib, re, sys
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, sys.argv[1]); import gguf

def load(spec):
    out, tmpl = {}, None
    for p in spec.split(","):
        r = gguf.GGUFReader(p)
        for t in r.tensors: out[t.name] = t
        f = r.fields.get("tokenizer.chat_template")
        if f is not None: tmpl = f.contents()
    return out, tmpl

(a, ta), (b, tb) = load(sys.argv[2]), load(sys.argv[3])
print(f"base {len(a)} tensors, other {len(b)}; only base {sorted(set(a)-set(b))[:8]}; only other {sorted(set(b)-set(a))[:8]}")
print("chat template:", "identical" if ta == tb else f"DIFFERENT ({len(ta or '')} vs {len(tb or '')} chars)")
names = sorted(set(a) & set(b))
def cmp(n):
    x, y = a[n], b[n]
    if x.tensor_type != y.tensor_type: return n, "type", f"{x.tensor_type.name} vs {y.tensor_type.name}"
    if tuple(x.shape) != tuple(y.shape): return n, "shape", f"{tuple(x.shape)} vs {tuple(y.shape)}"
    h = lambda t: hashlib.sha256(memoryview(t.data).cast("B") if t.data.flags["C_CONTIGUOUS"] else t.data.tobytes()).digest()
    return n, "same" if h(x) == h(y) else "bytes", x.tensor_type.name
with ThreadPoolExecutor(12) as ex: res = list(ex.map(cmp, names))
print("result:", dict(collections.Counter(r[1] for r in res)))
g = collections.defaultdict(list)
for n, k, d in res:
    if k != "same": m = re.match(r"blk\.(\d+)\.(.*)", n); g[(m.group(2) if m else n, k, d)].append(int(m.group(1)) if m else -1)
for (n, k, d), ls in sorted(g.items()): print(f"  {k:5s} {n:34s} {d:16s} {len(ls):3d} layers: {ls}")
