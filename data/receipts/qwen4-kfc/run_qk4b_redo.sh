#!/usr/bin/env bash
# PREREG_QWEN4_KFC.md Deviation 1: the Q8_0 control again, after q4kfc ends (it powers the host off). Same flags as arm QK4B in run_kfc_q4.sh.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/qwen4-kfc; LOG=$D/state_redo.log; . $D/../loyal-6gb/loyal_lib.sh
while systemctl --user is-active -q q4kfc; do sleep 20; done; sleep 60
finish(){ stop_srv KB; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
BIN=kfc/buun/build60/bin/llama-server; [ "$(ssh $S "sha256sum $BIN | cut -c1-16")" = cbeb5062033e7c4e ] || { log "ABORT: not the patched binary"; exit 1; }
intent id=q4kfc-ctl state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=30m "note=Qwen4 Q8_0 control for buun's KFC files"
F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4"
start_srv KB $BIN 0,1,2,3 8190 AI/Models/abstend/Qwen4-35B-A3B-Q8_0.gguf $F; wait_srv KB 8190 || exit 1
ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_KB.log" || { log "ABORT: no f16 KV line"; exit 1; }
g=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); [ "$g" = "240 78ff2da9d7854757428fbc42f649fd12961928f5fbfb431353c89acf83346f50" ] || { log "ABORT: PROMPTS DIFFER ($g)"; exit 1; }
cd $Q; $PY -s run_main.py --url http://$IP:8190 --arm QK4B --usage --neutral-penalties --max-tokens 1024 --timeout 900 --meta "{\"model\": \"ggml-org Qwen4-35B-A3B-Q8_0.gguf (sha256 346e6363...)\", \"build\": \"buun-llama-cpp 130974ea0 + hcmix-pascal patch, static sm_60 gcc-13\", \"placement\": \"GPUs 0,1,2,3, $F\", \"prereg\": \"data/receipts/qwen4-kfc/PREREG_QWEN4_KFC.md, Deviation 1\"}" > $D/raw/run_QK4B.log 2>&1; log "QK4B rc=$? rows=$(rows QK4B)"
get_log KB $D/raw/server_QK4B.log; intent id=q4kfc-ctl state=done host=.194 job=abstend-m1 owner=claude "note=control finished"; log "redo DONE"
