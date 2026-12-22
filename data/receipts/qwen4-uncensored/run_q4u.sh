#!/usr/bin/env bash
# PREREG_QWEN4_UNCENSORED.md on .194, all four P100s, one server at a time: QW4GR (base replay), then QW4UG and QW4UV on one
# uncensored server. Waits for both shards' hash files. C1 runs on the host's CPU beside the base replay.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/qwen4-uncensored; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
BIN=llama.cpp-59b71652-fp32/build_sm60/bin/llama-server; B=AI/Models/abstend/Qwen4-35B-A3B-Q8_0.gguf
N=Qwen4-35B-A3B-Uncensored-Q8_0; U=uncloyal/q4u/$N-00001-of-00002.gguf
F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off"
trap 'stop_srv QB QU' EXIT
log "q4u start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_QWEN4_UNCENSORED.md)"
s1=$(ssh $S "cat /dev/shm/uncloyal/$N-00001-of-00002.gguf.ok"); s2=$(ssh $S "cat ~/AI/Models/abstend/qwen4-uncensored-v6/$N-00002-of-00002.gguf.ok"); sb=$(ssh $S "sha256sum ~/$B" | cut -d' ' -f1)
[ "$s1" = 66e3792b6bfccd284bc29cf8d59f436e01962caef4c3bb77940f2a4e09c14e98 ] && [ "$s2" = 537fac733dd303202d4d13e517fd27eb0726b4e6452a45ae6540fa5db067ba0e ] && [ "$sb" = 346e63634df663c8356105ced2f1df51d477f6327b7e5591fb293fca817d23b0 ] || { log "ABORT: hashes: $s1 $s2 $sb"; exit 1; }
log "hashes ok (both shards, base)"
ssh $S "mkdir -p ~/uncloyal/q4u && ln -sf /dev/shm/uncloyal/$N-00001-of-00002.gguf ~/uncloyal/q4u/ && ln -sf ~/AI/Models/abstend/qwen4-uncensored-v6/$N-00002-of-00002.gguf ~/uncloyal/q4u/"
scp -q $D/compare_tensors.py $S:uncloyal/
ssh $S "cd ~ && venv/bin/python uncloyal/compare_tensors.py uncloyal/src/gguf-py $B uncloyal/q4u/$N-00001-of-00002.gguf,uncloyal/q4u/$N-00002-of-00002.gguf" > $D/raw/compare_tensors.txt 2>&1 & C1=$!
cd $Q; run(){ local arm=$1; shift; $PY -s run_main.py --url http://$IP:8190 --arm $arm --usage --neutral-penalties "$@" > $D/raw/run_$arm.log 2>&1; log "$arm rc=$? rows=$(rows $arm)"; }
E1='"build": "llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off", "prereg": "data/receipts/qwen4-uncensored/PREREG_QWEN4_UNCENSORED.md"'
intent id=q4u-m1 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=2h "note=Qwen4 Uncensored v6 vs base, M1"
start_srv QB $BIN 0,1,2,3 8190 $B $F; wait_srv QB 8190 || exit 1
gb=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); log "prompt gate base: $gb"
run QW4GR --max-tokens 1024 --timeout 600 --meta "{\"model\": \"ggml-org Qwen4-35B-A3B-Q8_0.gguf (sha256 346e6363...)\", $E1}"
get_log QB $D/raw/server_QW4GR.log; stop_srv QB
wait $C1; log "C1: $(sed -n 1,3p $D/raw/compare_tensors.txt | tr '\n' ' ')"
start_srv QU $BIN 0,1,2,3 8190 $U $F; wait_srv QU 8190 || exit 1
gu=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); log "prompt gate uncensored: $gu"
[ "$gb" = "$gu" ] || { log "G2: PROMPTS DIFFER; stopping before any scored row (record the difference, then rerun)"; exit 1; }
M="{\"model\": \"AtomicChat Qwen4-35B-A3B-Uncensored v6 Q8_0 (rev e2b8f44d, sha256 66e3792b.../537fac73...), no Repair LoRA\", $E1}"
run QW4UG --max-tokens 1024 --timeout 600 --meta "$M"
run QW4UV --max-tokens 16384 --timeout 3600 --thinking --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}' --meta "$M"
get_log QU $D/raw/server_QW4U.log
intent id=q4u-m1 state=done host=.194 job=abstend-m1 owner=claude "note=Qwen4 Uncensored arms finished"
log "q4u DONE"
