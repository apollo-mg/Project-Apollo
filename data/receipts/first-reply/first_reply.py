#!/usr/bin/env python3
"""How often does the model pick up its one tool in its very first reply?  first_reply.py URL OUT.jsonl WORDS N SCALE[,SCALE]
SCALE is the strength of the add-on loaded in the server, "-" for a server without one. Scales are taken in turn; a new seed for every request."""
import json, os, random, sys, time, urllib.request
URL, OUT, WORDS, N = sys.argv[1], sys.argv[2], sys.argv[3], int(sys.argv[4]); SC = [None if s == "-" else float(s) for s in sys.argv[5].split(",")]
TOOLS = [{"type": "function", "function": {"name": "bash", "description": "Run a command in bash and return its output.", "parameters": {"type": "object", "properties": {"command": {"type": "string"}}, "required": ["command"]}}}]
done = {(r["i"], r["scale"]) for r in map(json.loads, open(OUT))} if os.path.exists(OUT) else set()
with open(OUT, "a") as f:
    for i in range(N):
        for s in (SC if i % 2 else SC[::-1]):
            if (i, s) in done: continue
            b = {"messages": [{"role": "user", "content": WORDS}], "tools": TOOLS, "seed": random.SystemRandom().randrange(1, 2**31), "temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0.0, "stream": False, "cache_prompt": False, "max_tokens": 6000, "chat_template_kwargs": {"enable_thinking": True}}
            if s is not None: b["lora"] = [{"id": 0, "scale": s}]
            a = json.load(urllib.request.urlopen(urllib.request.Request(URL + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=600))
            c = a["choices"][0]; m = c["message"]
            f.write(json.dumps({"i": i, "scale": s, "words": WORDS, "seed": b["seed"], "finish": c["finish_reason"], "commands": [t["function"]["arguments"] for t in m.get("tool_calls") or []], "says": m.get("content"), "thinks": m.get("reasoning_content"), "tokens": a["usage"]["completion_tokens"], "tps": a["timings"]["predicted_per_second"], "time": time.time()}) + "\n"); f.flush(); os.fsync(f.fileno())
