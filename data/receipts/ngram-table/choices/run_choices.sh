#!/bin/bash
# choices/PREREG_CHOICES.md on .73 (NODE73 = user@host). From gentle/run_gentle.sh. Start with TimeoutStopSec=900; "restore" gives .73 back (the unit's ExecStopPost).
set -u
R=$(cd "$(dirname "$0")/../../../.." && pwd); D=$R/data/receipts/ngram-table; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; S=$D/choices/state.log
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 $H "$1"; }
W='$HOME/q4eng/table-gentle'; T=18196; URL=http://127.0.0.1:$T; TUN=; BUSY=/tmp/apollo-busy.table-choices
M=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='$HOME/q4eng/buun-e851c8a/build_sm60/bin'; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
intent() { $PY $R/tools/intent.py post id=table-choices state=$1 host=.73 job=abstend-m1 owner=claude gpus=0-1 eta=90m note="$2" >/dev/null 2>&1; }
ask() { curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1 | tail -1; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
down() { [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=; rx "test -s $W/srv.pid && kill \$(cat $W/srv.pid) 2>/dev/null; rm -f $W/srv.pid"; gone || log "WARNING: a server is still running"; }
if [ "${1:-}" = restore ]; then
  down; rx "test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"; systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done
  log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), daily answered '$(ask)'"; intent done "daily is back"; exit 0; fi
up() { # name of the leg, scale
  rx "cd $W; $2 CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal LD_LIBRARY_PATH=$W setsid nohup $BB/llama-server -m $M $F --host 127.0.0.1 --port 8196 > $W/srv_$1.log 2>&1 < /dev/null & echo \$! > $W/srv.pid"
  ssh -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -N -L $T:127.0.0.1:8196 $H & TUN=$!
  for i in $(seq 300); do curl -s -m 2 $URL/health 2>/dev/null | grep -q ok && break; rx "kill -0 \$(cat $W/srv.pid)" 2>/dev/null || break; sleep 2; done
  curl -s -m 2 $URL/health 2>/dev/null | grep -q ok || { log "$1 did not come up: $(rx "grep -aE 'error|abort|failed' $W/srv_$1.log | tail -2" | tr '\n' ' ' | cut -c1-300)"; down; return 1; }
  [ "$(rx "grep -c table-gentle/libllama /proc/\$(cat $W/srv.pid)/maps")" -gt 0 ] || { log "$1: wrong library; leg skipped"; down; return 1; }
  [ -z "$2" ] || rx "grep -aq '$3' $W/srv_$1.log" || { log "$1: the server did not report '$3'; leg skipped"; down; return 1; }
  log "$1 up; server says: $(rx "grep -a EXPERIMENT: $W/srv_$1.log | head -1")"; }
mc() { # arm, switches, what the server must report
  up $1 "$2" "$3" || return 1; local k; for k in "" blind; do $PY $D/choices/ask_choices.py $URL $1 $k >> $D/choices/raw/run_$1.log 2>&1; log "$1 ${k:-choices} rc=$? rows=$(wc -l < $D/choices/raw/${k:-choices}_$1.jsonl)"; done; down; }
END=$(date -d 'tomorrow 00:45' +%s)                                                         # the Agnes run takes .73 at 01:00
code() { # same; a run that is not finished at 00:45 is cut, kept apart and not scored
  [ $(( END - $(date +%s) )) -gt 2400 ] || { log "$1 code not started: too close to 00:45"; return 1; }
  up $1_code "$2" "$3" || return 1; rx "mkdir -p $W/hep && cp ~/q4eng/table-off/hep/hep_eval.py $W/hep/ && ln -sf ~/hep/humanevalplus.jsonl $W/hep/ && grep -q cache_prompt $W/hep/hep_eval.py" || { log "$1: coding script differs"; down; return 1; }
  rx "cd $W/hep && HEP_ENDPOINT=http://127.0.0.1:8196/v1/chat/completions HEP_MODEL=Qwen4-35B-A3B-UD-IQ4_XS-table-$1 HEP_TEMP=0 HEP_K=1 HEP_THINK=0 HEP_MAXTOK=2048 HEP_PRESENCE_PENALTY=0 HEP_REPEAT_PENALTY=1 HEP_PREFIX=$1 HEP_TAG=code timeout $(( END - $(date +%s) )) /usr/bin/python3 -u hep_eval.py" > $D/choices/raw/code_$1.log 2>&1
  local rc=$?; [ $rc = 0 ] && rx "cat $W/hep/$1_results_code.json" > $D/choices/raw/code_$1.json; log "$1 code rc=$rc $(grep 'RAW pass@1' $D/choices/raw/code_$1.log)"; down; }
while systemctl --user is-active kvswap-s27 kvswap-s27b | grep -qE '^(active|activating|deactivating)$'; do sleep 15; done; sleep 20
[ "$(date +%F)" = 2027-01-01 ] && [ $(( END - $(date +%s) )) -gt 4500 ] || { log "ABORT: too late to finish before the Agnes run"; exit 1; }
[ "$(ask)" = ready ] || log "WARNING: the daily did not answer before the start"   # wakes .73
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 12000 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Qwen 4 with an average or a wrong-row n-gram table: four choices, code"; CLK=$(rx 'nvidia-smi --query-gpu=clocks.applications.gr,power.limit --format=csv,noheader' | paste -sd';')
log "start; prereg $(git -C $R log -1 --format=%h -- $D/choices/PREREG_CHOICES.md); clocks $CLK; libllama $(rx "sha256sum $W/libllama.so.0" | cut -c1-16)"
log "average push file $(rx "sha256sum $W/push.f32" | cut -c1-16), questions $(sha256sum $D/choices/choices.json | cut -c1-16)"
A="QWEN4_TABLE_FIXED=push.f32 QWEN4_TABLE_GAIN=1"; AR="fixed table push, gain 1.000"; X="QWEN4_TABLE_SHIFT=1234567"; XR="table rows shifted by 1234567"
mc T1 "QWEN4_TABLE_SHIFT=0" ""; mc TA "$A" "$AR"; mc TW "$X" "$XR"; code TA "$A" "$AR"; code TW "$X" "$XR"
log ALL_DONE
