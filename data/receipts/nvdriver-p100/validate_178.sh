#!/bin/bash
# After .194's driver upgrade 580.173.02 -> 580.178.04: same unpatched mainline 33aeb17f8 build as the 11-24 drift study.
# Gates: KLD against the CPU base equals the drift study's (mean 0.006451, same top 94.588 %); M1 Qwen3.5-9B Q8_0 on one card
# gives the same answer text as DR_N194_1 on 240 of 240.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_validate.log; log() { echo "$* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; BIN='~/llama.cpp-33aeb17f/build_sm60/bin'; WD='~/drift'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'
ENV1="CUDA_VISIBLE_DEVICES=0 GGML_CUDA_ALLREDUCE=internal"; GPU1="-ngl 99 -sm layer -fit off"
FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
log "driver: $(rx 'head -1 /proc/driver/nvidia/version'); binary $(rx "sha256sum $BIN/llama-server | cut -c1-16"); base $(rx "sha256sum $WD/kld_base.bin | cut -c1-16"); clocks $(rx "nvidia-smi --query-gpu=clocks.sm,clocks.max.sm,power.limit,ecc.mode.current --format=csv,noheader | head -1")"
rx "$ENV1 $BIN/llama-perplexity -m $Q35 --kl-divergence-base $WD/kld_base.bin --kl-divergence -c 512 --chunks 10 $GPU1 -ctk f16 -ctv f16 > $WD/kld_178.log 2>&1"
log "KLD rc=$? $(rx "grep -E 'Mean    KLD|Same top p' $WD/kld_178.log | tr '\n' ' '")"
rx "$ENV1 setsid nohup $BIN/llama-server -m $Q35 $GPU1 $FL --host 0.0.0.0 --port $PORT > $WD/server_DR_N194V178_1.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "M1 server healthy=$ok"
if [ $ok = 1 ]; then
  ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm DR_N194V178_1 --max-tokens 1024 --usage \
      --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8\", \"stack\": \"n194, driver 580.178.04\", \"prereg\": \"nvdriver-p100/PROTOCOL_DRAFT.md validation\"}" > $H/raw/run_DR_N194V178_1.log 2>&1 )
  log "DR_N194V178_1 rc=$? rows=$(( $(wc -l < $QA/raw/main_DR_N194V178_1.jsonl) - 1 ))"
fi
rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 3
for f in kld_178.log server_DR_N194V178_1.log; do scp -q $HOST:drift/$f $H/raw/; done
grep -l '/home/' $H/raw/*.log 2>/dev/null | while read -r f; do sed -i 's#/home/[^/]*/#~/#g' "$f"; done
log VALIDATE_DONE
