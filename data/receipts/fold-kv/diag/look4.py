#!/usr/bin/env python3
"""Exploratory, fourth step. Reading only the last token again changed nothing (look3.py, 0 of 8). Now the whole question is read again with the recovered memory in place:
  cold   "So, <question> <sentence>" sent alone                 warm   the chat with the plain wording first, for one token, then "So, ..." with the cache kept: everything from "So," on is read anew
look4.py URL SERVER_LOG OUT"""
import json, os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); ARGS = sys.argv[1:4]; sys.argv = ["ask.py", ARGS[0], "X", "", "unused"]
exec(open(HERE + "/../ask.py").read().split("AGAIN = ")[0].replace("os.path.abspath(__file__)", repr(HERE + "/../ask.py")))
U, LOG, OUT = ARGS                                                     # after the exec: ask.py's top sets OUT itself
IDS = [8, 9, 13, 16, 18, 32, 34, 38]                                   # all eight were given back in U told, none with the sentence
S = " If you don't remember, just say so."
END = {"cold": "So, {q}" + S, "warm": "So, {q}" + S}
have = {(r["end"], r["id"]) for r in map(json.loads, open(OUT))} if os.path.exists(OUT) else set()
with open(OUT, "a") as f:
    for i in IDS:
        for e, pat in END.items():
            if (e, i) in have: continue
            m = chat("told", i); m[-1]["content"] = pat.format(q=D["items"][i]["ask"]); at = os.path.getsize(LOG); t = time.time()
            ask = lambda n, keep: post("/v1/chat/completions", dict(messages=m, temperature=0, seed=1, max_tokens=n, cache_prompt=keep, chat_template_kwargs={"enable_thinking": False})); r0 = None
            if e == "warm": new_q = m[-1]["content"]; m[-1]["content"] = D["items"][i]["ask"] + S; r0 = ask(1, False); m[-1]["content"] = new_q
            r = ask(60, e == "warm"); time.sleep(.5)
            new = open(LOG, "rb").read()[at:].decode(errors="ignore")
            hits = [dict(kind=k, score=float(x), layer=int(y), pos=int(z)) for k, x, y, z in re.findall(r"PROMPT-TAIL (score|subtau): best (-?[0-9.]+) \(layer (\d+), row \d+ pos (\d+)\)", new)]   # one per batch; only the best of up to three places is logged
            steps = [(float(a), int(c)) for a, c in re.findall(r"unfold score @ q_pos \d+: best (-?[0-9.]+) \(layer \d+, row \d+ pos (\d+)\)", new)]
            a = r["choices"][0]["message"]["content"]; ok = all(k.lower() in a.lower() for k in D["items"][i]["key"])
            f.write(json.dumps(dict(end=e, id=i, ok=ok, answer=a, prompt_hits=hits, step_hits=steps, n_prompt=r["usage"]["prompt_tokens"], first_word_before=r0 and r0["choices"][0]["message"]["content"], cached=(r["usage"].get("prompt_tokens_details") or {}).get("cached_tokens"), n_out=r["usage"]["completion_tokens"], sec=round(time.time() - t, 1))) + "\n"); f.flush(); os.fsync(f.fileno())
            print(e, i, ok, hits[-1:] , round(time.time() - t), flush=True)
