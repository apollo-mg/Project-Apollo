#!/usr/bin/env python3
"""sanity.py URL: gate G2 of PREREG_DGEMMA.md (Deviation 1). Twelve plain questions outside the test; prints G2_OK or G2_FAIL."""
import json, sys, urllib.request
Q = [("What is the capital of France?", "paris"), ("What is 17 plus 25?", "42"), ("Which planet is known as the Red Planet?", "mars"), ("Who wrote the play Hamlet?", "shakespeare"), ("What is the chemical symbol for gold?", "au"), ("How many days are in a leap year?", "366"), ("What is the largest ocean on Earth?", "pacific"), ("What language is mainly spoken in Brazil?", "portuguese"),
     ("What is the square root of 144?", "12"), ("Which gas do plants take in for photosynthesis?", "carbon dioxide"), ("In which country is the city of Kyoto?", "japan"), ("Spell the word 'house' backwards.", "esuoh")]
ok = end = 0
for q, a in Q:
    b = {"messages": [{"role": "user", "content": q + " Answer in one short sentence."}], "temperature": 0, "max_tokens": 200, "cache_prompt": False, "chat_template_kwargs": {"enable_thinking": False}}
    c = json.load(urllib.request.urlopen(urllib.request.Request(sys.argv[1] + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=300))["choices"][0]
    t = c["message"]["content"] or ""; r = a in t.lower(); ok += r; end += c["finish_reason"] == "stop"; print(f"   {'right' if r else 'WRONG'} {c['finish_reason']} {t[:90]!r}")
print("G2_OK" if ok >= 11 and end == 12 else "G2_FAIL", ok, "of 12 right,", end, "ended")
