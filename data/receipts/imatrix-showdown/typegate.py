#!/usr/bin/env python3
"""PREREG_IMATRIX.md type gate. `typegate.py types HEADER_BYTES TYPES.txt [REF_HEADER]`: every tensor named in the recipe has the recipe's type in the file that was really written (and, with a
reference header, all tensors have the same types as there). `typegate.py cover IMATRIX.gguf TYPES.txt`: the matrix has an entry for every IQ3_XXS tensor. Prints OK or BAD."""
import re, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "file-rounds")); import bits_by_layer as b
ID = {"q4_k": 12, "q5_k": 13, "q8_0": 8, "iq3_xxs": 18}
want = {re.sub(r"\\(.)", r"\1", l.split("$=")[0][1:]): l.strip().split("$=")[1] for l in open(sys.argv[3])}
if sys.argv[1] == "types":
    have = {k: v[0] for k, v in b.parse(open(sys.argv[2], "rb").read())[1].items()}; bad = [(n, t, have.get(n)) for n, t in want.items() if have.get(n) != ID[t]]
    if len(sys.argv) > 4: ref = {k: v[0] for k, v in b.parse(open(sys.argv[4], "rb").read())[1].items()}; bad += [("vs reference", k, have.get(k), ref.get(k)) for k in set(have) | set(ref) if have.get(k) != ref.get(k)]
    n = {t: sum(have.get(k) == i for k in want) for t, i in ID.items()}
else:
    sys.path.insert(0, "/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py"); import gguf
    e = {t.name[:-8] for t in gguf.GGUFReader(sys.argv[2]).tensors if t.name.endswith(".in_sum2")}; bad = [k for k, t in want.items() if t == "iq3_xxs" and k not in e]; n = {"entries": len(e)}
print("OK" if not bad else f"BAD {len(bad)} {bad[:3]}", n)
