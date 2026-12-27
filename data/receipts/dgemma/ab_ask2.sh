#!/usr/bin/env bash
# After DGTT: ask the word-by-word server the video's questions with every word's probabilities, then stop it and switch the host off.
set -u; R=/mnt/TG_2TB/Projects/Apollo; D=$R/data/receipts/dgemma; S=mark@10.0.0.194; U=http://10.0.0.194:8191
while systemctl --user is-active -q dgemma3; do sleep 20; done
for i in $(seq 1 60); do curl -s -m 4 $U/health | grep -c '"ok"' > /dev/null && break; sleep 5; done
python3 -I - $U $D/raw/ab_ar.json <<'P'
import json,sys,urllib.request
U,out=sys.argv[1:]; Q={"chili":"Write a haiku about a pot of chili that has been simmering all evening.","lighthouse":"In what year was the Halvorsen Lighthouse on Lake Brennick completed? Answer in one short sentence."}; O={}
for k,q in Q.items():
    for s in (0,1,2,3):   # 0 = greedy, then Google's sampling with three seeds
        b={"messages":[{"role":"user","content":q}],"max_tokens":120,"logprobs":True,"top_logprobs":40,"cache_prompt":False,"chat_template_kwargs":{"enable_thinking":False},**({"temperature":0} if s==0 else {"temperature":1.0,"top_k":64,"top_p":0.95,"seed":s})}
        c=json.load(urllib.request.urlopen(urllib.request.Request(U+"/v1/chat/completions",json.dumps(b).encode(),{"Content-Type":"application/json"}),timeout=120))["choices"][0]; O[f"{k}-{s}"]={"text":c["message"]["content"],"steps":[{"t":x["token"],"p":x["logprob"],"alt":[[a["token"],a["logprob"]] for a in x["top_logprobs"]]} for x in c["logprobs"]["content"]]}; print(k,s,repr(c["message"]["content"])[:160],flush=True)
json.dump(O,open(out,"w"),ensure_ascii=False)
P
python3 -I - $U $D/raw/in_DGT1.jsonl $D/raw/foga.jsonl <<'P'
import json,sys,urllib.request
U,src,out=sys.argv[1:]; f=open(out,"w")
for l in open(src):
    r=json.loads(l); b={"prompt":r["prompt"],"n_predict":1024,"temperature":0,"n_probs":40,"cache_prompt":False}
    d=json.load(urllib.request.urlopen(urllib.request.Request(U+"/completion",json.dumps(b).encode(),{"Content-Type":"application/json"}),timeout=600)); f.write(json.dumps({"id":r["id"],"text":d["content"],"stop":d.get("stop_type"),"steps":[[x["token"],round(x["logprob"],4),[round(a["logprob"],3) for a in x["top_logprobs"]]] for x in d["completion_probabilities"]]},ensure_ascii=False)+"\n"); f.flush()
print("FOGA done",flush=True)
P
ssh $S 'P=$(cat ~/dgemma/ab_srv.pid); [ "$(basename $(readlink /proc/$P/exe))" = llama-server ] && kill $P && timeout 60 tail --pid=$P -f /dev/null'
ssh $S "cd ~/dgemma-trace; rm -f /tmp/dg/fogt_trace.jsonl /tmp/dg/fogt_out.jsonl; GGML_CUDA_ALLREDUCE=internal DG_TRACE=/tmp/dg/fogt_trace.jsonl DG_BATCH=/tmp/dg/in_DGT1.jsonl DG_OUT=/tmp/dg/fogt_out.jsonl build/bin/llama-diffusion-cli -m /dev/shm/dg/dg-Q8_0.gguf -ngl 99 -sm layer -n 1024 -p x > /tmp/dg/log_fogt.txt 2>&1"; echo "FOGT rc=$?"
for f in fogt_trace fogt_out; do scp -q $S:/tmp/dg/$f.jsonl $D/raw/; done; wc -l $D/raw/fogt_out.jsonl
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] && timeout 120 $R/tools/s194.sh off; echo AB_DONE
