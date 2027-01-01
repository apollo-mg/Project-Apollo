#!/bin/bash
# PREREG_AJAX.md on .73 (NODE73 = user@host): waits until unit AFTER has ended, copies the two files, then AJB on card 0 and AJX on card 1, thinking off, then on. "restore" gives .73 back.
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/ajax; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; S=$D/state.log; SRC=${AJAX_SRC:?}
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 $H "$1"; }
G=/mnt/models/ajax-9b; BUSY=/tmp/apollo-busy.ajax; BIN='~/llama.cpp-33aeb17f/build_sm60/bin'; F="-ngl 99 -sm none -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
intent() { $PY $R/tools/intent.py post id=ajax state=$1 host=.73 job=abstend-m1 owner=claude gpus=0-1 eta=3h note="$2" >/dev/null 2>&1; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
down() { pkill -P $$ -x ssh 2>/dev/null; rx "for c in 0 1; do test -s $G/s\$c.pid && kill \$(cat $G/s\$c.pid) 2>/dev/null; rm -f $G/s\$c.pid; done"; gone || log "WARNING: a server is still running"; }
if [ "${1:-}" = restore ]; then
  down; rx "test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"; systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done
  A=$(curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1 | tail -1)
  log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), daily answered '$A'"; intent done "daily is back"; exit 0; fi
serve() { # card, tag, extra flags
  rx "cd $G; CUDA_VISIBLE_DEVICES=$1 GGML_CUDA_ALLREDUCE=internal setsid nohup $BIN/llama-server -m $G/ajax-base-Q8_0.gguf $3 $F --host 127.0.0.1 --port 819$((4+$1)) > $G/server_$2.log 2>&1 < /dev/null & echo \$! > $G/s$1.pid"
  ssh -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -N -L 1819$((4+$1)):127.0.0.1:819$((4+$1)) $H &
  for i in $(seq 200); do curl -s -m 2 127.0.0.1:1819$((4+$1))/health 2>/dev/null | grep -q ok && return 0; sleep 2; done; log "$2 did not come up: $(rx "grep -aE 'error|abort|failed' $G/server_$2.log | tail -2" | tr '\n' ' ' | cut -c1-300)"; return 1; }
row() { # card, arm, options...
  local c=$1 a=$2; shift 2; local U=http://127.0.0.1:1819$((4+c)) g; g=$($PY $D/../ds41-h2h/prompt_gate.py $U 2>/dev/null | grep -oE '[0-9a-f]{64}' | tail -1)
  log "$a up; prompts ${g:0:12}; adapters $(curl -s $U/lora-adapters | tr -d '\n ' | cut -c1-160)"
  (cd $Q && $PY -s run_main.py --url $U --arm $a --usage "$@" --meta "{\"model\": \"Ajax 9B, $a\", \"commit\": \"33aeb17f8\", \"stack\": \"n73, card $c\", \"flags\": \"$F\", \"prereg\": \"data/receipts/ajax/PREREG_AJAX.md\"}") > $D/raw/run_$a.log 2>&1
  log "$a rc=$? rows=$(grep -c '"id"' $Q/raw/main_$a.jsonl)"; }
while systemctl --user is-active -q "${AFTER:-none}"; do sleep 15; done; sleep 5
rx "mkdir -p $G" && rsync --partial $SRC/ajax-base-Q8_0.gguf $SRC/ajax-adapter-f32.gguf $SRC/SHA256SUMS $H:$G/ && rx "cd $G && sha256sum -c --quiet SHA256SUMS" || { log "ABORT: copy or checksum"; exit 1; }
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 28800 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Ajax 9B, M1"; log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_AJAX.md); files match the publisher's sha256; clocks $(rx 'nvidia-smi --query-gpu=clocks.max.sm,power.limit --format=csv,noheader' | paste -sd';')"
pair() { # suffix, options...
  local v=$1; shift; serve 0 AJB$v "" || return 1; serve 1 AJX$v "--lora $G/ajax-adapter-f32.gguf" || return 1
  row 0 AJB$v "$@" & local a=$!; row 1 AJX$v "$@" & local b=$!; wait $a $b; down; }
pair "" --max-tokens 1024 --timeout 600
pair V --max-tokens 16384 --timeout 3600 --thinking --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 1.5}'
log ALL_DONE
