#!/bin/bash
# PREREG_INKLING_STRATA Amendment 1: INKS15 (SQ-15 pack) on .73, exactly as run_strata_ink.sh's arms.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/inkling-strata; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; log() { echo "$* $(date '+%F %T')" >> $S; }
. $H/strata73.sh
take_73
ARM=INKS15; PACK="~/inkling-packs/Inkling-2-Mini-SQ-15.strata"
if serve_pack $ARM "$PACK"; then
  log "$ARM served: $(curl -s 127.0.0.1:$TPORT/v1/models | head -c 200)"
  ( cd $QA && $PY run_main.py --url http://127.0.0.1:$TPORT --arm $ARM --max-tokens 4096 --timeout 900 --usage --skip-slot --no-think-check --chat-only \
      --neutral-penalties --template-kwargs '{"reasoning_effort": "none"}' \
      --meta "{\"model\": \"Inkling-2-Mini SQ-15 (Strata pack)\", \"engine\": \"Strata 0.2.23, inkling engine 0.1.70 cuda12\", \"flags\": \"$LAUNCH\", \"host\": \".73 2x P100\", \"prereg\": \"PREREG_INKLING_STRATA.md Amendment 1\"}" > $H/raw/run_$ARM.log 2>&1 )
  log "$ARM rc=$? rows=$(( $(wc -l < $QA/raw/main_$ARM.jsonl) - 1 ))"
else log "$ARM did not serve"; fi
stop_pack; rx "cat ~/strata_launch_$ARM.log" > $H/raw/strata_launch_$ARM.log 2>&1; sed -i 's#/home/[^/]*/#~/#g' $H/raw/strata_launch_$ARM.log
give_73; log STRATA_SQ15_DONE
