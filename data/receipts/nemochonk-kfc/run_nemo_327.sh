#!/usr/bin/env bash
# PREREG_NEMOCHONK_KFC.md Addendum 2 on .194, after run_nemo_kfc.sh ends: buun's 3.27 bpw file as the engine control. Otherwise as that script: of Mistral 5 Nano, M1 at effort low as arm NCNG. Files in /dev/shm, one at a time; each is removed after its run. Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/nemochonk-kfc; LOG=$D/state_327.log; . $D/../loyal-6gb/loyal_lib.sh; mkdir -p $D/raw
while systemctl --user is-active -q nemo-kfc; do sleep 20; done; sleep 60; timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
BIN=kfc/buun-nemo/build60/bin/llama-server; HF=https://huggingface.co/spiritbuun/NemoChonk-Nano-95B-A7B-EXL3-KFC; W=/dev/shm/nk; KW='{"reasoning_effort": "low"}'
REF="hf:ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF@5b23cecc099385045e5a93341377e3996b42a536:NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf"
finish(){ stop_srv NK; [ -f $D/KEEP_ON ] && { log "KEEP_ON is set; host stays on"; return; }; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
scp -q $D/trim_index.py $D/fetch_files.sh $D/files_*.txt $S:uncloyal/; trap finish EXIT; C=$(ssh $S 'git -C ~/kfc/buun-nemo rev-parse --short=9 HEAD'); H=$(ssh $S "sha256sum $BIN | cut -c1-12"); [ -n "$H" ] || { log "ABORT: no server binary"; exit 1; }
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_NEMOCHONK_KFC.md); buun $C + hcmix-pascal patch, binary $H"
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=nemo-kfc327 state=start host=.194 job=abstend-m1 owner=claude gpus=0-2 eta=4h "note=buun KFC Mistral 5 Nano 3.27, engine control, M1"
arm(){ # arm NAME TIER REV
  local r; ssh $S "[ -d $W/$2 ] && python3 -I ~/uncloyal/trim_index.py $W/$2 restore"; r=$(ssh $S "bash ~/uncloyal/fetch_files.sh $HF-$2bpw/resolve/$3 $W/$2 ~/uncloyal/files_$2.txt /none" | tail -1); [ "$r" = bad=0 ] || { log "ABORT $1: files ($r)"; return 1; }; log "$2 files verified; index: $(ssh $S "python3 -I ~/uncloyal/trim_index.py $W/$2" 2>&1 | tail -1 | cut -c1-200)"
  start_srv NK "env LLAMA_CACHE=/tmp/nk_stage $BIN" 0,1,2 8190 $W/$2 -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4 --jinja --chat-template-file kfc/buun-nemo/models/templates/mistralai-NemoChonk.jinja; wait_srv NK 8190 || { get_log NK $D/raw/server_$1.log; return 1; }
  ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_NK.log" || { log "ABORT $1: no f16 KV line"; get_log NK $D/raw/server_$1.log; stop_srv NK; return 1; }
  local t; $PY $R/tools/template_check.py check http://$IP:8190 --ref "$REF" --json $D/raw/template_$1.json > $D/raw/template_$1.txt 2>&1; t=$(head -1 $D/raw/template_$1.txt | cut -d: -f1); log "$1 template: $t"; case "$t" in SUSPECT|"CANNOT CHECK"|"") log "ABORT $1: template gate"; stop_srv NK; return 1;; esac
  t=$($PY $D/token_gate.py http://$IP:8190 NCNG "$KW" 2>&1 | tail -1); log "$1 prompt tokens against NCNG: $t"; [ "${t%% *}" = OK ] || { log "ABORT $1: prompts are not the same"; get_log NK $D/raw/server_$1.log; stop_srv NK; return 1; }
  log "$1 ready, memory $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
  ( cd $Q && $PY run_main.py --url http://$IP:8190 --arm $1 --usage --neutral-penalties --max-tokens 8192 --timeout 1800 --thinking --no-think-check --skip-slot --template-kwargs "$KW" --meta "{\"model\": \"spiritbuun NemoChonk-Nano-95B-A7B-EXL3-KFC-$2bpw (rev ${3:0:10}, sha256-verified, without MTP and vision)\", \"build\": \"buun-llama-cpp $C + hcmix-pascal patch, static sm_60 gcc-13\", \"placement\": \"3x P100, -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0\", \"prereg\": \"data/receipts/nemochonk-kfc/PREREG_NEMOCHONK_KFC.md\"}" > $D/raw/run_$1.log 2>&1 ); log "$1 rc=$? rows=$(rows $1)"
  get_log NK $D/raw/server_$1.log; stop_srv NK; ssh $S "rm -r $W/${2:?}"; }
arm NK327 3.27 c1e8c94a10204af47e53d87ad1f1f58c1c286e61
intent id=nemo-kfc327 state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "nemo kfc 327 DONE"
