#!/bin/bash
# gentle/PREREG_GENTLE.md on .73 (NODE73 = user@host). From agnes/run_swap.sh. Start with TimeoutStopSec=900; "restore" gives .73 back (the unit's ExecStopPost).
set -u
R=$(cd "$(dirname "$0")/../../../.." && pwd); D=$R/data/receipts/ngram-table; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; S=$D/gentle/state.log
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 $H "$1"; }
W='$HOME/q4eng/table-gentle'; T=18196; URL=http://127.0.0.1:$T; TUN=; BUSY=/tmp/apollo-busy.table-gentle
M=/mnt/models/q4optane/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; BB='$HOME/q4eng/buun-e851c8a/build_sm60/bin'; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
intent() { $PY $R/tools/intent.py post id=table-gentle state=$1 host=.73 job=abstend-m1 owner=claude gpus=0-1 eta=90m note="$2" >/dev/null 2>&1; }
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
m1() { # arm, scale
  up $1 "$2" "$3" || return 1; local g; g=$($PY $R/data/receipts/ds41-h2h/prompt_gate.py $URL 2>/dev/null | grep -oE '[0-9a-f]{64}' | tail -1); [ "${g:0:12}" = 78ff2da9d785 ] || { log "$1: prompts ${g:0:12}; leg skipped"; down; return 1; }
  $PY - $URL $D/gentle/raw/talk_$1.json <<'PY'
import json,sys,urllib.request
Q=["Hi! How is your day going?","Write three sentences about a rainy afternoon.","What is 17 + 25? Answer with the number only.","Repeat exactly: The quick brown fox jumps over the lazy dog.","Note: the blue key opens the shed, the red key opens the boat. Which key opens the boat?"]
out=[]
for q in Q:
    b=json.dumps({"messages":[{"role":"user","content":q}],"temperature":0,"max_tokens":300,"cache_prompt":False,"chat_template_kwargs":{"enable_thinking":False}}).encode()
    d=json.load(urllib.request.urlopen(urllib.request.Request(sys.argv[1]+"/v1/chat/completions",b,{"Content-Type":"application/json"}),timeout=300))["choices"][0]
    out.append({"q":q,"a":d["message"]["content"],"finish":d["finish_reason"]})
json.dump(out,open(sys.argv[2],"w"),indent=1,ensure_ascii=False)
PY
  [ "${4:-}" = talk ] && { log "$1 talk only"; down; return 0; }
  (cd $Q && exec $PY -s run_main.py --url $URL --arm $1 --usage --neutral-penalties --max-tokens 1024 --timeout 600 --meta "{\"model\": \"Unsloth Qwen4-35B-A3B UD-IQ4_XS\", \"build\": \"buun e851c8a1f build_sm60 + ngram-table/gentle/gentle.patch\", \"table\": \"$3\", \"placement\": \"$F\", \"clocks\": \"$CLK\", \"prereg\": \"data/receipts/ngram-table/gentle/PREREG_GENTLE.md\"}") > $D/gentle/raw/run_$1.log 2>&1 &
  local P=$! n=0
  while kill -0 $P 2>/dev/null; do sleep 4; n=$(grep -cE '"finish": ?"length"' $Q/raw/main_$1.jsonl 2>/dev/null); [ "${n:-0}" -gt 60 ] && { kill $P; log "$1 stopped by rule: $n answers cut at the limit"; break; }; done; wait $P 2>/dev/null
  log "$1 M1 done rows=$(grep -c '"id"' $Q/raw/main_$1.jsonl) prompts ${g:0:12} speed $(rx "grep -aE 'eval time' $W/srv_$1.log | tail -1" | grep -oE '[0-9.]+ tokens per second' | tail -1)"; down; }
while systemctl --user is-active -q ngram-table; do sleep 15; done; sleep 10                # the coding half of the first test ends first
[ "$(ask)" = ready ] || log "WARNING: the daily did not answer before the start"   # wakes .73
systemctl --user stop apollo-wake-proxy; rx "setsid nohup sleep 12000 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
intent start "Qwen 4 with an average or a wrong-row n-gram table, M1"; CLK=$(rx 'nvidia-smi --query-gpu=clocks.applications.gr,power.limit --format=csv,noheader' | paste -sd';')
log "start; prereg $(git -C $R log -1 --format=%h -- $D/gentle/PREREG_GENTLE.md); clocks $CLK; libllama $(rx "sha256sum $W/libllama.so.0" | cut -c1-16)"
O=$(rx "cd $W; CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal LD_LIBRARY_PATH=$W:$BB ./meanpush $M wiki.txt push.f32 12 2> meanpush.err | grep MEANPUSH"); log "$O"
G=$(echo "$O" | grep -oE 'gain [0-9.]+' | cut -d' ' -f2); [ -n "$G" ] || { log "ABORT: no average push"; exit 1; }
m1 TC "" "" talk                                                                          # unchanged engine piece: must repeat talk_T1.json
cmp -s $D/gentle/raw/talk_TC.json $D/raw/talk_T1.json && log "control: the five plain requests repeat T1 exactly" || { log "ABORT: control differs from T1"; exit 1; }
m1 TA "QWEN4_TABLE_FIXED=push.f32 QWEN4_TABLE_GAIN=1" "fixed table push, gain 1.000"
m1 TN "QWEN4_TABLE_FIXED=push.f32 QWEN4_TABLE_GAIN=$G" "fixed table push, gain"
m1 TW "QWEN4_TABLE_SHIFT=1234567" "table rows shifted by 1234567"
log ALL_DONE
