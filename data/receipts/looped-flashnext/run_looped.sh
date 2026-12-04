#!/bin/bash
# PREREG_LOOPED_FN.md: Flash-Next UD-IQ4_XS on the looped Strata fork (.194), T = 1 and T = 2, M1 thinking off and on,
# then a T = 1 replay after a restart. Runs on the desktop; the server runs on .194 (strata_fn_T1.json / T2.json there).
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/looped-flashnext; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; mkdir -p $H/raw; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.194; URL=http://10.0.0.194:8090
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0.0}'
rx() { ssh -o BatchMode=yes $HOST "$1"; }

stop_server() {   # the fork's server ends its engine on SIGTERM; then wait until no GPU process is left
  # identity of the RECORDED pid via its own cmdline (the venv python is a symlink, so /proc/PID/exe is the system interpreter)
  rx 'P=$(cat ~/strata_fn_server.pid 2>/dev/null); [ -n "$P" ] && [ -r /proc/$P/cmdline ] && tr "\0" " " < /proc/$P/cmdline | grep -q "terminal/serve/server.py" && kill $P && timeout 120 tail --pid=$P -f /dev/null; true'
  for i in $(seq 60); do [ "$(rx 'nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l')" = 0 ] && { log "server stopped, GPUs free"; return 0; }; sleep 5; done
  log "ABORT: GPU processes remain after stopping the server"; exit 1
}
start_server() {  # $1 = T1|T2; waits until /health says loaded with that model name
  rx "cd ~/strata-looped; setsid terminal/.venv/bin/python terminal/serve/server.py --engine strata --config ~/strata_fn_$1.json --port 8090 > ~/strata_fn_$1.server.log 2>&1 < /dev/null & echo \$! > ~/strata_fn_server.pid"
  for i in $(seq 360); do
    curl -s -m 5 $URL/health | grep -q "\"model\": \"flashnext-iq4xs-$1\", .*\"loaded\": true" && { log "server $1 up after $((i*5)) s: $(rx 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"; return 0; }
    rx 'kill -0 $(cat ~/strata_fn_server.pid) 2>/dev/null' || { log "ABORT: server $1 died while loading"; exit 1; }
    sleep 5
  done; log "ABORT: server $1 not loaded after 30 min"; exit 1
}
ensure() { curl -s -m 5 $URL/health | grep -q "\"model\": \"flashnext-iq4xs-$1\", .*\"loaded\": true" && { log "server $1 already up"; return 0; }; stop_server; start_server $1; }

meta() { $PY -c 'import json,sys; print(json.dumps({"model": "Qwen3.8-Flash-Next-UD-IQ4_XS (Unsloth, 3 shards, our copy)", "engine": "alesha-pro/Strata feat/looped-qwen4exp aebf1cfa9b40, sm_60 experimental, binary 85e6ddfa", "loop": sys.argv[1], "drafter": "MTP q2_0, --spec 4 --spec-min-p 0.5", "host": ".194 4x P100", "prereg": "looped-flashnext/PREREG_LOOPED_FN.md"}))' "$1"; }
arm() {  # $1 arm, $2 T label, $3 off|on
  [ -s $QA/raw/main_$1.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )) -ge 240 ] && { log "$1 already complete"; return 0; }
  if [ "$3" = off ]; then
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 1024 --timeout 900 --usage --skip-slot --no-think-check --chat-only --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  else
    ( cd $QA && $PY run_main.py --url $URL --arm $1 --max-tokens 16384 --timeout 7200 --usage --skip-slot --no-think-check --chat-only --thinking --sampling "$SAMP" --meta "$(meta "$2")" ) > $H/raw/run_$1.log 2>&1
  fi
  log "$1 rc=$? rows=$(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 ))"
}

log "chain start"
ensure T1; arm FNL1G "T=1 (no adapter)" off; arm FNL1V "T=1 (no adapter)" on
stop_server; start_server T2; arm FNL2G "T=2 (--loop-adapter, --loop-passes 2)" off; arm FNL2V "T=2 (--loop-adapter, --loop-passes 2)" on
stop_server; start_server T1; arm FNL1GR "T=1 (no adapter), replay after restart" off
stop_server
[ "$(rx 'nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l')" = 0 ] && timeout 150 $R/tools/s194.sh off >> $S 2>&1
log "CHAIN_DONE"
