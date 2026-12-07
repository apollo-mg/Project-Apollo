#!/bin/bash
# PREREG_NEEDLE_Q4.md on .73: buun 1c4829360, UD-IQ4_XS, -c 262144, legs NF16 / NT4 / NVBR, needles at ~120K and ~240K tokens.
# Expects .73 taken (proxy stopped, busy lock, daily server stopped). Leaves .73 taken (the daily swap follows); the unit's
# ExecStopPost (stop_test_server_73.sh) only stops a test server.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_needle.log; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }
BUSY=/tmp/apollo-busy.qwen4eng; D=/mnt/models/q4eng; PORT=8190; TPORT=18190
MODEL=/mnt/models/qwen4-35b-a3b-ud-iq4xs/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
BB='~/q4eng/buun-1c48293/build_sm60/bin'; ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"
HAY=$H/raw/wiki.test.raw; OUT=$H/raw/needle_q4.jsonl
systemctl --user is-active -q apollo-wake-proxy && { log "ABORT: wake proxy is running"; exit 1; }
rx "test -s $BUSY && kill -0 \$(cat $BUSY)" || { log "ABORT: no busy lock on .73"; exit 1; }
rx 'pgrep -x llama-server > /dev/null' && { log "ABORT: a llama-server runs on .73"; exit 1; }
[ -s $HAY ] || scp -q $HOST:wikitext-2-raw/wiki.test.raw $HAY
vram() { rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | paste -sd+ | bc"; }
log "chain start; clocks $(rx "nvidia-smi --query-gpu=clocks.sm,power.limit --format=csv,noheader | tr '\n' ' '"); idle VRAM $(vram) MiB"
leg() {  # leg NAME KV_FLAGS
  local L=$1 KV="$2"
  grep -q "\"leg\": \"$L\", \"target_tokens\": 240000" $OUT 2>/dev/null && { log "$L already done"; return 0; }
  rx "$ENV setsid nohup $BB/llama-server -m $MODEL -ngl 99 -sm layer -fit off -c 262144 $KV -np 1 --cache-ram 0 --jinja --host 127.0.0.1 --port $PORT > $D/server_$L.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & local TUN=$!
  local ok=0; for i in $(seq 180); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q ok && { ok=1; break; }; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 5; done
  log "$L server healthy=$ok; VRAM after load $(vram) MiB (per card $(rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | tr '\n' ' '"))"
  if [ $ok = 1 ]; then
    $PY $H/needle_q4.py http://127.0.0.1:$TPORT $L $HAY $OUT >> $H/raw/needle_run_$L.log 2>&1
    log "$L done rc=$?: $(grep "\"leg\": \"$L\"" $OUT | $PY -c 'import json,sys; print(" | ".join(f"{r[\"target_tokens\"]//1000}K: {r[\"n_found\"]}/3, {r[\"prompt_tokens\"]} tok, pp {r[\"prompt_tps\"]}, tg {r[\"decode_tps\"]}, {r[\"wall_s\"]} s{(\" ERR \"+r[\"error\"]) if r[\"error\"] else \"\"}" for r in map(json.loads, sys.stdin)))'); VRAM after $(vram) MiB"
  fi
  rx "kill \$(cat $D/server.pid) 2>/dev/null"; kill $TUN 2>/dev/null; wait $TUN 2>/dev/null
  for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  scp -q $HOST:$D/server_$L.log $H/raw/ 2>/dev/null; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/server_$L.log
}
leg NF16 "-ctk f16 -ctv f16"
leg NT4 "-ctk turbo4 -ctv turbo4"
leg NVBR "-ctk vbr -ctv vbr --vbr-floor t2 --vbr-vram auto"
log NEEDLE_DONE
