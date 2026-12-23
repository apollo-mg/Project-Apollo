#!/usr/bin/env python3
"""PREREG_NEMOCHONK_KFC.md Deviation 1 (runs on .194): take the MTP and vision shards, which we did not download, out of our copy of the safetensors index. No weight file is touched. Usage: trim_index.py DIR [restore]"""
import json, os, sys
p = os.path.join(sys.argv[1], "consolidated.safetensors.index.json"); o = p + ".orig"
if len(sys.argv) > 2:
    if os.path.exists(o): os.replace(o, p)
    sys.exit()
d = json.load(open(p)); W = d["weight_map"]; keep = {k: v for k, v in W.items() if "mtp" not in v and "vision" not in v}; gone = sorted({v for k, v in W.items() if k not in keep})
missing = sorted({v for v in keep.values() if not os.path.exists(os.path.join(sys.argv[1], v))}); os.rename(p, o); d["weight_map"] = keep; json.dump(d, open(p, "w")); print(len(W), "->", len(keep), "tensors; left out", gone, "; missing", missing)
