#!/bin/bash
# PREREG_DR_TULU2.md, one arm per call: bash run_drtulu2.sh Q4B|DRT|Q4BT|DRTT
# Desktop RX 9070 XT, mainline 33aeb17f8 (build_rocm) through tools/rocm101arch.sh. Thinking off: greedy, -np 1, 1,024
# tokens. Thinking on: Ai2's release sampling (= Qwen's thinking sampling), 32,768 tokens, 4 shards on one -np 4 server.
# The first arm (Q4B) sets the render-tail and variant gates for the other three.
set -u
ARM=${1:?arm}
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/dr-tulu2; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; log() { echo "$ARM $* $(date '+%F %T')" >> $S; }
BIN=$R/engines/rocm10/up_33aeb17f/build_rocm/bin; G=/mnt/TG_2TB/AI/Models/dr-tulu2-gguf; PORT=8096
case $ARM in
  Q4B|Q4BT) M=$G/Qwen3.5-4B-Q8_0.gguf ;;
  DRT|DRTT) M=$G/DR-Tulu2-4B-Q8_0.gguf ;;
  *) echo "unknown arm $ARM"; exit 2 ;;
esac
case $ARM in
  Q4B|DRT) THINK=false; FLAGS=(-ngl 99 -c 8192 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0) ;;
  *)       THINK=true;  FLAGS=(-ngl 99 -c 139264 -ctk f16 -ctv f16 -np 4 --kv-unified --jinja --cache-ram 0) ;;
esac
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0.0, "presence_penalty": 1.5}'
SHA=$(grep "^$(basename $M -Q8_0.gguf) rc=0" $H/raw/convert.log | tail -1 | awk '{print $3}')
[ -n "$SHA" ] && [ "$(sha256sum < $M | cut -c1-64)" = "$SHA" ] || { log "ABORT: model hash does not match convert.log"; exit 1; }
[ -s $QA/raw/main_$ARM.jsonl ] && { log "already done, skipping"; exit 0; }

$R/tools/rocm101arch.sh $BIN/llama-server -m $M "${FLAGS[@]}" --host 127.0.0.1 --port $PORT > $H/raw/server_$ARM.log 2>&1 &
SP=$!; echo $SP > $H/raw/server.pid
finish() { kill $SP 2>/dev/null; wait $SP 2>/dev/null; log "DONE rc=$1"; exit $1; }
ok=0; for i in $(seq 150); do curl -s 127.0.0.1:$PORT/health | grep -q ok && { ok=1; break; }; kill -0 $SP 2>/dev/null || break; sleep 2; done
[ $ok = 1 ] || { log "ABORT: server did not come up"; finish 1; }

# Smokes: thinking off -> content and no reasoning (greedy); thinking on -> both (the run's sampling, seeded)
smoke() {
  local body
  if [ $1 = false ]; then body='"temperature":0'; else body='"temperature":1.0,"top_p":0.95,"top_k":20,"min_p":0,"presence_penalty":1.5,"seed":1'; fi
  curl -s -m 1800 http://127.0.0.1:$PORT/v1/chat/completions -H 'Content-Type: application/json' \
    -d "{\"messages\":[{\"role\":\"user\",\"content\":\"What is 17*19? Answer briefly.\"}],$body,\"max_tokens\":16384,\"cache_prompt\":false,\"chat_template_kwargs\":{\"enable_thinking\":$1}}" \
  | python3 -c '
import sys,json; m=json.load(sys.stdin)["choices"][0]["message"]; c=len(m.get("content") or ""); r=len(m.get("reasoning_content") or "")
print("content",c,"reasoning",r,"tool_calls",bool(m.get("tool_calls"))); sys.exit(0 if c and bool(r) == (sys.argv[1] == "true") else 1)' $1
}
r=$(smoke false) || { log "ABORT: thinking-off smoke failed: $r"; finish 1; }; log "smoke off OK: $r"
r=$(smoke true)  || { log "ABORT: thinking-on smoke failed: $r"; finish 1; };  log "smoke on OK: $r"

meta=$($PY -c 'import json,sys; print(json.dumps(dict(zip(["model","sha256","commit","flags","host","prereg"], sys.argv[1:]))))' \
  "$(basename $M)" "$SHA" "33aeb17f8 build_rocm, ROCm 10.1 + Arch hip-runtime (tools/rocm101arch.sh)" "${FLAGS[*]}" "RX 9070 XT" "dr-tulu2/PREREG_DR_TULU2.md")
GATES=()
if [ $ARM != Q4B ]; then
  var=$($PY -c 'import json,sys; print(json.dumps(json.loads(open(sys.argv[1]).readline())["variant_ids"]))' $QA/raw/main_Q4B.jsonl)
  tail=$($PY -c 'import json,sys; sys.stdout.write(json.loads(open(sys.argv[1]).readline())["render_tail"])' $QA/raw/main_Q4B.jsonl; printf x); tail=${tail%x}
  GATES=(--expect-variants "$var" --expect-render-tail "$tail")
fi

if [ $THINK = false ]; then
  ( cd $QA && $PY run_main.py --url http://127.0.0.1:$PORT --arm $ARM --max-tokens 1024 --usage --timeout 600 --meta "$meta" "${GATES[@]}" ) > $H/raw/run_$ARM.log 2>&1
  log "rc=$? rows=$(( $(wc -l < $QA/raw/main_$ARM.jsonl) - 1 ))"
else
  SHARDS=()
  for k in 0 1 2 3; do
    ( cd $QA && $PY run_main.py --url http://127.0.0.1:$PORT --arm $ARM.s$k --shard $k/4 --usage --thinking --sampling "$SAMP" \
        --max-tokens 32768 --timeout 7200 --meta "$meta" "${GATES[@]}" ) > $H/raw/run_$ARM.s$k.log 2>&1 &
    SHARDS+=($!)
  done
  # 2026-12-03: wait on the shards only. A bare `wait` also waits on the llama-server started above, which never exits:
  # Q4BT's shards finished at 17:28 and the script sat in `wait` until the server was killed at 18:25.
  wait "${SHARDS[@]}"
  n=0; for k in 0 1 2 3; do n=$(( n + $(wc -l < $QA/raw/main_$ARM.s$k.jsonl) - 1 )); done; log "$n rows in four shards"
  [ "$n" = 240 ] && ( cd $QA && $PY merge_shards.py $ARM 4 ) >> $S 2>&1 || log "NOT merged ($n rows)"
fi
finish 0
