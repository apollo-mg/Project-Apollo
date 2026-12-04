#!/bin/bash
# Amendment 4: QW4VL (effort low) and QW4VX (effort xhigh) on the card's server. Waits for the looped Flash-Next chain
# (user unit looped-fn) to finish, powers .194 on, checks the file on the host, serves it with the recipe's flags, runs both.
set -u
R=/mnt/TG_2TB/Projects/Apollo; D=$R/data/receipts/abstend/qwen4-35b-a3b; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
L=$D/effort_dial.log; log() { echo "$(date '+%F %T') $*" >> $L; }
S=mark@10.0.0.194; URL=http://10.0.0.194:8190; N=Qwen4-35B-A3B-Q8_0.gguf; SHA=346e63634df663c8356105ced2f1df51d477f6327b7e5591fb293fca817d23b0
BIN='~/llama.cpp-59b71652-fp32/build_sm60/bin/llama-server'
log "waiting for looped-fn"; while systemctl --user is-active -q looped-fn; do sleep 60; done; log "looped-fn finished"
timeout 300 $R/tools/s194.sh on >> $L 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
got=$(ssh $S "sha256sum ~/AI/Models/abstend/$N" | cut -d' ' -f1); [ "$got" = $SHA ] || { log "ABORT: sha256 mismatch on the host (${got:-none})"; exit 1; }; log "file sha256 ok on the host"
ssh $S "cd ~; CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal setsid nohup $BIN -m ~/AI/Models/abstend/$N -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --host 0.0.0.0 --port 8190 > ~/qw4_effort_server.log 2>&1 < /dev/null & echo \$! > ~/qw4_effort_server.pid"
stop() { ssh $S 'P=$(cat ~/qw4_effort_server.pid 2>/dev/null); [ -n "$P" ] && [ "$(readlink /proc/$P/exe)" = "$HOME/llama.cpp-59b71652-fp32/build_sm60/bin/llama-server" ] && kill $P && timeout 60 tail --pid=$P -f /dev/null; true'; }
trap 'stop; [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] && timeout 150 $R/tools/s194.sh off >> $L 2>&1; log "EFFORT_DONE"' EXIT
ok=0; for i in $(seq 1 120); do sleep 5; curl -s -m 3 $URL/health | grep -q '"ok"' && { ok=1; break; }; done; [ $ok = 1 ] || { log "ABORT: server did not come up"; exit 1; }
log "server up"
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'
for spec in QW4VL:low QW4VX:xhigh; do A=${spec%%:*}; E=${spec#*:}
  [ -s $QA/raw/main_$A.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$A.jsonl) - 1 )) -ge 240 ] && { log "$A already complete"; continue; }
  META=$($PY -c 'import json,sys; print(json.dumps({"model": "ggml-org Qwen4-35B-A3B-Q8_0.gguf (sha256 346e6363..., rev 139730111990ae9f6dee8c4660d15a3b7a127c95)", "build": "llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off, disk", "effort": sys.argv[1], "prereg": "abstend/qwen4-35b-a3b/PREREG_qwen4-35b-a3b.md Amendment 4"}))' "$E")
  ( cd $QA && $PY run_main.py --url $URL --arm $A --usage --neutral-penalties --max-tokens 16384 --timeout 3600 --thinking --sampling "$SAMP" \
      --template-kwargs "{\"reasoning_effort\": \"$E\"}" --chat-only --skip-slot --no-think-check --meta "$META" ) > $D/run_$A.log 2>&1
  log "$A rc=$? rows=$(( $(wc -l < $QA/raw/main_$A.jsonl) - 1 ))"
done
