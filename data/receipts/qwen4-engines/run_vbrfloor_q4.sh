#!/bin/bash
# PREREG_VBRFLOOR_Q4.md on .73: needle legs NE2 (entry at the t2 floor) and ND2 (f16 entry, 2 GiB budget, floor t2).
# --inner: .73 is already taken by a calling chain (no take, no restore). Without it: takes .73 and restores it at the end.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_vbrfloor.log; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }; BUSY=/tmp/apollo-busy.qwen4eng
D=/mnt/models/q4eng; PORT=8190; TPORT=18190
MODEL=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='~/q4eng/buun-1c48293/build_sm60/bin'
ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal VBR_TRACE=1"; HAY=$H/raw/wiki.test.raw; OUT=$H/raw/needle_vbrfloor.jsonl
INNER=0; [ "${1:-}" = --inner ] && INNER=1
if [ $INNER = 0 ]; then
  curl -s -m 180 -X POST 127.0.0.1:8099/wake > /dev/null 2>&1; systemctl --user stop apollo-wake-proxy
  rx "test -s $BUSY && kill -0 \$(cat $BUSY) 2>/dev/null || { setsid nohup sleep 86400 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY; }"
  P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; $R/tools/benchmark_lock.sh acquire "vbr floor test on .73" $$ > /dev/null
fi
for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
systemctl --user is-active -q apollo-wake-proxy && { log "ABORT: wake proxy is running"; exit 1; }
rx "test -s $BUSY && kill -0 \$(cat $BUSY)" || { log "ABORT: no busy lock on .73"; exit 1; }
rx 'pgrep -x llama-server > /dev/null' && { log "ABORT: a llama-server runs on .73"; exit 1; }
[ -s $HAY ] || { log "ABORT: haystack missing"; exit 1; }
vram() { rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | tr '\n' ' '"; }
log "chain start (inner=$INNER); clocks $(rx "nvidia-smi --query-gpu=clocks.sm,power.limit --format=csv,noheader | tr '\n' ' '"); idle VRAM $(vram)"
leg() {  # leg NAME KV_FLAGS
  local L=$1 KV="$2"
  grep -q "\"leg\": \"$L\", \"target_tokens\": 240000" $OUT 2>/dev/null && { log "$L already done"; return 0; }
  rx "mkdir -p $D; $ENV setsid nohup $BB/llama-server -m $MODEL -ngl 99 -sm layer -fit off -c 262144 $KV -np 1 --cache-ram 0 --jinja --host 127.0.0.1 --port $PORT > $D/server_$L.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & local TUN=$!
  local ok=0; for i in $(seq 180); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q ok && { ok=1; break; }; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 5; done
  log "$L server healthy=$ok; VRAM after load $(vram)"
  if [ $ok = 1 ]; then
    $PY $H/needle_q4.py http://127.0.0.1:$TPORT $L $HAY $OUT >> $H/raw/needle_run_$L.log 2>&1
    log "$L done rc=$?; VRAM after run $(vram); $(grep "\"leg\": \"$L\"" $OUT | $PY -c 'import json,sys; print(" | ".join(f"{r[\"target_tokens\"]//1000}K: {r[\"n_found\"]}/3, {r[\"prompt_tokens\"]} tok, pp {r[\"prompt_tps\"]}, tg {r[\"decode_tps\"]}" for r in map(json.loads,sys.stdin)))' 2>&1)"
  fi
  rx "kill \$(cat $D/server.pid) 2>/dev/null"; kill $TUN 2>/dev/null; wait $TUN 2>/dev/null
  for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  scp -q $HOST:$D/server_$L.log $H/raw/ 2>/dev/null; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/server_$L.log
  log "$L vbr lines: $(grep -c -i vbr $H/raw/server_$L.log), degrade lines: $(grep -c -i degrade $H/raw/server_$L.log)"
}
leg NE2 "-ctk vbr -ctv vbr --vbr-entry t2 --vbr-floor t2"
leg ND2 "-ctk vbr -ctv vbr --vbr-floor t2 --vbr-vram 2G"
log VBRFLOOR_DONE
[ $INNER = 0 ] && $H/restore73_q4eng.sh
exit 0
