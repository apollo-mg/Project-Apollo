#!/usr/bin/env bash
# Copy the October GSQ-RCO IQ3_XXS Flash-Next shards from the NAS back to .194 and verify them by the SHA256SUMS
# recorded when they were moved (2026-10-15). Logs to copy.log next to this script.
set -u
S=/mnt/HDD/Models/from_194_20261015; L=$(dirname "$0")/copy.log
for f in Qwen3.8-Flash-Next-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf Qwen3.8-Flash-Next-GSQ-RCO-IQ3_XXS-00002-of-00002.gguf; do
  echo "$(date '+%F %T') copy $f" >> $L
  rsync -a --partial "$S/fn_gsq_base/$f" 10.0.0.194:AI/Models/fn_gsq_base/ >> $L 2>&1 || { echo "$(date '+%F %T') RSYNC FAIL $f" >> $L; exit 1; }
  want=$(grep " fn_gsq_base/$f\$" "$S/SHA256SUMS" | cut -c1-64)
  got=$(ssh -o BatchMode=yes 10.0.0.194 "sha256sum ~/AI/Models/fn_gsq_base/$f" | cut -c1-64)
  [ "$want" = "$got" ] && echo "$(date '+%F %T') HASH OK $f $got" >> $L || { echo "$(date '+%F %T') HASH MISMATCH $f want $want got $got" >> $L; exit 1; }
done
echo "$(date '+%F %T') COPY_DONE" >> $L
