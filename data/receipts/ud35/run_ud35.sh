#!/bin/bash
# PREREG_UD35.md on .73 (NODE73 = user@host): waits for the checked download, then U2X (thinking off) and U2XV (on).
# Server, flags, build and library are those of qwen4-decensor/run_decensor.sh. "restore" gives .73 back (also the unit's ExecStopPost).
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/ud35; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; S=$D/state.log
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 $H "$1"; }
G=/mnt/models/q4ud35; T=18194; URL=http://127.0.0.1:$T; TUN=; BUSY=/tmp/apollo-busy.ud35-run; N=Qwen4-35B-A3B-UD-IQ2_XS; M=$G/$N-00001-of-00002.gguf
BB='~/q4eng/buun-e851c8a/build_sm60/bin'; FIX='$HOME/q4eng/cvec-fix2'; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
intent() { $PY $R/tools/intent.py post id=ud35 state=$1 host=.73 job=abstend-m1 owner=claude gpus=0-1 eta=90m note="$2" >/dev/null 2>&1; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
down() { [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=; rx "test -s $G/u35.pid && kill \$(cat $G/u35.pid) 2>/dev/null; rm -f $G/u35.pid"; gone || log "WARNING: a server is still running"; }
if [ "${1:-}" = restore ]; then
  down; rx "test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"; systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done
  A=$(curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1 | tail -1)
  log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), daily answered '$A'"; intent done "daily is back"; exit 0; fi
up() {
  rx "cd $G; CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal LD_LIBRARY_PATH=$FIX setsid nohup $BB/llama-server -m $M $F --host 127.0.0.1 --port 8194 > $G/u35_$1.log 2>&1 < /dev/null & echo \$! > $G/u35.pid"
  ssh -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -N -L $T:127.0.0.1:8194 $H & TUN=$!
  for i in $(seq 300); do curl -s -m 2 $URL/health 2>/dev/null | grep -q ok && return 0; rx "kill -0 \$(cat $G/u35.pid)" 2>/dev/null || break; sleep 2; done
  log "$1 did not come up: $(rx "grep -aE 'error|abort|failed' $G/u35_$1.log | tail -2" | tr '\n' ' ' | cut -c1-300)"; down; return 1; }
arm() { # arm, run_main options...
  local a=$1; shift; up $a || return 1
  [ "$(rx "grep -c cvec-fix2/libllama /proc/\$(cat $G/u35.pid)/maps")" -gt 0 ] || { log "$a: not the library of the original's runs; arm skipped"; down; return 1; }
  local g; g=$($PY $D/../ds41-h2h/prompt_gate.py $URL 2>/dev/null | grep -oE '[0-9a-f]{64}' | tail -1); [ -n "$g" ] || { log "$a: no prompt hash"; down; return 1; }
  log "$a up; prompts ${g:0:12} (original 78ff2da9d785); cards $(rx 'nvidia-smi --query-gpu=memory.used --format=csv,noheader' | paste -sd' ')"
  (cd $Q && $PY -s run_main.py --url $URL --arm $a --usage --neutral-penalties "$@" --meta "{\"model\": \"unsloth/Qwen4-35B-A3B-GGUF@e1bd2361 UD-IQ2_XS (Dynamic v3.5), table = the daily file on Optane\", \"build\": \"buun e851c8a1f build_sm60 + qwen4exp-cvec.patch\", \"placement\": \"$F\", \"clocks\": \"$CLK\", \"prereg\": \"data/receipts/ud35/PREREG_UD35.md\"}") > $D/raw/run_$a.log 2>&1
  log "$a rc=$? rows=$(grep -c '"id"' $Q/raw/main_$a.jsonl) speed $(rx "grep -aE 'eval time' $G/u35_$a.log | tail -1" | grep -oE '[0-9.]+ tokens per second' | tail -1)"; down; }
for i in $(seq 720); do rx "grep -q GET_DONE $G/get.log" 2>/dev/null && break; sleep 5; done
[ "$(rx "grep -c '^ok ' $G/get.log")" = 2 ] || { log "ABORT: download not complete or checksum wrong"; exit 1; }
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 21600 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Unsloth Dynamic v3.5 2-bit Qwen 4, M1"; CLK=$(rx 'nvidia-smi --query-gpu=clocks.max.sm,power.limit --format=csv,noheader' | paste -sd';')
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_UD35.md); part 1 and the table match the publisher's sha256; clocks $CLK; build $(rx 'git -C ~/q4eng/buun-e851c8a log -1 --format=%h') + libllama $(rx "sha256sum $FIX/libllama.so.0" | cut -c1-16)"
arm U2X --max-tokens 1024 --timeout 600
arm U2XV --max-tokens 16384 --timeout 3600 --thinking --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
log ALL_DONE
