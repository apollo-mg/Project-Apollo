#!/usr/bin/env python3
"""Exploratory, third step. In the source the first word is computed before the recovered memory is put back (llama-context.cpp: logits read inside the batch loop, fold_unfold_prompt_tail after it).
So: send the chat once for a single token, then send the same chat again with the cache kept; only the end of the prompt is read a second time, now with the recovered memory in place.
Does "I don't remember." go away?   look3.py URL SERVER_LOG OUT"""
import json, os, re, sys, time
HERE = os.path.dirname(os.path.abspath(__file__)); ARGS = sys.argv[1:4]; sys.argv = ["ask.py", ARGS[0], "X", "", "unused"]
exec(open(HERE + "/../ask.py").read().split("AGAIN = ")[0].replace("os.path.abspath(__file__)", repr(HERE + "/../ask.py")))
U, LOG, OUT = ARGS                                                     # after the exec: ask.py's top sets OUT itself
IDS = [8, 9, 13, 16, 18, 32, 34, 38]                                   # all eight were given back in U told, none with the sentence
END = {"after, read twice": "{q} If you don't remember, just say so."}
have = {(r["end"], r["id"]) for r in map(json.loads, open(OUT))} if os.path.exists(OUT) else set()
with open(OUT, "a") as f:
    for i in IDS:
        for e, pat in END.items():
            if (e, i) in have: continue
            m = chat("told", i); m[-1]["content"] = pat.format(q=D["items"][i]["ask"]); at = os.path.getsize(LOG); t = time.time()
            ask = lambda n, keep: post("/v1/chat/completions", dict(messages=m, temperature=0, seed=1, max_tokens=n, cache_prompt=keep, chat_template_kwargs={"enable_thinking": False})); r0 = ask(1, False); r = ask(60, True); time.sleep(.5)
            new = open(LOG, "rb").read()[at:].decode(errors="ignore")
            hits = [dict(kind=k, score=float(x), layer=int(y), pos=int(z)) for k, x, y, z in re.findall(r"PROMPT-TAIL (score|subtau): best (-?[0-9.]+) \(layer (\d+), row \d+ pos (\d+)\)", new)]   # one per batch; only the best of up to three places is logged
            steps = [(float(a), int(c)) for a, c in re.findall(r"unfold score @ q_pos \d+: best (-?[0-9.]+) \(layer \d+, row \d+ pos (\d+)\)", new)]
            a = r["choices"][0]["message"]["content"]; ok = all(k.lower() in a.lower() for k in D["items"][i]["key"])
            f.write(json.dumps(dict(end=e, id=i, ok=ok, answer=a, prompt_hits=hits, step_hits=steps, n_prompt=r["usage"]["prompt_tokens"], first_word_before=r0["choices"][0]["message"]["content"], cached=(r["usage"].get("prompt_tokens_details") or {}).get("cached_tokens"), n_out=r["usage"]["completion_tokens"], sec=round(time.time() - t, 1))) + "\n"); f.flush(); os.fsync(f.fileno())
            print(e, i, ok, hits[-1:] , round(time.time() - t), flush=True)
