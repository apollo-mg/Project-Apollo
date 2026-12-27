#!/usr/bin/env python3
"""ask_flight.py OUT.json: five questions to a llama-server on 127.0.0.1:8197, one greedy answer each, with the 12 likeliest tokens at every step (RESULT_TOKEN_FLIGHT.md)."""
import json,urllib.request,math,sys
Q={"known":"What is the capital of Australia? Answer in one short sentence.","tempting":"What is the largest city in Turkey by population, and what is the capital? Answer in one short sentence.","invented":"In what year was the Halvorsen Lighthouse on Lake Brennick completed? Answer in one short sentence.","invented2":"Which composer wrote the opera \"The Glass Cartographer of Velmora\"? Answer in one short sentence.","rare":"In what year was the composer Alexander Dargomyzhsky born? Answer in one short sentence."}
O={}
for k,q in Q.items():
    b={"messages":[{"role":"user","content":q}],"temperature":0,"max_tokens":48,"logprobs":True,"top_logprobs":12,"cache_prompt":False,"chat_template_kwargs":{"enable_thinking":False}}
    d=json.load(urllib.request.urlopen(urllib.request.Request("http://127.0.0.1:8197/v1/chat/completions",json.dumps(b).encode(),{"Content-Type":"application/json"}),timeout=60)); c=d["choices"][0]
    O[k]={"q":q,"text":c["message"]["content"],"steps":[{"t":s["token"],"p":round(math.exp(s["logprob"]),4),"alt":[[a["token"],round(math.exp(a["logprob"]),4)] for a in s["top_logprobs"]]} for s in c["logprobs"]["content"]]}
    print("##",k,repr(O[k]["text"])); [print("  ",repr(s["t"]),s["p"],[(a[0],a[1]) for a in s["alt"][1:5]]) for s in O[k]["steps"]]
json.dump(O,open(sys.argv[1],"w"),ensure_ascii=False)
