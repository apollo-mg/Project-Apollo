#!/usr/bin/env python3
"""First replies that hold a command, per file and add-on strength, with Wilson intervals; differences with Newcombe intervals.  score.py  (writes RESULT_FIRST_REPLY.json)"""
import collections, json, math, os, statistics as st
D = os.path.dirname(os.path.abspath(__file__))
def wil(k, n, z=1.96):
    p = k / n; d = 1 + z * z / n; c = (p + z * z / 2 / n) / d; h = z * math.sqrt(p * (1 - p) / n + z * z / 4 / n / n) / d; return c - h, c + h
def diff(a, b):
    (k1, n1), (k0, n0) = a, b; p, q = k1 / n1, k0 / n0; l1, u1 = wil(k1, n1); l0, u0 = wil(k0, n0)
    return p - q, p - q - math.sqrt((p - l1) ** 2 + (u0 - q) ** 2), p - q + math.sqrt((u1 - p) ** 2 + (q - l0) ** 2)
X = {}; out = {}
for f in ("home_lora", "home_plain", "home_flag", "hi_lora", "hi_flag", "fact_lora", "fact_flag"):
    R = [json.loads(l) for l in open(f"{D}/raw/{f}.jsonl")]
    for s in sorted({r["scale"] for r in R}, key=str):
        r = [x for x in R if x["scale"] == s]; k = sum(bool(x["commands"]) for x in r); n = f + ("" if s is None else f"_{s}"); X[n] = (k, len(r))
        out[n] = {"commands": k, "of": len(r), "interval": [round(v, 3) for v in wil(k, len(r))], "cut_off": sum(x["finish"] == "length" for x in r), "tokens_middle": st.median(x["tokens"] for x in r), "tps": round(st.median(x["tps"] for x in r), 1)}
for n, a, b in (("add-on, home", "home_lora_1.8", "home_lora_0.0"), ("flag, home", "home_flag", "home_plain"), ("plain on the other build", "home_plain", "home_lora_0.0"), ("add-on, hello", "hi_lora_1.8", "hi_lora_0.0"), ("flag, hello", "hi_flag", "hi_lora_0.0"), ("add-on, France", "fact_lora_1.8", "fact_lora_0.0"), ("flag, France", "fact_flag", "fact_lora_0.0")):
    out["difference: " + n] = [round(v, 3) for v in diff(X[a], X[b])]
json.dump(out, open(D + "/RESULT_FIRST_REPLY.json", "w"), indent=1)
for k, v in out.items(): print(k, v)
