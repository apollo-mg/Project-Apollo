#!/usr/bin/env python3
"""One server, one setting: decode and prompt speed. Usage: speed.py URL LABEL OUT.jsonl  (PREREG_DORY2.md Part 1)
2,000 prompt tokens of wikitext-2, 256 generated, greedy, end-of-text ignored, prompt cache off; one warm-up discarded, 3 repeats."""
import json, statistics as st, sys, time, urllib.request
url, label, out = sys.argv[1:4]
def post(path, body):
    r = urllib.request.Request(url + path, json.dumps(body).encode(), {"Content-Type": "application/json"}); return json.load(urllib.request.urlopen(r, timeout=600))
text = open("/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw", encoding="utf8").read(40000)
toks = post("/tokenize", {"content": text})["tokens"][:2000]; assert len(toks) == 2000
R = []
for i in range(4):
    d = post("/completion", {"prompt": toks, "n_predict": 256, "temperature": 0, "ignore_eos": True, "cache_prompt": False}); t = d["timings"]
    assert t["predicted_n"] == 256 and t["prompt_n"] == 2000, t
    if i: R.append((t["prompt_per_second"], t["predicted_per_second"]))
row = {"label": label, "prompt_tps": round(st.median(r[0] for r in R), 1), "decode_tps": round(st.median(r[1] for r in R), 2), "all": R, "at": time.strftime("%F %T"), "sample": d["content"][:160]}
with open(out, "a") as f: f.write(json.dumps(row) + "\n")
print(label, row["prompt_tps"], row["decode_tps"])
