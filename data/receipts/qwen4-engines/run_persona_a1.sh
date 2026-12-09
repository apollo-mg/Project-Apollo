#!/bin/bash
# PREREG_PERSONA_Q4.md Amendment 1 on .73: pelicans PCTRL/PPERS x5 (alternating, fresh server each), 65,536 tokens, -c 81920,
# reasoning saved. Takes .73 itself; restore73_q4eng.sh gives it back at the end and as the unit's ExecStopPost.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_persona_a1.log; mkdir -p $H/raw; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }; BUSY=/tmp/apollo-busy.qwen4eng
D=/mnt/models/q4eng; PORT=8190; TPORT=18190; URL=http://127.0.0.1:$TPORT
MODEL=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='~/q4eng/buun-1c48293/build_sm60/bin'
ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; FLAGS="-ngl 99 -fit off -sm tensor -c 81920 -ctk f16 -ctv f16 -np 1 --cache-ram 0 --jinja"
PEL=$H/raw/pelican_q4_a1; TUN=
take() {
  curl -s -m 180 -X POST 127.0.0.1:8099/wake > /dev/null 2>&1; systemctl --user stop apollo-wake-proxy
  for i in $(seq 30); do rx true 2>/dev/null && break; sleep 5; done
  rx "test -s $BUSY && kill -0 \$(cat $BUSY) 2>/dev/null || { setsid nohup sleep 86400 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY; }"
  P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  $R/tools/benchmark_lock.sh acquire "persona amendment on .73" $$ > /dev/null
  log "take: proxy $(systemctl --user is-active apollo-wake-proxy), busy lock $(rx "cat $BUSY"), daily stopped (${P:-none}), llama-server now $(rx 'pgrep -x llama-server || echo none')"
}
up() {
  rx "mkdir -p $D; $ENV setsid nohup $BB/llama-server -m $MODEL $FLAGS --host 127.0.0.1 --port $PORT > $D/server_a1_$1.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & TUN=$!
  for i in $(seq 120); do curl -s -m 3 $URL/health | grep -q ok && return 0; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 3; done; return 1
}
down() { rx "kill \$(cat $D/server.pid) 2>/dev/null"; [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=
  for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done; }
pel() {
  grep -q "\"arm\": \"$1\", \"rep\": $2," $PEL/pelican_q4_a1.jsonl 2>/dev/null && { log "$1 r$2 already done"; return 0; }
  up "$1_r$2" || { log "$1 r$2 server did not come up"; down; return 1; }
  $PY $H/pelican_q4_a1.py $URL $1 $2 $PEL >> $H/raw/pelican_a1_run.log 2>&1; log "$1 r$2 rc=$?: $(tail -1 $PEL/pelican_q4_a1.jsonl | cut -c1-220)"; down
}
log "chain start"; take
for rep in 1 2 3 4 5; do if [ $((rep % 2)) = 1 ]; then pel PCTRL $rep; pel PPERS $rep; else pel PPERS $rep; pel PCTRL $rep; fi; done
for f in $(rx "ls $D/server_a1_*.log 2>/dev/null"); do scp -q $HOST:$f $H/raw/ 2>/dev/null; done; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/server_a1_*.log 2>/dev/null
log PERSONA_A1_DONE
$H/restore73_q4eng.sh
