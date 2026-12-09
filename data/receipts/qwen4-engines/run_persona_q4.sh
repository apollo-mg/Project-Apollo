#!/bin/bash
# PREREG_PERSONA_Q4.md on .73: template gate, M1 QPC/QPP/QPN (thinking off), pelicans PCTRL/PPERS x5 (alternating, fresh server each), then M1
# QPCV/QPPV (thinking on). Takes .73 itself; restore73_q4eng.sh gives it back at the end and as the unit's ExecStopPost.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_persona.log; mkdir -p $H/raw; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }; BUSY=/tmp/apollo-busy.qwen4eng
D=/mnt/models/q4eng; PORT=8190; TPORT=18190; URL=http://127.0.0.1:$TPORT
MODEL=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='~/q4eng/buun-1c48293/build_sm60/bin'
ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; FLAGS="-ngl 99 -fit off -sm tensor -c 32768 -ctk f16 -ctv f16 -np 1 --cache-ram 0 --jinja"
PERSONA="$(cat $H/persona_maestro.txt)"; PEL=$H/raw/pelican_q4
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
TUN=
take() {
  curl -s -m 180 -X POST 127.0.0.1:8099/wake > /dev/null 2>&1; systemctl --user stop apollo-wake-proxy   # wake through the proxy, then pause it
  for i in $(seq 30); do rx true 2>/dev/null && break; sleep 5; done
  rx "test -s $BUSY && kill -0 \$(cat $BUSY) 2>/dev/null || { setsid nohup sleep 86400 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY; }"
  P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  $R/tools/benchmark_lock.sh acquire "persona test on .73" $$ > /dev/null
  log "take: proxy $(systemctl --user is-active apollo-wake-proxy), busy lock $(rx "cat $BUSY"), daily stopped (${P:-none}), llama-server now $(rx 'pgrep -x llama-server || echo none')"
}
up() {  # up TAG: fresh server, tunnel, wait until healthy (or the server died)
  rx "mkdir -p $D; $ENV setsid nohup $BB/llama-server -m $MODEL $FLAGS --host 127.0.0.1 --port $PORT > $D/server_$1.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & TUN=$!
  for i in $(seq 120); do curl -s -m 3 $URL/health | grep -q ok && return 0; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 3; done; return 1
}
down() { rx "kill \$(cat $D/server.pid) 2>/dev/null"; [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=
  for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done; }
meta() { $PY -c 'import json,sys; print(json.dumps({"model": "unsloth/Qwen4-35B-A3B-GGUF@85a51187 UD-IQ4_XS (table on Optane)", "engine": "buun 1c4829360", "flags": sys.argv[1], "system": sys.argv[2], "host": ".73 2x P100", "prereg": "qwen4-engines/PREREG_PERSONA_Q4.md"}))' "$FLAGS" "$1"; }
m1() {  # m1 ARM persona|none off|on
  [ -s $QA/raw/main_$1.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )) -ge 240 ] && { log "$1 already complete"; return 0; }
  up $1 || { log "$1 server did not come up"; down; return 1; }
  local SYS=(); [ "$2" = persona ] && SYS=(--system "$PERSONA"); [ "$2" = neutral ] && SYS=(--system "You are a helpful assistant.")
  if [ "$3" = off ]; then
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 1024 --timeout 900 --usage "${SYS[@]}" --meta "$(meta $2)" ) > $H/raw/run_$1.log 2>&1
  else
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 16384 --timeout 3600 --usage --thinking --sampling "$SAMP" "${SYS[@]}" --meta "$(meta $2)" ) > $H/raw/run_$1.log 2>&1
  fi
  log "$1 rc=$? rows=$(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 ))"; down
}
pel() {  # pel ARM REP
  grep -q "\"arm\": \"$1\", \"rep\": $2," $PEL/pelican_q4.jsonl 2>/dev/null && { log "$1 r$2 already done"; return 0; }
  up "$1_r$2" || { log "$1 r$2 server did not come up"; down; return 1; }
  $PY $H/pelican_q4.py $URL $1 $2 $PEL >> $H/raw/pelican_run.log 2>&1; log "$1 r$2 rc=$?: $(tail -1 $PEL/pelican_q4.jsonl | cut -c1-200)"; down
}
log "chain start"; take
if ! grep -q 'GATE PASS' $H/raw/template_gate_persona.log 2>/dev/null; then
  up gate || { log "gate server did not come up"; down; log PERSONA_CHAIN_ABORTED; $H/restore73_q4eng.sh; exit 1; }
  $PY $H/gate_template_q4.py $URL $H/persona_maestro.txt $H/raw/template_gate_persona.txt > $H/raw/template_gate_persona.log 2>&1; G=$?
  log "template gate rc=$G: $(tail -1 $H/raw/template_gate_persona.log)"; down
  [ $G = 0 ] || { log PERSONA_CHAIN_ABORTED; $H/restore73_q4eng.sh; exit 1; }
fi
m1 QPC none off; m1 QPP persona off; m1 QPN neutral off
for rep in 1 2 3 4 5; do if [ $((rep % 2)) = 1 ]; then pel PCTRL $rep; pel PPERS $rep; else pel PPERS $rep; pel PCTRL $rep; fi; done
m1 QPCV none on; m1 QPPV persona on
for f in $(rx "ls $D/server_Q*.log $D/server_P*.log 2>/dev/null"); do scp -q $HOST:$f $H/raw/ 2>/dev/null; done; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/server_QP*.log $H/raw/server_P*_r*.log 2>/dev/null
log PERSONA_CHAIN_DONE
# Optional follow-on in the same .73 window: runs only if its script and READY marker were committed before this point.
[ -f $H/vbrfloor.READY ] && [ -x $H/run_vbrfloor_q4.sh ] && { log "follow-on: run_vbrfloor_q4.sh --inner"; $H/run_vbrfloor_q4.sh --inner; }
$H/restore73_q4eng.sh
