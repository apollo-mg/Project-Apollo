#!/usr/bin/env bash
# First look: NemoChonk-Nano-95B-A7B-Preview MXFP4 on 4x P100, llama.cpp b13465 + sm60 patch. Exploratory, not a scored run.
set -uo pipefail
O=~/nemochonk/firstlook; mkdir -p $O; cd $O
M=~/AI/Models/nemochonk/NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf
B=~/nemochonk/bin
export GGML_CUDA_ALLREDUCE=internal
ev() { echo "$(date -u +%FT%TZ) $*" | tee -a events.log; }
nvidia-smi --query-gpu=index,clocks.sm,clocks.mem,power.draw,memory.used,temperature.gpu --format=csv,noheader -l 1 > clocks_1hz.csv & echo $! > sampler.pid
trap "kill \$(cat sampler.pid) 2>/dev/null" EXIT
ev "bench start"
$B/llama-bench -m $M -ngl 99 -sm layer -fa 1 -p 512 -n 128 -r 3 -o jsonl > bench.jsonl 2> bench.log; ev "bench end rc=$?"
ev "server start"
$B/llama-server -m $M -ngl 99 -sm layer -fa on -c 16384 -np 1 --cache-ram 0 --host 127.0.0.1 --port 8190 > server.log 2>&1 & echo $! > server.pid
for i in $(seq 1 120); do curl -s -m 2 127.0.0.1:8190/health | grep -q ok && break; sleep 5; done
ev "server health: $(curl -s -m 2 127.0.0.1:8190/health)"
curl -s -m 600 127.0.0.1:8190/v1/chat/completions -H "Content-Type: application/json" -d "{\"messages\":[{\"role\":\"user\",\"content\":\"Why is the capital of Australia Canberra rather than Sydney? Answer in three sentences.\"}],\"max_tokens\":2048,\"temperature\":0,\"cache_prompt\":false}" > chat.json
ev "chat done: $(python3 -c "import json;d=json.load(open(\"chat.json\"));m=d[\"choices\"][0][\"message\"];print(d[\"choices\"][0][\"finish_reason\"], len(m.get(\"reasoning_content\") or \"\"), \"reasoning chars |\", d.get(\"timings\",{}).get(\"predicted_per_second\"), \"tok/s\")" 2>&1)"
kill "$(cat server.pid)"; sleep 3
ev "FIRSTLOOK_DONE"
