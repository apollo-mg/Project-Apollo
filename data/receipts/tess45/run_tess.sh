#!/bin/bash
# PREREG_TESS45: INKB (base Inkling-2-Mini NVFP4 GGUF, ggml-org) then TESS (Tess-4.5 NVFP4 GGUF) on .73 (2x P100, -ts 1,3),
# mainline 33aeb17f8 with the sm60 fp32 carve-out; M1 from the desktop as INK: reasoning_effort "none", greedy, 4,096 tokens.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/tess45; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; log() { echo "$* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.73; IP=10.0.0.73; PORT=8190; B='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; MD=/mnt/models/tess; WD='~/tess'
ENVG="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; GPU="-ngl 99 -sm layer -fit off -ts 1,3"
FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
curl -s -m 120 -X POST 127.0.0.1:8099/wake > /dev/null; sleep 3
systemctl --user stop apollo-wake-proxy; log "wake proxy stopped"
rx "setsid nohup sleep 43200 > /dev/null 2>&1 < /dev/null & echo \$! > /tmp/apollo-busy.tessrun"
P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; log "daily server pids stopped: ${P:-none}"
for i in $(seq 60); do u=$(rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | sort -n | tail -1"); [ "${u:-99999}" -lt 500 ] && break; sleep 5; done
log "VRAM before (max) ${u} MiB; binary $(rx "sha256sum $B/llama-server | cut -c1-16"); clocks $(rx "nvidia-smi --query-gpu=clocks.sm,clocks.max.sm,power.limit --format=csv,noheader | tr '\n' ' '")"
for spec in INKB:Inkling-2-Mini-NVFP4.gguf TESS:Tess-4.5-Inkling-2-Mini-NVFP4.gguf; do
  ARM=${spec%%:*}; F=${spec#*:}
  rx "$ENVG setsid nohup $B/llama-server -m $MD/$F $GPU $FL --host 0.0.0.0 --port $PORT > $WD/server_$ARM.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
  ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "$ARM server healthy=$ok"
  if [ $ok = 1 ]; then
    ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm $ARM --max-tokens 4096 --timeout 900 --usage --skip-slot --no-think-check \
        --template-kwargs '{"reasoning_effort": "none"}' \
        --meta "{\"model\": \"$F ($(rx "sha256sum $MD/$F | cut -c1-16"))\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"flags\": \"$GPU $FL\", \"host\": \".73 2x P100\", \"prereg\": \"PREREG_TESS45.md\"}" > $H/raw/run_$ARM.log 2>&1 )
    log "$ARM rc=$? rows=$(( $(wc -l < $QA/raw/main_$ARM.jsonl) - 1 ))"
  fi
  rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 5; scp -q $HOST:tess/server_$ARM.log $H/raw/ && sed -i 's#/home/[^/]*/#~/#g' $H/raw/server_$ARM.log
done
rx "kill \$(cat /tmp/apollo-busy.tessrun) 2>/dev/null; rm -f /tmp/apollo-busy.tessrun"
systemctl --user start apollo-wake-proxy; log "wake proxy started; TESS_DONE"
