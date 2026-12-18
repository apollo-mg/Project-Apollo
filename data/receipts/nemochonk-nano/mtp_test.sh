#!/usr/bin/env bash
# Exploratory: decode speed of NemoChonk-Nano MXFP4 on 4x P100 with and without its built-in MTP head.
# Same 4 prompts, temperature 0, fresh server per arm, -np 1, cache_prompt false.
set -uo pipefail
O=~/nemochonk/mtp; mkdir -p $O; cd $O
M=~/AI/Models/nemochonk/NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf; B=~/nemochonk/bin
export GGML_CUDA_ALLREDUCE=internal
ev() { echo "$(date -u +%FT%TZ) $*" | tee -a events.log; }
cat > prompts.jsonl <<"P"
{"id":"code","content":"Write a Python function that parses an ISO 8601 duration such as P3DT4H5M6S into total seconds, with a docstring and three test cases."}
{"id":"prose","content":"Explain how a refrigerator keeps food cold to a curious ten-year-old, in about 200 words."}
{"id":"list","content":"List the eight planets of the solar system in order from the Sun, with one interesting fact about each."}
{"id":"math","content":"A train leaves at 9:40 and travels 214 km at an average of 82 km/h, with a 12-minute stop on the way. At what time does it arrive? Show the steps."}
P
for arm in base mtp; do
  extra=""; [ $arm = mtp ] && extra="--spec-type draft-mtp"
  ev "arm $arm start"
  $B/llama-server -m $M -ngl 99 -sm layer -fa on -c 8192 -np 1 --cache-ram 0 --host 127.0.0.1 --port 8190 $extra > server_$arm.log 2>&1 & echo $! > server.pid
  for i in $(seq 1 120); do curl -s -m 2 127.0.0.1:8190/health | grep -q ok && break; sleep 5; done
  [ $arm = base ] && curl -s -m 10 127.0.0.1:8190/props > props.json
  while read -r line; do
    id=$(echo "$line" | python3 -c "import json,sys;print(json.load(sys.stdin)[\"id\"])")
    body=$(echo "$line" | python3 -c "import json,sys;d=json.load(sys.stdin);print(json.dumps({\"messages\":[{\"role\":\"user\",\"content\":d[\"content\"]}],\"max_tokens\":1024,\"temperature\":0,\"cache_prompt\":False}))")
    curl -s -m 900 127.0.0.1:8190/v1/chat/completions -H "Content-Type: application/json" -d "$body" > resp_${arm}_$id.json
    ev "$arm $id $(python3 -c "import json;d=json.load(open(\"resp_${arm}_$id.json\"));t=d.get(\"timings\",{});print(d[\"choices\"][0][\"finish_reason\"], d[\"usage\"][\"completion_tokens\"], \"tok\", round(t.get(\"predicted_per_second\",0),2), \"t/s draft\", t.get(\"draft_n\"), \"accepted\", t.get(\"draft_n_accepted\"))" 2>&1)"
  done < prompts.jsonl
  kill "$(cat server.pid)"; sleep 5
done
ev "MTP_DONE"
