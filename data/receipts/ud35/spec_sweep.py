#!/usr/bin/env python3
"""Exploratory: draft depth x kind of text on one running llama-server. Greedy, thinking off, one request at a time, fresh nonce, 300 tokens.
Usage: spec_sweep.py URL LABEL OUT.jsonl DEPTHS   (DEPTHS is the depth the server was started with, for the record)"""
import json, sys, urllib.request, uuid, statistics as st
U, LABEL, OUT, D = sys.argv[1], sys.argv[2], sys.argv[3], [int(x) for x in sys.argv[4].split(",")]
P = {"chat": "I'm planning a weekend trip to a city I've never visited. What questions should I ask myself to pick a good destination, and how should I plan the two days?",
     "code": "Write a Python class for a least-recently-used cache with get, put and a size limit, without using functools or OrderedDict, then a few unit tests for it. Code only.",
     "json": 'Return only JSON, no prose: an array of 12 objects for the chemical elements with atomic numbers 1 to 12, each with keys "number", "symbol", "name", "group", "period" and "state_at_room_temperature".',
     "story": "Write a short story of about 400 words about a lighthouse keeper who finds an unexpected visitor during a storm."}
def ask(text, depth, n=300):
    b = {"messages": [{"role": "user", "content": f"(request {uuid.uuid4().hex[:8]}) {text}"}], "max_tokens": n, "temperature": 0, "chat_template_kwargs": {"enable_thinking": False}, "cache_prompt": False}
    return json.load(urllib.request.urlopen(urllib.request.Request(U + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=300))
ask("Say hi.", None, 8); R = {}
for k, order in enumerate((D,)):   # one depth per server, see spec_sweep.sh
    for d in order:
        for kind, text in P.items():
            t = ask(text, d if len(D) > 1 or d else None).get("timings") or {}
            row = {"label": LABEL, "depth": d, "kind": kind, "repeat": k, "tps": t.get("predicted_per_second"), "n": t.get("predicted_n"), "draft_n": t.get("draft_n"), "accepted": t.get("draft_n_accepted")}
            open(OUT, "a").write(json.dumps(row) + "\n"); R.setdefault((d, kind), []).append(row)
print(f"{LABEL:8} depth " + " ".join(f"{k:>14}" for k in P))
for d in D:
    print(f"{'':8} {d:5} " + " ".join("%6.1f (%3s%%)" .rjust(14) % (st.mean(r["tps"] for r in R[d, k]), round(100 * sum(r["accepted"] or 0 for r in R[d, k]) / max(1, sum(r["draft_n"] or 0 for r in R[d, k])))) for k in P))
