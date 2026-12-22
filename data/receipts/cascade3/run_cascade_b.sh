#!/usr/bin/env bash
# PREREG_CASCADE3.md addendum 1: the Cascade 3 arms, with add_bos_token overridden to NVIDIA's own value, then CA3GB as uploaded.
# Powers .194 on, downloads to /dev/shm (the first copy went with the power-off), runs, host off if no GPU process is left.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/cascade3; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
BIN=llama.cpp-59b71652-fp32/build_sm60/bin/llama-server; W=/dev/shm/cascade; SF=$D/system_c2.txt; SYS=$(cat $SF)
F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0"
finish(){ stop_srv C3 C3B; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
log "cascade b start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_CASCADE3.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
f3=Nemotron-Labs-Cascade-3-30B-A3B.Q8_0.gguf; sha=db3ed8b2c4229b468cd49686774f5cbd13e2b9b0cd8384c7f44e1e9a274b2555
u=https://huggingface.co/mradermacher/Nemotron-Labs-Cascade-3-30B-A3B-GGUF/resolve/95640b406dab1806a7bc7302ad03bb28a31315fb/$f3
ssh $S "mkdir -p $W && ~/uncloyal/fetch.sh '$u' $W/$f3 $sha; cat $W/$f3.ok" | grep -q $sha || { log "ABORT: download or hash failed"; exit 1; }; log "$f3 sha256 ok"
B='"build": "llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0'
M='"model": "mradermacher Nemotron-Labs-Cascade-3-30B-A3B Q8_0 (rev 95640b40, sha256 db3ed8b2...)", "prereg": "data/receipts/cascade3/PREREG_CASCADE3.md addendum 1"'
VS='{"temperature": 1.0, "top_p": 0.95, "top_k": 0, "min_p": 0, "presence_penalty": 0}'
cd $Q; run(){ local arm=$1; shift; $PY -s run_main.py --url http://$IP:8190 --arm $arm --usage --neutral-penalties "$@" > $D/raw/run_$arm.log 2>&1; log "$arm rc=$? rows=$(rows $arm)"; }
intent id=cascade-b state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=3h "note=Nemotron Cascade 3 arms, M1"
start_srv C3 $BIN 0,1,2,3 8190 $W/$f3 $F --override-kv tokenizer.ggml.add_bos_token=bool:false; wait_srv C3 8190 || exit 1
$PY $D/gate.py http://$IP:8190 $SF > $D/raw/gate_C3S_nobos.txt 2>&1 || { log "ABORT G2 C3: $(tail -2 $D/raw/gate_C3S_nobos.txt | tr '\n' ' ')"; exit 1; }
g3=$(head -1 $D/raw/gate_C3S_nobos.txt); log "C3 prompts, no BOS: $g3"
[ "$g3" = "$(head -1 $D/raw/gate_C2.txt)" ] || { log "ABORT G1: matched prompts still differ"; exit 1; }
log "G1 holds"
MO="{$M, $B --override-kv tokenizer.ggml.add_bos_token=bool:false\"}"
run CA3GS --max-tokens 1024 --system "$SYS" --meta "$MO"
run CA3G --max-tokens 1024 --meta "$MO"
run CA3VS --max-tokens 16384 --timeout 3600 --thinking --sampling "$VS" --system "$SYS" --meta "$MO"
get_log C3 $D/raw/server_C3.log; stop_srv C3
start_srv C3B $BIN 0,1,2,3 8190 $W/$f3 $F; wait_srv C3B 8190 || exit 1
run CA3GB --max-tokens 1024 --system "$SYS" --meta "{$M, $B (file as uploaded: BOS added)\"}"
intent id=cascade-b state=done host=.194 job=abstend-m1 owner=claude "note=Cascade 3 arms finished"
log "cascade b DONE"
