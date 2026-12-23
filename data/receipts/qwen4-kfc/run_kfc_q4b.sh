#!/usr/bin/env bash
# PREREG_QWEN4_KFC.md, Deviations 1 and 2: run_kfc_q4.sh again with the patched binary and the loader's 19.4 GiB staging copy in /tmp. One server at a time. The KFC files live in /dev/shm (the
# disk is short); each tier's own copy is removed after its run, the shared n-gram table stays until the end. Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/qwen4-kfc; LOG=$D/state_b.log; . $D/../loyal-6gb/loyal_lib.sh
finish(){ stop_srv KB K300 K325 K350; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
log "qwen4 kfc start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_QWEN4_KFC.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
[ "$(ssh $S 'git -C ~/kfc/buun rev-parse --short=9 HEAD')" = 130974ea0 ] || { log "ABORT: buun checkout is not 130974ea0"; exit 1; }
intent id=q4kfc-m1 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=2h "note=buun KFC Qwen4 3.00/3.25/3.50 and the Q8_0 control, M1"
W=/dev/shm/q4kfc; HF=https://huggingface.co/spiritbuun/Qwen4-35B-A3B-EXL3-KFC; NG=e7644864349995dad5471ac86217c7d0cdba40a3c569f8b541a77c05b13975bc; RB=kfc/buun/build60/bin/llama-server; BIN="env LLAMA_CACHE=/tmp/q4kfc_stage $RB"
[ "$(ssh $S "sha256sum $RB | cut -c1-16")" = cbeb5062033e7c4e ] || { log "ABORT: not the patched binary"; exit 1; }
ssh $S "mkdir -p $W /tmp/q4kfc_stage"; scp -q $D/files_*.txt $S:uncloyal/
( [ "$(ssh $S "cat $W/ngram_embedding.safetensors.ok 2>/dev/null")" = $NG ] || ssh $S "~/uncloyal/fetch.sh $HF-3.00bpw/resolve/6bb0e93d/ngram_embedding.safetensors $W/ngram_embedding.safetensors $NG" ) & TNG=$!
fetch_tier(){ ssh $S "mkdir -p $W/$1 && cd $W/$1 && bad=0; while read -r f size sha; do if [ \"\$sha\" = - ]; then curl -fsSL --retry 5 -o \"\$f\" $HF-$1bpw/resolve/$2/\$f || bad=1; [ \"\$(stat -c %s \"\$f\")\" = \"\$size\" ] || bad=1; else ~/uncloyal/fetch.sh $HF-$1bpw/resolve/$2/\$f \"\$f\" \$sha; [ -f \"\$f.ok\" ] || bad=1; rm -f \"\$f.ok\"; fi; done < ~/uncloyal/files_$1.txt; ln -sf $W/ngram_embedding.safetensors ngram_embedding.safetensors; echo bad=\$bad"; }
cd $Q; G=78ff2da9d7854757428fbc42f649fd12961928f5fbfb431353c89acf83346f50
arm(){ # arm NAME SRV GPUS MODEL CTX DESC
  start_srv $2 "$BIN" $3 8190 $4 -ngl 99 -sm layer -c $5 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4; wait_srv $2 8190 || return 1
  ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_$2.log" || { log "$1: no f16 KV line, not scored"; stop_srv $2; return 1; }
  local g; g=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); [ "$g" = "240 $G" ] || { log "$1: PROMPTS DIFFER ($g), not scored"; stop_srv $2; return 1; }
  log "$1 up on GPUs $3, prompts ok, memory $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
  $PY -s run_main.py --url http://$IP:8190 --arm $1 --usage --neutral-penalties --max-tokens 1024 --timeout 900 --meta "{\"model\": \"$6\", \"build\": \"buun-llama-cpp 130974ea0 + hcmix-pascal patch, static sm_60 gcc-13\", \"placement\": \"GPUs $3, -ngl 99 -sm layer -c $5 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4\", \"prereg\": \"data/receipts/qwen4-kfc/PREREG_QWEN4_KFC.md\"}" > $D/raw/run_$1.log 2>&1; log "$1 rc=$? rows=$(rows $1)"
  get_log $2 $D/raw/server_$1.log; stop_srv $2; }
arm QK4B KB 0,1,2,3 AI/Models/abstend/Qwen4-35B-A3B-Q8_0.gguf 20480 "ggml-org Qwen4-35B-A3B-Q8_0.gguf (sha256 346e6363...)"
wait $TNG; [ "$(ssh $S "cat $W/ngram_embedding.safetensors.ok")" = $NG ] || { log "ABORT: n-gram table hash"; exit 1; }; log "n-gram table verified"
for t in "3.00 6bb0e93d QK300 K300" "3.25 3d077c79 QK325 K325" "3.50 7dc8fb47 QK350 K350"; do set -- $t
  r=$(fetch_tier $1 $2 | tail -1); [ "$r" = bad=0 ] || { log "$3: files failed ($r), skipped"; continue; }; log "KFC $1 files verified"
  arm $3 $4 0 $W/$1 4096 "spiritbuun Qwen4-35B-A3B-EXL3-KFC-$1bpw (rev $2, sha256-verified)" || { log "$3 failed on one card: $(ssh $S "tail -3 ~/uncloyal/srv_$4.log" | tr '\n' ' ' | cut -c1-300)"; stop_srv $4; [ -f raw/main_$3.jsonl ] || arm $3 $4 0,1 $W/$1 4096 "spiritbuun Qwen4-35B-A3B-EXL3-KFC-$1bpw (rev $2, sha256-verified)" || log "$3 failed on two cards too"; }
  ssh $S "rm -r $W/${1:?}"
done
intent id=q4kfc-m1 state=done host=.194 job=abstend-m1 owner=claude "note=Qwen4 KFC arms finished"
log "qwen4 kfc b DONE"
