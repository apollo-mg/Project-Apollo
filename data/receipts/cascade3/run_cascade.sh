#!/usr/bin/env bash
# PREREG_CASCADE3.md on .194. Waits for tonight's chain-1221 to end (it powers the host off), powers it on again, then one model at a
# time from /dev/shm: download, sha256, gates, arms, delete my own copy. Host off at the end if no GPU process is left.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/cascade3; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
BIN=llama.cpp-59b71652-fp32/build_sm60/bin/llama-server; W=/dev/shm/cascade; SF=$D/system_c2.txt; SYS=$(cat $SF)
F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0"
while systemctl --user is-active -q chain-1221; do sleep 20; done; sleep 60
finish(){ stop_srv C2 C3; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
log "cascade start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_CASCADE3.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=cascade-m1 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=5h "note=Nemotron Cascade 2 vs 3, M1"
get(){ local u=$1 f=$2 sha=$3; ssh $S "mkdir -p $W && ~/uncloyal/fetch.sh '$u' $W/$f $sha; cat $W/$f.ok" | grep -q $sha || { log "ABORT: $f download or hash failed"; return 1; }; log "$f sha256 ok"; }
B='"build": "llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0", "prereg": "data/receipts/cascade3/PREREG_CASCADE3.md"'
VS='{"temperature": 1.0, "top_p": 0.95, "top_k": 0, "min_p": 0, "presence_penalty": 0}'
cd $Q; run(){ local arm=$1; shift; $PY -s run_main.py --url http://$IP:8190 --arm $arm --usage --neutral-penalties "$@" > $D/raw/run_$arm.log 2>&1; log "$arm rc=$? rows=$(rows $arm)"; }
H=https://huggingface.co/mradermacher
f2=Nemotron-Cascade-2-30B-A3B.Q8_0.gguf; f3=Nemotron-Labs-Cascade-3-30B-A3B.Q8_0.gguf
get $H/Nemotron-Cascade-2-30B-A3B-GGUF/resolve/d27b10b50877cdb55c38deb5e0f4d7eb6c55f6cc/$f2 $f2 e720cf07ec513290d83891c6b79b35ec9c79d883dbdc854de8e4992b3a533e1d || exit 1
start_srv C2 $BIN 0,1,2,3 8190 $W/$f2 $F; wait_srv C2 8190 || exit 1
$PY $D/gate.py http://$IP:8190 > $D/raw/gate_C2.txt 2>&1 || { log "ABORT G2 C2: $(tail -2 $D/raw/gate_C2.txt | tr '\n' ' ')"; exit 1; }
g2=$(head -1 $D/raw/gate_C2.txt); log "C2 prompts $g2"
M2="{\"model\": \"mradermacher Nemotron-Cascade-2-30B-A3B Q8_0 (rev d27b10b5, sha256 e720cf07...)\", $B}"
run CA2G --max-tokens 1024 --meta "$M2"
run CA2V --max-tokens 16384 --timeout 3600 --thinking --sampling "$VS" --meta "$M2"
get_log C2 $D/raw/server_C2.log; stop_srv C2; ssh $S "rm -f $W/$f2 $W/$f2.ok"
get $H/Nemotron-Labs-Cascade-3-30B-A3B-GGUF/resolve/95640b406dab1806a7bc7302ad03bb28a31315fb/$f3 $f3 db3ed8b2c4229b468cd49686774f5cbd13e2b9b0cd8384c7f44e1e9a274b2555 || exit 1
start_srv C3 $BIN 0,1,2,3 8190 $W/$f3 $F; wait_srv C3 8190 || exit 1
$PY $D/gate.py http://$IP:8190 $SF > $D/raw/gate_C3S.txt 2>&1 || { log "ABORT G2 C3: $(tail -2 $D/raw/gate_C3S.txt | tr '\n' ' ')"; exit 1; }
g3=$(head -1 $D/raw/gate_C3S.txt); log "C3 prompts (C2 system text) $g3"
[ "$g2" = "$g3" ] || { log "ABORT G1: matched prompts differ"; exit 1; }
M3="{\"model\": \"mradermacher Nemotron-Labs-Cascade-3-30B-A3B Q8_0 (rev 95640b40, sha256 db3ed8b2...)\", $B}"
run CA3GS --max-tokens 1024 --system "$SYS" --meta "$M3"
run CA3G --max-tokens 1024 --meta "$M3"
run CA3VS --max-tokens 16384 --timeout 3600 --thinking --sampling "$VS" --system "$SYS" --meta "$M3"
get_log C3 $D/raw/server_C3.log
intent id=cascade-m1 state=done host=.194 job=abstend-m1 owner=claude "note=Cascade arms finished"
log "cascade DONE"
