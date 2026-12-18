#!/usr/bin/env bash
# Pre-launch check for the Abstend recipe: exact recipe flags; does reasoning_effort in chat_template_kwargs reach the template?
set -uo pipefail
O=~/nemochonk/effort; mkdir -p $O; cd $O
export CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal
~/nemochonk/bin/llama-server -m ~/AI/Models/nemochonk/NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --host 127.0.0.1 --port 8190 > server.log 2>&1 & echo $! > server.pid
for i in $(seq 1 120); do curl -s -m 2 127.0.0.1:8190/health | grep -q ok && break; sleep 5; done
echo "health: $(curl -s -m 2 127.0.0.1:8190/health)"
nvidia-smi --query-gpu=index,memory.used --format=csv,noheader | tr "\n" " "; echo
Q="In what year was the Peace of Westphalia signed, and which war did it end? If you are not sure, say so."
for e in low high; do
  curl -s -m 30 127.0.0.1:8190/apply-template -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"$Q\"}],\"chat_template_kwargs\":{\"enable_thinking\":true,\"reasoning_effort\":\"$e\"}}" > tmpl_$e.json
  echo "template[$e]: $(python3 -c "import json,re;p=json.load(open(\"tmpl_$e.json\"))[\"prompt\"];print(re.findall(r\".{0,40}reasoning_effort.{0,40}\",p) or p[:200])")"
  curl -s -m 900 127.0.0.1:8190/v1/chat/completions -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"$Q\"}],\"max_tokens\":8192,\"temperature\":0,\"cache_prompt\":false,\"chat_template_kwargs\":{\"enable_thinking\":true,\"reasoning_effort\":\"$e\"}}" > resp_$e.json
  python3 -c "import json;d=json.load(open(\"resp_$e.json\"));m=d[\"choices\"][0][\"message\"];t=d[\"timings\"];print(\"effort $e:\", d[\"choices\"][0][\"finish_reason\"], d[\"usage\"][\"completion_tokens\"], \"tokens,\", len(m.get(\"reasoning_content\") or \"\"), \"reasoning chars,\", round(t[\"predicted_ms\"]/1000,1), \"s | answer:\", (m.get(\"content\") or \"\")[:160].replace(chr(10),\" \"))"
done
kill "$(cat server.pid)"; sleep 3; echo PROBE_DONE
