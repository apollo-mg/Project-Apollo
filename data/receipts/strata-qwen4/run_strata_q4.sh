#!/bin/bash
# PREREG_STRATA_QWEN4.md on the desktop: Strata Qwen4-35B-A3B Compact, loop off (QSCG, QSCV) then loop on (QSCVL, QSCGR).
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/strata-qwen4; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; mkdir -p $H/raw; log() { echo "$(date '+%F %T') $*" >> $S; }
URL=http://127.0.0.1:8085
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
FLAGS="--family qwen4-35b-a3b --model compact --context 32k --kv fp16 --vision off --parallel 1 --mtp off --drafting off --ple q4 --effort high --tune skip --access local --port 8085 --deterministic --yes --no-tui"

stop() { timeout 120 $HOME/.local/bin/strata launch --stop >> $S 2>&1; for i in $(seq 30); do ss -ltn | grep -q ":8085 " || return 0; sleep 2; done; log "ABORT: port 8085 still held"; exit 1; }
start() {  # $1 = on|off
  timeout 600 $HOME/.local/bin/strata launch $FLAGS --loop $1 >> $H/raw/launch_loop$1.log 2>&1 || { log "ABORT: launch loop $1 rc=$?"; exit 1; }
  for i in $(seq 120); do curl -s -m 3 $URL/health | grep -q '"loaded": true' && break; sleep 5; done
  curl -s -m 3 $URL/health | grep -q '"loaded": true' || { log "ABORT: server (loop $1) not loaded"; exit 1; }
  E=$(ls -t $HOME/.local/state/strata/launch/*.engine.log | head -1)
  log "server loop $1 up: $(grep -o 'q4lite: loop T=[^ ]* core=[^ ]*' $E | tail -1 || true) $(grep -o 'tier: [0-9]* of [0-9]* chunks' $E | tail -1)"
}
meta() { $PY -c 'import json,sys; print(json.dumps({"model": "Strata Qwen4-35B-A3B-Compact.strata (57bd0ebb) + PLE-Q4.gguf (2d98fe1c)", "engine": "strata-q4-lite 0.1.75.1 linux-x86_64-hip-rx9070, control 0.1.75.2 (app 0.2.28)", "loop": sys.argv[1], "flags": sys.argv[2], "host": "desktop RX 9070 XT", "prereg": "strata-qwen4/PREREG_STRATA_QWEN4.md"}))' "$1" "$FLAGS"; }
arm() {  # $1 arm, $2 loop label, $3 off|on
  [ -s $QA/raw/main_$1.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )) -ge 240 ] && { log "$1 already complete"; return 0; }
  if [ "$3" = off ]; then
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 1024 --timeout 900 --usage --skip-slot --no-think-check --chat-only --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  else
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 16384 --timeout 3600 --usage --skip-slot --no-think-check --chat-only --thinking --sampling "$SAMP" --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  fi
  log "$1 rc=$? rows=$(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 ))"
}

log "chain start; $($HOME/.local/bin/strata --version | head -1)"
ss -ltn | grep -q ":8085 " && stop
start off; arm QSCG "loop off" off; arm QSCV "loop off" on; stop
start on;  arm QSCVL "loop on (2 steps)" on; arm QSCGR "loop on (bypassed: thinking off)" off; stop
log "CHAIN_DONE"
