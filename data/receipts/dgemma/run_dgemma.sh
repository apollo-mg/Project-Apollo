#!/usr/bin/env bash
# PREREG_DGEMMA.md on .194, after the Gemma QAT run. The model goes straight to that host's memory. Four arms, the thinking pair if they took under 3 h, host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/dgemma; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190; B=dgemma/build/bin; H=dd43baf2fb49a842ea7c106a7f3ce8d2e862e7d28d798d1d86bf94b48e50a607; SRC=/dev/shm/dg/dg-Q8_0.gguf; AR=/tmp/dg/dg-as-gemma4-Q8_0.gguf
while systemctl --user is-active -q hy41b || systemctl --user is-active -q gemma-qat; do sleep 30; done
finish(){ stop_srv DG; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done; trap finish EXIT
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_DGEMMA.md); diffusion program $(ssh $S "sha256sum $B/llama-diffusion-cli | cut -c1-12"), server $(ssh $S "sha256sum $B/llama-server | cut -c1-12")"
intent id=dgemma state=start host=.194 job=dgemma owner=claude gpus=all eta=5h "note=DiffusionGemma, blocks against one word at a time"
ssh $S "rm -f /dev/shm/gq/*.gguf /tmp/gq/*.gguf; mkdir -p /dev/shm/dg /tmp/dg; curl -fsSL --retry 5 -C - -o $SRC https://huggingface.co/unsloth/diffusiongemma-26B-A4B-it-GGUF/resolve/f4183a2c7a354128d02545752303c4354d165bf0/diffusiongemma-26B-A4B-it-Q8_0.gguf"
[ "$(ssh $S "sha256sum < $SRC | cut -c1-64")" = $H ] || { log "ABORT: model hash"; exit 1; }; log "model on the host, hash ok"
scp -q $D/to_ar.py $S:dgemma/
ppl(){ ssh $S "GGML_CUDA_ALLREDUCE=internal ~/$B/llama-perplexity -m $AR -f ~/uncloyal/wiki.test.raw -c 1024 --chunks 4 -ctk f16 -ctv f16 -ngl 99 -sm layer -fit off 2>&1 | grep -oE 'Final estimate: PPL = [0-9.]+' | grep -oE '[0-9.]+$'"; }
ssh $S "~/venv/bin/python ~/dgemma/to_ar.py $SRC $AR --writing-scale" >> "$LOG" 2>&1; PW=$(ppl); ssh $S "rm -f $AR; ~/venv/bin/python ~/dgemma/to_ar.py $SRC $AR" >> "$LOG" 2>&1; PR=$(ppl); log "G2 perplexity: reading scale $PR, writing scale $PW"
$PY -c "import sys; r,w=float('${PR:-nan}'),float('${PW:-nan}'); sys.exit(not (r<40 and r<w))" || { log "ABORT G2"; exit 1; }
F="-ngl 99 -sm layer -c 8192 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"; T0=$(date +%s)
META="{\"model\": \"unsloth/diffusiongemma-26B-A4B-it-GGUF Q8_0 (sha256 ${H:0:16}) as gemma4, to_ar.py\", \"build\": \"llama.cpp PR 24423 876a700c static sm_60 gcc-13 +sm60-fp32-carveout-b13465\", \"placement\": \"4x P100 .194, $F\", \"prereg\": \"data/receipts/dgemma/PREREG_DGEMMA.md\"}"
G='{"temperature": 1.0, "top_k": 64, "top_p": 0.95, "min_p": 0.0}'
srv(){ start_srv DG $B/llama-server 0,1,2,3 8190 $AR $F; wait_srv DG 8190 || { get_log DG $D/raw/server_fail.log; exit 1; }; }
ar(){ local a=$1; shift; ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties --no-think-check --skip-slot --timeout 1800 --meta "$META" "$@" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; }
tdrun(){ local n=$1 cap=$2; scp -q $D/raw/in_$n.jsonl $S:/tmp/dg/; ssh $S "cd ~; GGML_CUDA_ALLREDUCE=internal DG_BATCH=/tmp/dg/in_$n.jsonl DG_OUT=/tmp/dg/out_$n.jsonl $B/llama-diffusion-cli -m $SRC -ngl 99 -sm layer -n $cap -p x > /tmp/dg/log_$n.txt 2>&1"; local rc=$?; scp -q $S:/tmp/dg/out_$n.jsonl $D/raw/; scp -q $S:/tmp/dg/log_$n.txt $D/raw/ && sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/log_$n.txt; log "diffusion $n rc=$rc rows=$(wc -l < $D/raw/out_$n.jsonl)"; }
srv; for s in 1 2; do $PY $D/td.py render $U $D/raw/in_DGT$s.jsonl $s >> "$LOG"; done; $PY $D/td.py render $U $D/raw/in_DGTT.jsonl 1 --thinking >> "$LOG"
ar DGAG --max-tokens 1024; ar DGAS --max-tokens 1024 --sampling "$G"; get_log DG $D/raw/server_DGA.log; stop_srv DG
head -3 $D/raw/in_DGT1.jsonl > $D/raw/in_try.jsonl; tdrun try 1024; srv; $PY $D/td.py gate $U $D/raw/out_try.jsonl 3 DGAG | tee -a "$LOG" | grep -c GATE_OK > /dev/null || { log "ABORT G1/G3"; exit 1; }; stop_srv DG
for s in 1 2; do tdrun DGT$s 1024; $PY $D/td.py grade $D/raw/out_DGT$s.jsonl DGT$s "{\"model\": \"unsloth/diffusiongemma-26B-A4B-it-GGUF Q8_0 (sha256 ${H:0:16})\", \"build\": \"llama.cpp PR 24423 876a700c + batch mode\", \"placement\": \"4x P100 .194\", \"prereg\": \"data/receipts/dgemma/PREREG_DGEMMA.md\"}" 1024 >> "$LOG"; done
srv; $PY $D/td.py gate $U $D/raw/out_DGT1.jsonl 0 DGAG >> "$LOG"; E=$(( $(date +%s) - T0 )); log "FOUR_DONE after $((E/60)) min"
if [ $E -lt 10800 ]; then ar DGAT --max-tokens 4096 --thinking --sampling "$G"; get_log DG $D/raw/server_DGAT.log; stop_srv DG; tdrun DGTT 4096; $PY $D/td.py grade $D/raw/out_DGTT.jsonl DGTT "{\"model\": \"unsloth/diffusiongemma-26B-A4B-it-GGUF Q8_0\", \"build\": \"llama.cpp PR 24423 876a700c + batch mode\", \"placement\": \"4x P100 .194\", \"THINK\": true}" 4096 >> "$LOG"; fi
intent id=dgemma state=done host=.194 job=dgemma owner=claude "note=finished"; log "dgemma DONE"
