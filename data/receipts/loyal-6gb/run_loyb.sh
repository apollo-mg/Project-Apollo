#!/usr/bin/env bash
# PREREG_LOYAL_6GB.md control LOYB: the parent Qwen3.8-27B Q8_0 on the Loyal binary, two P100s, thinking off. The file goes to .194's
# /dev/shm (disk is short), into the room my own Qwen4-Uncensored shard leaves (that shard is a re-downloadable copy, hash on record).
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/loyal-6gb; LOG=$D/state.log; . $D/loyal_lib.sh
SRC=/mnt/TG_2TB/AI/Models/qwen38-27b-ref/Qwen3.8-27B-Q8_0.gguf; SHA=a680f44a06920e5d689774823782006aa3acc8db95750323373b24139b67e348
trap 'stop_srv LB' EXIT
ssh $S 'rm -f /dev/shm/uncloyal/Qwen4-35B-A3B-Uncensored-Q8_0-00001-of-00002.gguf'
scp -q $SRC $S:/dev/shm/uncloyal/ && [ "$(ssh $S 'sha256sum /dev/shm/uncloyal/Qwen3.8-27B-Q8_0.gguf' | cut -d' ' -f1)" = $SHA ] || { log "ABORT LOYB: copy or hash failed"; exit 1; }
start_srv LB uncloyal/src/build/bin/llama-server 0,1 8190 /dev/shm/uncloyal/Qwen3.8-27B-Q8_0.gguf -ngl 99 -sm layer -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4 -c 4096
wait_srv LB 8190 || exit 1
log "prompt gate LB: $($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190)"
cd $Q; T=$($PY -c 'import json,sys; sys.stdout.write(json.loads(open("raw/main_C.A.jsonl").readline())["render_tail"])'; printf x); T=${T%x}
$PY -s run_main.py --url http://$IP:8190 --arm LOYB --usage --neutral-penalties --max-tokens 1024 --expect-render-tail "$T" --meta '{"model": "Qwen3.8-27B-Q8_0.gguf (sha256 a680f44a...)", "build": "llama.cpp 1f1e6cb26 + loyal explicit-post patch (sha256 ca5c760c) + sm60-fp32-carveout, sm_60 gcc-13 static", "placement": "two P100s, -ngl 99 -sm layer -c 4096 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0", "prereg": "data/receipts/loyal-6gb/PREREG_LOYAL_6GB.md"}' > $D/raw/run_LOYB.log 2>&1; log "LOYB rc=$? rows=$(rows LOYB)"
get_log LB $D/raw/server_LOYB.log; log "LOYB DONE"
