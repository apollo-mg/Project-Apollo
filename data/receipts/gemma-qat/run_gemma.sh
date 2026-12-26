#!/usr/bin/env bash
# PREREG_GEMMA_QAT.md on .194, after the Hy4.1 runs. Files in memory; Part 1 (logits), Part 2 (M1). Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/gemma-qat; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190; W=$HOME/models/gemma4-12b; B=nemochonk/src/build/bin; mkdir -p $D/raw
while systemctl --user is-active -q hy41b || systemctl --user is-active -q gemma-make; do sleep 20; done; grep -q MAKE_OK $D/raw/make.log || { log "ABORT: files not made"; exit 1; }
finish(){ stop_srv GQ; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done; trap finish EXIT
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_GEMMA_QAT.md); binary $(ssh $S "sha256sum $B/llama-server | cut -c1-12")"
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=gemma-qat state=start host=.194 job=gemma-qat owner=claude gpus=all eta=2h "note=Gemma 4 12B, QAT weights with and without rounding"
ssh $S 'rm -f /dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-0000?-of-00002.gguf /tmp/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00002-of-00002.gguf; mkdir -p /dev/shm/gq /tmp/gq'
for f in A-it-BF16:/dev/shm/gq C-qat-unq-BF16:/dev/shm/gq B-it-Q4_0:/tmp/gq D-qat-Q4_0:/tmp/gq; do n=${f%%:*}; d=${f##*:}; scp -q $W/$n.gguf $S:$d/ || { log "ABORT: copy $n"; exit 1; }
  [ "$(sha256sum < $W/$n.gguf)" = "$(ssh $S "sha256sum < $d/$n.gguf")" ] || { log "ABORT: hash $n"; exit 1; }; done; log "four files on the host, hashes equal"
ssh $S "export GGML_CUDA_ALLREDUCE=internal; for f in /dev/shm/gq/A-it-BF16 /tmp/gq/B-it-Q4_0 /dev/shm/gq/C-qat-unq-BF16 /tmp/gq/D-qat-Q4_0; do n=\$(basename \$f); ~/$B/llama-perplexity -m \$f.gguf -f ~/uncloyal/wiki.test.raw -c 1024 --chunks 16 -ctk f16 -ctv f16 -fa on -ngl 99 -sm layer -fit off --save-all-logits /tmp/gq/\${n%%-*}.kld > /tmp/gq/\$n.log 2>&1; echo \"\$n rc=\$? \$(grep -oE 'Final estimate.*' /tmp/gq/\$n.log)\"; done" >> "$LOG" 2>&1
scp -q $D/kl_four.py $S:uncloyal/; ssh $S 'cd /tmp/gq && ~/venv/bin/python ~/uncloyal/kl_four.py /tmp/gq A.kld B.kld C.kld D.kld' > $D/RESULT_part1.json 2> $D/raw/kl_err.txt; log "part 1: $(tr -d '\n ' < $D/RESULT_part1.json | cut -c1-900) $(tail -1 $D/raw/kl_err.txt)"; ssh $S 'rm -f /tmp/gq/?.kld'
F="-ngl 99 -sm layer -c 8192 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
arm(){ local a=$1 f=$2 n; n=$(basename $f); start_srv GQ $B/llama-server 0,1,2,3 8190 $f.gguf $F; wait_srv GQ 8190 || { get_log GQ $D/raw/server_$a.log; return 1; }
  ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties --no-think-check --max-tokens 1024 --timeout 600 --meta "{\"model\": \"$n.gguf ($(sha256sum < $W/$n.gguf | cut -c1-16))\", \"build\": \"llama.cpp 42d85ab2d static sm_60 gcc-13 +sm60-fp32-carveout-b13465 +rmsnorm\", \"placement\": \"4x P100 .194, $F\", \"prereg\": \"data/receipts/gemma-qat/PREREG_GEMMA_QAT.md\"}" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; get_log GQ $D/raw/server_$a.log; stop_srv GQ; }
arm GQA /dev/shm/gq/A-it-BF16; arm GQB /tmp/gq/B-it-Q4_0; arm GQC /dev/shm/gq/C-qat-unq-BF16; arm GQD /tmp/gq/D-qat-Q4_0
intent id=gemma-qat state=done host=.194 job=gemma-qat owner=claude "note=finished"; log "gemma DONE"
