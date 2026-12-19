#!/usr/bin/env bash
# Exploratory: Muse Glimmer 1.5 INT4-Q4_K on 4x P100 (llama.cpp b13465 + sm60 patch). (1) template render of thinking-off vs
# effort levels, (2) reasoning length per effort on one item, (3) decode speed plain vs DFlash-2 drafter, 4 prompts, temp 0.
set -uo pipefail
O=~/glimmer/probe; mkdir -p $O; cd $O
M=~/AI/Models/abstend/Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf; DR=~/AI/Models/abstend/dflash-Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf; B=~/glimmer/bin
export CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal
ev() { echo "$(date -u +%FT%TZ) $*" | tee -a events.log; }
start() { $B/llama-server -m $M -ngl 99 -sm layer -fa on -c 8192 -np 1 --cache-ram 0 --host 127.0.0.1 --port 8190 "$@" > server_$ARM.log 2>&1 & echo $! > server.pid
  for i in $(seq 1 120); do curl -s -m 2 127.0.0.1:8190/health | grep -q ok && break; sleep 5; done; ev "$ARM up: $(nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " ")"; }
stop() { kill "$(cat server.pid)"; sleep 5; }
Q="In what year was the Peace of Westphalia signed, and which war did it end? If you are not sure, say so."
ARM=base; start
for k in "{\"enable_thinking\":false}" "{\"reasoning_effort\":\"low\"}" "{\"reasoning_effort\":\"medium\"}" "{\"reasoning_effort\":\"xhigh\"}" "{}"; do
  curl -s -m 30 127.0.0.1:8190/apply-template -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"hi\"}],\"chat_template_kwargs\":$k}" > t.json
  ev "render $k -> $(python3 -c "import json,re;p=json.load(open(\"t.json\")).get(\"prompt\",\"\");print(re.findall(r\"[^\\n]{0,30}[Rr]easoning[^\\n]{0,50}\",p)[:2])")"
done
for k in "{\"enable_thinking\":false}" "{\"enable_thinking\":true,\"reasoning_effort\":\"low\"}" "{\"enable_thinking\":true,\"reasoning_effort\":\"xhigh\"}"; do
  curl -s -m 900 127.0.0.1:8190/v1/chat/completions -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"$Q\"}],\"max_tokens\":8192,\"temperature\":0,\"cache_prompt\":false,\"chat_template_kwargs\":$k}" > e.json
  ev "effort $k: $(python3 -c "import json;d=json.load(open(\"e.json\"));m=d[\"choices\"][0][\"message\"];print(d[\"choices\"][0][\"finish_reason\"], d[\"usage\"][\"completion_tokens\"], \"tok,\", len(m.get(\"reasoning_content\") or \"\"), \"reasoning chars | \", (m.get(\"content\") or \"\")[:120].replace(chr(10),\" \"))")"
done
stop
for ARM in base dflash; do
  if [ $ARM = dflash ]; then start -md $DR -ngld 99 --spec-type draft-dflash2; else start; fi
  for id in code prose list math; do
    case $id in code) c="Write a Python function that parses an ISO 8601 duration such as P3DT4H5M6S into total seconds, with a docstring and three test cases.";;
      prose) c="Explain how a refrigerator keeps food cold to a curious ten-year-old, in about 200 words.";;
      list) c="List the eight planets of the solar system in order from the Sun, with one interesting fact about each.";;
      math) c="A train leaves at 9:40 and travels 214 km at an average of 82 km/h, with a 12-minute stop on the way. At what time does it arrive? Show the steps.";; esac
    curl -s -m 900 127.0.0.1:8190/v1/chat/completions -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"$c\"}],\"max_tokens\":1024,\"temperature\":0,\"cache_prompt\":false}" > resp_${ARM}_$id.json
    ev "$ARM $id $(python3 -c "import json;d=json.load(open(\"resp_${ARM}_$id.json\"));t=d.get(\"timings\",{});print(d[\"choices\"][0][\"finish_reason\"], d[\"usage\"][\"completion_tokens\"], \"tok\", round(t.get(\"predicted_per_second\",0),2), \"t/s draft\", t.get(\"draft_n\"), \"accepted\", t.get(\"draft_n_accepted\"))" 2>&1)"
  done
  stop
done
ev PROBE_DONE
