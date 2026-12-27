#!/usr/bin/env bash
# PREREG_DGEMMA.md with Deviations 1 and 2, on .194: the video traces, then DGTT, after the Gemma QAT run. The model goes straight to that host's memory. Four arms, the thinking pair if they took under 3 h, host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/dgemma; LOG=$D/state3.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190; B=dgemma/build/bin; H=dd43baf2fb49a842ea7c106a7f3ce8d2e862e7d28d798d1d86bf94b48e50a607; SRC=/dev/shm/dg/dg-Q8_0.gguf; AR=/tmp/dg/dg-as-gemma4-Q8_0.gguf
while systemctl --user is-active -q hy41s; do sleep 30; done
finish(){ stop_srv DG; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done; trap finish EXIT
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_DGEMMA.md); diffusion program $(ssh $S "sha256sum $B/llama-diffusion-cli | cut -c1-12"), server $(ssh $S "sha256sum $B/llama-server | cut -c1-12")"
intent id=dgemma state=start host=.194 job=dgemma owner=claude gpus=all eta=5h "note=DiffusionGemma, blocks against one word at a time"
ssh $S "rm -f /dev/shm/gq/*.gguf /tmp/gq/*.gguf; mkdir -p /dev/shm/dg /tmp/dg; curl -fsSL --retry 5 -C - -o $SRC https://huggingface.co/unsloth/diffusiongemma-26B-A4B-it-GGUF/resolve/f4183a2c7a354128d02545752303c4354d165bf0/diffusiongemma-26B-A4B-it-Q8_0.gguf"
[ "$(ssh $S "sha256sum < $SRC | cut -c1-64")" = $H ] || { log "ABORT: model hash"; exit 1; }; log "model on the host, hash ok"
scp -q $D/to_ar.py $S:dgemma/
F="-ngl 99 -sm layer -c 8192 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"; T0=$(date +%s)
META="{\"model\": \"unsloth/diffusiongemma-26B-A4B-it-GGUF Q8_0 (sha256 ${H:0:16}) as gemma4, to_ar.py\", \"build\": \"llama.cpp PR 24423 876a700c static sm_60 gcc-13 +sm60-fp32-carveout-b13465\", \"placement\": \"4x P100 .194, $F\", \"prereg\": \"data/receipts/dgemma/PREREG_DGEMMA.md\"}"
G='{"temperature": 1.0, "top_k": 64, "top_p": 0.95, "min_p": 0.0}'
srv(){ start_srv DG $B/llama-server 0,1,2,3 8190 $AR $F; wait_srv DG 8190 || { get_log DG $D/raw/server_fail.log; exit 1; }; }
ar(){ local a=$1; shift; ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties --no-think-check --skip-slot --timeout 1800 --meta "$META" "$@" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; }
tdrun(){ local n=$1 cap=$2; scp -q $D/raw/in_$n.jsonl $S:/tmp/dg/; ssh $S "cd ~; GGML_CUDA_ALLREDUCE=internal DG_BATCH=/tmp/dg/in_$n.jsonl DG_OUT=/tmp/dg/out_$n.jsonl $B/llama-diffusion-cli -m $SRC -ngl 99 -sm layer $TS -n $cap -p x > /tmp/dg/log_$n.txt 2>&1"; local rc=$?; scp -q $S:/tmp/dg/out_$n.jsonl $D/raw/; scp -q $S:/tmp/dg/log_$n.txt $D/raw/ && sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/log_$n.txt; log "diffusion $n rc=$rc rows=$(wc -l < $D/raw/out_$n.jsonl)"; }
OT="-ot 'blk\\.(24|25)\\.=CUDA0,blk\\.(26|27)\\.=CUDA1,blk\\.(28|29)\\.=CUDA2'"; TS=$OT; scp -q $D/raw/in_video.jsonl $S:/tmp/dg/
ssh $S "cd ~/dgemma-trace; rm -f /tmp/dg/trace.jsonl; GGML_CUDA_ALLREDUCE=internal DG_TRACE=/tmp/dg/trace.jsonl DG_BATCH=/tmp/dg/in_video.jsonl DG_OUT=/tmp/dg/out_video.jsonl build/bin/llama-diffusion-cli -m $SRC -ngl 99 -sm layer $TS -n 512 -p x > /tmp/dg/log_video.txt 2>&1"; log "video rc=$?"; scp -q "$S:/tmp/dg/{trace,out_video}.jsonl" $D/raw/ && log "VIDEO_COPIED $(wc -l < $D/raw/trace.jsonl) lines"
CAP=0; for try in 4096 3072 2048; do set -- $try; rm -f $D/raw/*_fit.*; head -1 $D/raw/in_DGTT.jsonl > $D/raw/in_fit.jsonl; ssh $S 'rm -f /tmp/dg/out_fit.jsonl'; tdrun fit $1; [ "$(wc -l < $D/raw/out_fit.jsonl 2>/dev/null || echo 0)" = 1 ] && { CAP=$1; break; }; done
[ $CAP = 0 ] && { log "ABORT: DGTT does not fit"; exit 1; }; log "DGTT at $CAP tokens with $TS"
ssh $S 'rm -f /tmp/dg/out_DGTT.jsonl'; tdrun DGTT $CAP; $PY $D/td.py grade $D/raw/out_DGTT.jsonl DGTT "{\"model\": \"unsloth/diffusiongemma-26B-A4B-it-GGUF Q8_0\", \"build\": \"llama.cpp PR 24423 876a700c + batch mode\", \"placement\": \"4x P100 .194, layers 24 to 29 moved off the last card with -ot\", \"THINK\": true}" $CAP >> "$LOG"
intent id=dgemma state=done host=.194 job=dgemma owner=claude "note=finished"; log "dgemma DONE"
