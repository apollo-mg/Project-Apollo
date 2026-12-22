#!/usr/bin/env bash
# PREREG_QWEN4_UNCENSORED.md addendum 1: AtomicChat's unedited Q8_0 on .194. Host off at the end if no GPU process is left.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/qwen4-uncensored; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
BIN=llama.cpp-59b71652-fp32/build_sm60/bin/llama-server; W=/dev/shm/uncloyal; SHA=d2723a46a39ce2bedd3f047a9e368bc7607b3be661f12cd1949eb43e5f24536d
A=Qwen4-35B-A3B-Q8_0; N=Qwen4-35B-A3B-Uncensored-Q8_0; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off"
finish(){ stop_srv QA; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
log "control start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_QWEN4_UNCENSORED.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
u=https://huggingface.co/AtomicChat/Qwen4-35B-A3B-GGUF/resolve/4055a2e913056ec317fd3ed133024f7ade214dfd/$A-00001-of-00002.gguf
intent id=q4a-m1 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=2h "note=Qwen4 AtomicChat unedited control, M1"
ssh $S "mkdir -p $W ~/uncloyal/q4a && ~/uncloyal/fetch.sh '$u' $W/$A-00001-of-00002.gguf $SHA; cat $W/$A-00001-of-00002.gguf.ok" | grep -q $SHA || { log "ABORT: control download or hash failed"; exit 1; }
[ "$(ssh $S "sha256sum ~/AI/Models/abstend/qwen4-uncensored-v6/$N-00002-of-00002.gguf" | cut -d' ' -f1)" = 537fac733dd303202d4d13e517fd27eb0726b4e6452a45ae6540fa5db067ba0e ] || { log "ABORT: shard 2 hash"; exit 1; }
log "control shard 1 and shared shard 2 hashes ok"
ssh $S "ln -sf $W/$A-00001-of-00002.gguf ~/uncloyal/q4a/ && ln -sf ~/AI/Models/abstend/qwen4-uncensored-v6/$N-00002-of-00002.gguf ~/uncloyal/q4a/$A-00002-of-00002.gguf"
start_srv QA $BIN 0,1,2,3 8190 uncloyal/q4a/$A-00001-of-00002.gguf $F; wait_srv QA 8190 || exit 1
g=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); log "prompt gate control: $g"
[ "$g" = "240 78ff2da9d7854757428fbc42f649fd12961928f5fbfb431353c89acf83346f50" ] || { log "ABORT: control prompts differ"; exit 1; }
cd $Q; run(){ local arm=$1; shift; $PY -s run_main.py --url http://$IP:8190 --arm $arm --usage --neutral-penalties "$@" > $D/raw/run_$arm.log 2>&1; log "$arm rc=$? rows=$(rows $arm)"; }
M='{"model": "AtomicChat Qwen4-35B-A3B Q8_0, unedited (rev 4055a2e9, shard 1 sha256 d2723a46..., shard 2 from the edited download)", "build": "llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off", "prereg": "data/receipts/qwen4-uncensored/PREREG_QWEN4_UNCENSORED.md addendum 1"}'
run QW4AG --max-tokens 1024 --timeout 600 --meta "$M"
run QW4AV --max-tokens 16384 --timeout 3600 --thinking --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}' --meta "$M"
get_log QA $D/raw/server_QW4A.log
intent id=q4a-m1 state=done host=.194 job=abstend-m1 owner=claude "note=Qwen4 control finished"
log "control DONE"
