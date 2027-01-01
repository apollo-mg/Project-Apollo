#!/bin/bash
# PREREG_AGNES.md, addendum 2, on .73 (NODE73 = user@host): Agnes with Qwen 4's template, thinking on. Start it with TimeoutStopSec=900, or the restore step is cut off. From agent-venus/run_venus_agnes.sh.
# Server, flags, build and library are those of qwen4-decensor/run_decensor.sh. "restore" gives .73 back (also the unit's ExecStopPost).
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/agnes; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; S=$D/state_swap_on.log
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 $H "$1"; }
G=/mnt/models/agnes-3.1-flash; T=18194; URL=http://127.0.0.1:$T; TUN=; BUSY=/tmp/apollo-busy.agnes-swap-on;
BB='~/q4eng/buun-e851c8a/build_sm60/bin'; FIX='$HOME/q4eng/cvec-fix2'; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
intent() { $PY $R/tools/intent.py post id=agnes-swap-on state=$1 host=.73 job=abstend-m1 owner=claude gpus=0-1 eta=3h note="$2" >/dev/null 2>&1; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
down() { [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=; rx "test -s $G/um.pid && kill \$(cat $G/um.pid) 2>/dev/null; rm -f $G/um.pid"; gone || log "WARNING: a server is still running"; }
if [ "${1:-}" = restore ]; then
  down; rx "test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"; systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done
  A=$(curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1 | tail -1)
  log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), daily answered '$A'"; intent done "daily is back"; exit 0; fi
up() {
  rx "cd $G; CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal LD_LIBRARY_PATH=$FIX setsid nohup $BB/llama-server -m $M $F --chat-template-file $G/$J --host 127.0.0.1 --port 8194 > $G/um_$1.log 2>&1 < /dev/null & echo \$! > $G/um.pid"
  ssh -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -N -L $T:127.0.0.1:8194 $H & TUN=$!
  for i in $(seq 300); do curl -s -m 2 $URL/health 2>/dev/null | grep -q ok && return 0; rx "kill -0 \$(cat $G/um.pid)" 2>/dev/null || break; sleep 2; done
  log "$1 did not come up: $(rx "grep -aE 'error|abort|failed' $G/um_$1.log | tail -2" | tr '\n' ' ' | cut -c1-300)"; down; return 1; }
arm() { # arm, prompt hash it must have, run_main options... (M = file, W = name, J = template)
  local a=$1 want=$2; shift 2; up $a || return 1
  [ "$(rx "grep -c cvec-fix2/libllama /proc/\$(cat $G/um.pid)/maps")" -gt 0 ] || { log "$a: not the library of the original's runs; arm skipped"; down; return 1; }
  local g; g=$($PY $D/../ds41-h2h/prompt_gate.py $URL 2>/dev/null | grep -oE '[0-9a-f]{64}' | tail -1); [ "${g:0:12}" = "$want" ] || { log "$a: prompts ${g:0:12}, not $want; arm skipped"; down; return 1; }
  log "$a up; prompts ${g:0:12} as required; template $J; cards $(rx 'nvidia-smi --query-gpu=memory.used --format=csv,noheader' | paste -sd' ')"
  (cd $Q && $PY -s run_main.py --url $URL --arm $a --usage --neutral-penalties "$@" --meta "{\"model\": \"$W\", \"build\": \"buun e851c8a1f build_sm60 + qwen4exp-cvec.patch\", \"placement\": \"$F\", \"clocks\": \"$CLK\", \"template\": \"$J\", \"prereg\": \"data/receipts/agnes/PREREG_AGNES.md addendum 2\"}") > $D/raw/run_$a.log 2>&1
  log "$a rc=$? rows=$(grep -c '"id"' $Q/raw/main_$a.jsonl) speed $(rx "grep -aE 'eval time' $G/um_$a.log | tail -1" | grep -oE '[0-9.]+ tokens per second' | tail -1)"; down; }
# .73 sleeps when idle: one question to the daily wakes it
curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | grep -q ready || log "WARNING: the daily did not answer before the start"
rx "cd $G && sha256sum template_qwen4.jinja template_agnes.jinja" | grep -cE "^(50383841da44|07d4185677c1)" | grep -qx 2 || { log "ABORT: templates missing or changed"; exit 1; }
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 18000 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Agnes with the Qwen 4 template, thinking on, M1"; CLK=$(rx 'nvidia-smi --query-gpu=clocks.applications.gr,power.limit --format=csv,noheader' | paste -sd';')
log "start; clock setting $CLK; libllama $(rx "sha256sum $FIX/libllama.so.0" | cut -c1-16)"
M=$G/Agnes-3.1-Flash-Q4_K_M.gguf; W="Agnes-AI Agnes-3.1-Flash Q4_K_M"; J=template_qwen4.jinja; arm AGQTV 78ff2da9d785 --max-tokens 16384 --timeout 3600 --thinking --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
log ALL_DONE
