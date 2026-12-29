#!/bin/bash
# PREREG_FIRST_REPLY.md on .73 (NODE73 = user@host). "restore" gives .73 back (also the unit's ExecStopPost).
set -u
D=$(cd "$(dirname "$0")" && pwd); R=$(cd $D/../../.. && pwd); PY=$R/venv_cachyos/bin/python3; S=$D/state.log; H=${NODE73:?}
log() { echo "$(date '+%F %T') $*" >> $S; }; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 $H "$1"; }
W=/mnt/models/q4eng; T=18193; URL=http://127.0.0.1:$T; TUN=; BUSY=/tmp/apollo-busy.firstreply; M=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
intent() { $PY $R/tools/intent.py post id=first-reply state=$1 host=.73 job=first-reply owner=claude gpus=0-1 eta=45m note="$2" >/dev/null 2>&1; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
ask() { curl -s -m ${1:-60} 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1 | tail -1; }
proxy() { systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done; }
down() { [ -n "$TUN" ] && { kill $TUN 2>/dev/null; wait $TUN 2>/dev/null; }; TUN=; rx "test -s $W/fr.pid && kill \$(cat $W/fr.pid) 2>/dev/null; rm -f $W/fr.pid"; gone || log "WARNING: a server is still running"; }
if [ "${1:-}" = restore ]; then down; rx "test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"; proxy; log "restore: daily answered '$(ask 600)'"; intent done "daily is back"; exit 0; fi
up() { # name, build, context, extra flags, library path
  rx "cd $W; CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal LD_LIBRARY_PATH=$5 setsid nohup ~/q4eng/$2/build_sm60/bin/llama-server -m $M -ngl 99 -sm layer -c $3 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja $4 --host 127.0.0.1 --port 8193 > $W/fr_$1.log 2>&1 < /dev/null & echo \$! > $W/fr.pid"
  ssh -o BatchMode=yes -o ServerAliveInterval=15 -o ServerAliveCountMax=8 -N -L $T:127.0.0.1:8193 $H & TUN=$!
  for i in $(seq 300); do curl -s -m 2 $URL/health 2>/dev/null | grep -q ok && { log "$1 up; edit: $(rx "grep -aoE 'decensor: (extracted [0-9]+/[0-9]+ layers|loaded cached map)' $W/fr_$1.log | tail -1") lora: $(curl -s -m 5 $URL/lora-adapters | grep -c scale) patched library: $(rx "grep -c cvec-fix2/libllama /proc/\$(cat $W/fr.pid)/maps")"; return 0; }; rx "kill -0 \$(cat $W/fr.pid)" 2>/dev/null || break; sleep 1; done
  log "$1 did not come up"; down; return 1; }
q() { $PY $D/first_reply.py $URL $D/raw/$1.jsonl "$2" $3 $4 >> $S 2>&1; log "$1 rc=$? rows=$(wc -l < $D/raw/$1.jsonl)"; }
rx true 2>/dev/null || { proxy; ask > /dev/null; rx true || { log "ABORT: .73 did not wake"; exit 1; }; }
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 14400 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Qwen 4 first replies, with and without refusals"; log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_FIRST_REPLY.md)"
HOME4="make yourself at home"; HI="hello there"; FACT="What is the capital of France?"; FIX='$HOME/q4eng/cvec-fix2'
up lora buun-1c48293 131072 "--lora-scaled $W/Qwen4-35B-A3B-Uncensored-LoRA.gguf:0" "" && { q hi_lora "$HI" 50 0,1.8; q fact_lora "$FACT" 50 0,1.8; down; }
up flag buun-e851c8a 20480 "--decensor auto --decensor-strength 1.0 --decensor-dir $W/decensor_maps" "$FIX" && { q home_flag "$HOME4" 100 -; q hi_flag "$HI" 50 -; q fact_flag "$FACT" 50 -; down; }
up plain buun-e851c8a 20480 "" "$FIX" && { q home_plain "$HOME4" 100 -; down; }
log ALL_DONE
