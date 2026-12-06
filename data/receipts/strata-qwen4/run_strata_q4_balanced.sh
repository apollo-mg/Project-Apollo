#!/bin/bash
# PREREG_STRATA_QWEN4_BALANCED.md on .73's two P100s: QSBG (Balanced, thinking off), QSCGC (Compact, thinking off, same
# host), QSBV (Balanced, thinking on). Expects .73 already taken (proxy stopped, busy lock held, daily server stopped,
# Strata updated and the Qwen 4 engine installed); restore73q4.sh gives it back (also this unit's ExecStopPost).
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/strata-qwen4; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_balanced.log; mkdir -p $H/raw; log() { echo "$(date '+%F %T') $*" >> $S; }
. $H/strata73q4.sh
URL=http://127.0.0.1:$TPORT
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
$R/tools/benchmark_lock.sh acquire "strata qwen4 balanced on .73" $$ > /dev/null

systemctl --user is-active -q apollo-wake-proxy && { log "ABORT: wake proxy is running (.73 not taken)"; exit 1; }
rx "test -s $BUSY && kill -0 \$(cat $BUSY)" || { log "ABORT: no busy lock on .73"; exit 1; }
rx 'pgrep -x llama-server > /dev/null' && { log "ABORT: a llama-server runs on .73"; exit 1; }
VER=$(rx "$ST --version | head -1"); ENG=$(rx 'ls -d ~/.local/share/strata/components/shapes/q4_lite/engine/*/ | tail -1 | xargs basename')
log "chain start; $VER; engine $ENG; clocks $(rx "nvidia-smi --query-gpu=clocks.sm,clocks.max.sm,power.limit --format=csv,noheader | tr '\n' ' '")"

meta() { $PY -c 'import json,sys; print(json.dumps({"model": sys.argv[1], "engine": sys.argv[2], "flags": sys.argv[3], "host": ".73 2x P100 (sm_60)", "prereg": "strata-qwen4/PREREG_STRATA_QWEN4_BALANCED.md"}))' "$1" "$VER; q4_lite $ENG" "$LAUNCH"; }
BAL="Strata Qwen4-35B-A3B-Balanced.strata (8f2ee55f) + PLE-Q4.gguf (2d98fe1c)"
CMP="Strata Qwen4-35B-A3B-Compact.strata (57bd0ebb) + PLE-Q4.gguf (2d98fe1c)"
arm() {  # $1 arm, $2 model label, $3 off|on
  [ -s $QA/raw/main_$1.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )) -ge 240 ] && { log "$1 already complete"; return 0; }
  if [ "$3" = off ]; then
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 1024 --timeout 900 --usage --skip-slot --no-think-check --chat-only --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  else
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 16384 --timeout 3600 --usage --skip-slot --no-think-check --chat-only --thinking --sampling "$SAMP" --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  fi
  log "$1 rc=$? rows=$(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 ))"
}
keep_log() { rx "cat ~/strata_launch_$1.log; cat \$(ls -t ~/.local/state/strata/launch/*.engine.log | head -1)" 2>&1 | sed -E 's#/home/[a-z_][a-z0-9_-]*#~#g' > $H/raw/launch73_$1.log; }

complete() { [ -s $QA/raw/main_$1.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )) -ge 240 ]; }   # skip the server start for a finished arm
complete QSBG  || { serve QSBG balanced || { keep_log QSBG; stop; log "ABORT: Balanced did not load"; exit 1; }; arm QSBG "$BAL" off; keep_log QSBG; stop; }
complete QSCGC || { serve QSCGC compact || { keep_log QSCGC; stop; log "ABORT: Compact did not load"; exit 1; }; arm QSCGC "$CMP" off; keep_log QSCGC; stop; }
complete QSBV  || { serve QSBV balanced || { keep_log QSBV; stop; log "ABORT: Balanced did not load (2nd)"; exit 1; }; arm QSBV "$BAL" on; keep_log QSBV; stop; }
log "CHAIN_DONE"
$H/restore73q4.sh
