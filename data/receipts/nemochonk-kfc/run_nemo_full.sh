#!/usr/bin/env bash
# PREREG_NEMOCHONK_KFC.md Addendum 3 on .194: the full-size MXFP4 file on buun's engine. Otherwise as run_nemo_327.sh. Two parts, made and checked on the desktop (fetch_full.sh, split_verify.py): part 1 in /dev/shm, part 2 in /tmp, both in memory. Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/nemochonk-kfc; LOG=$D/state_full.log; . $D/../loyal-6gb/loyal_lib.sh; mkdir -p $D/raw
P=$HOME/models/nemochonk; P1=NKFULL-00001-of-00002.gguf; P2=NKFULL-00002-of-00002.gguf; while systemctl --user is-active -q nemo-fetch-full; do sleep 10; done; timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
BIN=kfc/buun-nemo/build60/bin/llama-server; SPLIT=$R/engines/llama_cpp_c7a20095/build_cpu_tools/bin/llama-gguf-split; W=/dev/shm/nk; KW='{"reasoning_effort": "low"}'
REF="hf:ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF@5b23cecc099385045e5a93341377e3996b42a536:NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf"
finish(){ stop_srv NK; [ -f $D/KEEP_ON ] && { log "KEEP_ON is set; host stays on"; return; }; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT; C=$(ssh $S 'git -C ~/kfc/buun-nemo rev-parse --short=9 HEAD'); H=$(ssh $S "sha256sum $BIN | cut -c1-12"); [ -n "$H" ] || { log "ABORT: no server binary"; exit 1; }
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_NEMOCHONK_KFC.md); buun $C + hcmix-pascal patch, binary $H"
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=nemo-kfcfull state=start host=.194 job=abstend-m1 owner=claude gpus=0-3 eta=4h "note=full-size Mistral 5 Nano on buun's engine, M1"
arm(){ # arm NAME TIER REV
  local v; grep -q DOWNLOAD_OK $D/raw/fetch_full.log || { log "ABORT: the download did not finish: $(tail -1 $D/raw/fetch_full.log)"; return 1; }
  [ -s $P/$P2 ] || $SPLIT --split --split-max-size 46G $P/NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf $P/NKFULL > $D/raw/split.log 2>&1; v=$(PYTHONPATH=$R/engines/llama_cpp_c7a20095/gguf-py $PY $D/split_verify.py $P/NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf $P/$P1 $P/$P2 2>&1 | tail -1); log "split: $v"; [ "${v%% *}" = OK ] || { log "ABORT: split"; return 1; }
  ssh $S "mkdir -p $W /tmp/nk2"; scp -q $P/$P1 $S:$W/ && scp -q $P/$P2 $S:/tmp/nk2/ || { log "ABORT: copy"; return 1; }; ssh $S "ln -sf /tmp/nk2/$P2 $W/$P2"
  for v in $P1 $P2; do [ "$(sha256sum < $P/$v)" = "$(ssh $S "sha256sum < $W/$v")" ] || { log "ABORT: $v changed on the way"; return 1; }; done; log "both parts on the host, hashes equal"
  start_srv NK "env LLAMA_CACHE=/tmp/nk_stage $BIN" 0,1,2,3 8190 $W/$P1 -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4 --jinja --chat-template-file kfc/buun-nemo/models/templates/mistralai-NemoChonk.jinja; wait_srv NK 8190 || { get_log NK $D/raw/server_$1.log; return 1; }
  ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_NK.log" || { log "ABORT $1: no f16 KV line"; get_log NK $D/raw/server_$1.log; stop_srv NK; return 1; }
  local t; $PY $R/tools/template_check.py check http://$IP:8190 --ref "$REF" --json $D/raw/template_$1.json > $D/raw/template_$1.txt 2>&1; t=$(head -1 $D/raw/template_$1.txt | cut -d: -f1); log "$1 template: $t"; case "$t" in SUSPECT|"CANNOT CHECK"|"") log "ABORT $1: template gate"; stop_srv NK; return 1;; esac
  t=$($PY $D/token_gate.py http://$IP:8190 NCNG "$KW" 2>&1 | tail -1); log "$1 prompt tokens against NCNG: $t"; [ "${t%% *}" = OK ] || { log "ABORT $1: prompts are not the same"; get_log NK $D/raw/server_$1.log; stop_srv NK; return 1; }
  log "$1 ready, memory $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
  ( cd $Q && $PY run_main.py --url http://$IP:8190 --arm $1 --usage --neutral-penalties --max-tokens 8192 --timeout 1800 --thinking --no-think-check --skip-slot --template-kwargs "$KW" --meta "{\"model\": \"ggml-org NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf (sha256 52fdf74c..., rev 5b23cecc099385045e5a93341377e3996b42a536), split in two for the host, tensors verified\", \"build\": \"buun-llama-cpp $C + hcmix-pascal patch, static sm_60 gcc-13\", \"placement\": \"4x P100, -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0\", \"prereg\": \"data/receipts/nemochonk-kfc/PREREG_NEMOCHONK_KFC.md\"}" > $D/raw/run_$1.log 2>&1 ); log "$1 rc=$? rows=$(rows $1)"
  get_log NK $D/raw/server_$1.log; stop_srv NK; ssh $S "rm $W/$P1 $W/$P2 /tmp/nk2/$P2"; }
arm NKFULL
intent id=nemo-kfcfull state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "nemo kfc full DONE"
