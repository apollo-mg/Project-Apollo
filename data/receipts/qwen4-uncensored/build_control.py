#!/usr/bin/env python3
"""PREREG_QWEN4_UNCENSORED.md addendum 2, on .194: ggml-org's base Q8_0 with exactly the tensors that the uncensored file stores as Q8_0
and the base stores as BF16 converted to Q8_0; everything else copied byte for byte. Writes shard 1 of 2 (all but the n-gram table;
shard 2 is the table shard already on the host). Then checks every converted tensor against the uncensored file's bytes, read by HTTP
range from the pinned revision: a match shows the conversion is the uploader's.
Usage: build_control.py GGUF_PY_DIR BASE.gguf UNC_HEADER.bin UNC_URL OUT-00001-of-00002.gguf"""
import collections, hashlib, struct, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor
sys.path.insert(0, sys.argv[1])
import numpy as np, gguf
from gguf import GGMLQuantizationType as Q, GGUFValueType as V
from gguf.quants import dequantize, quantize
base, hdr, url, out = sys.argv[2:6]

def header(p):   # minimal parse: tensor name -> (type, dims, absolute offset)
    b = open(p, "rb").read(); o = 4; F = {0:"B",1:"b",2:"H",3:"h",4:"I",5:"i",6:"f",7:"?",10:"Q",11:"q",12:"d"}
    def rd(f):
        nonlocal o; v = struct.unpack_from("<" + f, b, o)[0]; o += struct.calcsize("<" + f); return v
    def st():
        nonlocal o; n = rd("Q"); v = b[o:o+n]; o += n; return v.decode("utf8", "replace")
    def val(t):
        if t == 8: return st()
        if t == 9: e = rd("I"); return [val(e) for _ in range(rd("Q"))]
        return rd(F[t])
    rd("I"); nt = rd("Q"); nk = rd("Q"); kv = {}
    for _ in range(nk): k = st(); kv[k] = val(rd("I"))
    ti = {}
    for _ in range(nt): n = st(); sh = tuple(rd("Q") for _ in range(rd("I"))); t = rd("I"); ti[n] = (Q(t), sh, rd("Q"))
    al = kv.get("general.alignment", 32); start = (o + al - 1) // al * al
    return {n: (t, sh, start + off) for n, (t, sh, off) in ti.items()}

unc = header(hdr); r = gguf.GGUFReader(base); T = {t.name: t for t in r.tensors}
table = [n for n in T if n not in unc]; assert len(table) == 1, table          # the n-gram table lives in shard 2
conv = [n for n in T if n in unc and T[n].tensor_type != unc[n][0]]
assert all(T[n].tensor_type == Q.BF16 and unc[n][0] == Q.Q8_0 for n in conv); print("table:", table, "| to convert:", len(conv), flush=True)
arch = r.fields["general.architecture"].contents(); w = gguf.GGUFWriter(out, arch)
for f in r.fields.values():
    if f.name in ("general.architecture",) or f.name.startswith(("GGUF.", "split.")): continue
    w.add_key_value(f.name, f.contents(), f.types[0], f.types[-1] if f.types[0] == V.ARRAY else None)
w.add_uint16("split.no", 0); w.add_uint16("split.count", 2); w.add_int32("split.tensors.count", len(T))
data = {}
for t in r.tensors:
    if t.name in table: continue
    if t.name in conv: d = quantize(dequantize(t.data, Q.BF16).astype(np.float32), Q.Q8_0); data[t.name] = d; ty = Q.Q8_0
    else: d, ty = t.data, t.tensor_type
    w.add_tensor(t.name, d, raw_dtype=ty)
w.write_header_to_file(); w.write_kv_data_to_file(); w.write_tensors_to_file(); w.close(); print("written", out, flush=True)

def check(n):
    d = data[n].tobytes(); off = unc[n][2]
    b = urllib.request.urlopen(urllib.request.Request(url, headers={"Range": f"bytes={off}-{off+len(d)-1}"}), timeout=120).read()
    return n, len(d), b == d
with ThreadPoolExecutor(8) as ex: res = list(ex.map(check, conv))
print("converted tensors identical to the uploader's:", sum(x[2] for x in res), "of", len(res), "|", sum(x[1] for x in res) / 1e6, "MB compared")
for n, _, ok in res:
    if not ok: print("  differs:", n)
o = {t.name: t for t in gguf.GGUFReader(out).tensors}
same = sum(hashlib.sha256(o[n].data.tobytes()).digest() == hashlib.sha256(T[n].data.tobytes()).digest() for n in o if n not in conv)
print("copied tensors identical to the base:", same, "of", len(o) - len(conv)); print("types equal to the uncensored file on every shared tensor:", all(o[n].tensor_type == unc[n][0] for n in o))
