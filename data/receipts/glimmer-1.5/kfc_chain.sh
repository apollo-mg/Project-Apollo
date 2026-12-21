#!/usr/bin/env bash
# PREREG_KFC_GLIMMER.md: three M1 effort-low arms on buun 130974ea0, .194 4x P100, one after another; .194 off at the end.
set -uo pipefail
R=/mnt/TG_2TB/Projects/Apollo; PY=$R/venv_cachyos/bin/python3; Q=$R/data/receipts/quant-abstention; D=$R/data/receipts/glimmer-1.5
LOG=$D/kfc_state.log; S=mark@10.0.0.194; H=http://10.0.0.194:8190
log(){ echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
intent(){ $PY $R/tools/intent.py post "$@" >> "$LOG" 2>&1 || log "intent post failed"; }
stop_model(){ ssh $S 'P=$(cat ~/kfc/arm_server.pid 2>/dev/null); [ -n "$P" ] && [ "$(readlink /proc/$P/exe)" = "$HOME/kfc/buun/build60/bin/llama-server" ] && kill $P && timeout 60 tail --pid=$P -f /dev/null'; }
cleanup(){ stop_model; if [ "$(ssh $S 'nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l')" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes still on .194; left on"; fi; }
trap cleanup EXIT
log "kfc chain start; prereg commit $(git -C $R log -1 --format=%h -- data/receipts/glimmer-1.5/PREREG_KFC_GLIMMER.md)"
timeout 300 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S 'git -C ~/kfc/buun rev-parse --short=9 HEAD')" = 130974ea0 ] || { log "ABORT: buun checkout is not 130974ea0"; exit 1; }
cd $Q
run_arm(){ local arm=$1 model=$2 tag=$3 meta=$4
  ssh $S "bash ~/kfc/kfc_verify.sh $tag" >> "$LOG" 2>&1 || { log "ABORT $arm: file verification failed"; return 1; }
  ssh $S "CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal nohup ~/kfc/buun/build60/bin/llama-server -m ~/AI/Models/abstend/$model -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4 --host 0.0.0.0 --port 8190 > ~/kfc/arm_$arm.log 2>&1 < /dev/null & echo \$! > ~/kfc/arm_server.pid"
  local ok=0; for i in $(seq 1 120); do sleep 5; curl -s -m 3 $H/health | grep -q '"ok"' && { ok=1; break; }; done
  [ $ok = 1 ] || { log "ABORT $arm: server did not come up"; stop_model; return 1; }
  local kv; kv=$(ssh $S "grep -c 'K (f16).*V (f16)' ~/kfc/arm_$arm.log")
  [ "${kv:-0}" -ge 2 ] || { log "ABORT $arm: KV not f16 in the server log (${kv:-0} lines)"; stop_model; return 1; }
  log "$arm server up, KV f16 lines: $kv; VRAM $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
  intent id=kfc-$arm state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=2h "note=$arm M1 effort low, buun 130974ea0"
  $PY -s run_main.py --url $H --arm $arm --usage --neutral-penalties --max-tokens 8192 --timeout 1800 --meta "$meta" --thinking --no-think-check --skip-slot --template-kwargs '{"reasoning_effort": "low", "current_date": "2026-12-19"}' >> $D/run_$arm.log 2>&1
  local rc=$?; log "$arm rc=$rc rows=$(( $(wc -l < raw/main_$arm.jsonl) - 1 ))"
  intent id=kfc-$arm state=done host=.194 job=abstend-m1 owner=claude "note=rc $rc"
  scp -q $S:kfc/arm_$arm.log $D/raw/server_$arm.log && sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/server_$arm.log
  stop_model; sleep 5
}
B='"build": "buun-llama-cpp 130974ea0 static sm_60 gcc-13", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4, disk", "prereg": "data/receipts/glimmer-1.5/PREREG_KFC_GLIMMER.md"'
run_arm MG15BG Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf meta "{\"model\": \"meta-models Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf (sha256 ded20b3b..., rev 916bf4e6)\", $B}"
run_arm MG15K3G Muse-Glimmer-1.5-30B-EXL3-KFC-3.35bpw 3.35 "{\"model\": \"spiritbuun Muse-Glimmer-1.5-30B-EXL3-KFC-3.35bpw (rev 907b9f59, text files sha256-verified)\", $B}"
run_arm MG15K4G Muse-Glimmer-1.5-30B-EXL3-KFC-4.35bpw 4.35 "{\"model\": \"spiritbuun Muse-Glimmer-1.5-30B-EXL3-KFC-4.35bpw (rev fcbed9e4, text files sha256-verified)\", $B}"
log "DONE"
