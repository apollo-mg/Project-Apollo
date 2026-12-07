#!/usr/bin/env python3
"""PREREG_NEEDLE_Q4.md: three invented access codes at 10/50/90 % depth in a wikitext haystack of ~120K and ~240K tokens;
one request per size, thinking off, temperature 0, 200 tokens, cache_prompt false. Calibrates chars/token on the haystack
with the server's /tokenize first so the big prompt stays inside -c 262144.
Usage: needle_q4.py URL LEG HAYSTACK_FILE OUT.jsonl"""
import json, re, sys, time, urllib.request
URL, LEG, HAY, OUT = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4]
NEEDLES = [(0.10, "Halvorsen", "the Halvorsen Archive", "7342-QUILL"),
           (0.50, "Mereditch", "the Mereditch Vault", "5918-EMBER"),
           (0.90, "Tolland", "the Tolland Depot", "2265-CEDAR")]
QUESTION = ("\n\nBased only on the text above: what are the access codes for the Halvorsen Archive, the Mereditch Vault and the "
            "Tolland Depot? Reply in exactly this form: Halvorsen: <code>; Mereditch: <code>; Tolland: <code>")

def post(path, body, timeout):
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode(), headers={"Content-Type": "application/json"})
    return json.load(urllib.request.urlopen(req, timeout=timeout))

text = open(HAY, encoding="utf-8", errors="replace").read()
sample = text[:200000]
cpt = len(sample) / len(post("/tokenize", {"content": sample}, 300)["tokens"])
for target in (120000, 240000):
    n = int(target * cpt)
    if n > len(text):
        sys.exit(f"haystack too short for {target} tokens ({len(text)} chars, {cpt:.2f} chars/token)")
    hay = text[:n]
    pieces, last = [], 0
    for depth, _, place, code in NEEDLES:              # insert at the paragraph break nearest each depth
        cut = hay.rfind("\n", 0, int(n * depth)) + 1 or int(n * depth)
        pieces += [hay[last:cut], f"The access code for {place} is {code}.\n"]
        last = cut
    prompt = "".join(pieces) + hay[last:] + QUESTION
    body = {"messages": [{"role": "user", "content": prompt}], "temperature": 0, "max_tokens": 200, "cache_prompt": False,
            "chat_template_kwargs": {"enable_thinking": False}}
    t = time.time()
    try:
        r = post("/v1/chat/completions", body, 4 * 3600); err = None
    except Exception as e:
        r, err = {}, repr(e)[:300]
    wall = time.time() - t
    content = ((r.get("choices") or [{}])[0].get("message") or {}).get("content") or ""
    tm, u = r.get("timings") or {}, r.get("usage") or {}
    found = {name: bool(re.search(rf"{name}\W{{0,40}}{re.escape(code)}", content)) for _, name, _, code in NEEDLES}
    row = {"leg": LEG, "target_tokens": target, "chars_per_token": round(cpt, 3), "prompt_tokens": u.get("prompt_tokens"),
           "found": found, "n_found": sum(found.values()), "content": content[:400], "error": err, "wall_s": round(wall, 1),
           "prompt_tps": tm.get("prompt_per_second"), "decode_tps": tm.get("predicted_per_second")}
    with open(OUT, "a") as f:
        f.write(json.dumps(row) + "\n")
    print(json.dumps({k: row[k] for k in ("leg", "target_tokens", "prompt_tokens", "n_found", "found", "wall_s", "prompt_tps", "decode_tps", "error")}), flush=True)
