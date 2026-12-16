#!/usr/bin/env bash
# Wait (up to 3 h) for the .194 build and the hash-verified model copy, run run_rebase.sh, then power .194 off only if no
# compute process is left on its GPUs.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$(cd "$(dirname "$0")" && pwd); L=$H/raw/run.log; mkdir -p $H/raw
for i in $(seq 1 360); do
  b=$(ssh -o BatchMode=yes 10.0.0.194 'grep -c BUILD_OK ~/mmvf2/build.log' 2>/dev/null); c=$(grep -c COPY_DONE $H/copy.log 2>/dev/null)
  grep -q -E 'HASH MISMATCH|RSYNC FAIL' $H/copy.log 2>/dev/null && { echo "$(date '+%F %T') ABORT: copy failed" >> $L; exit 1; }
  [ "${b:-0}" -ge 1 ] && [ "${c:-0}" -ge 1 ] && break; sleep 30
done
"$H/run_rebase.sh"; rc=$?
apps=$(ssh -o BatchMode=yes 10.0.0.194 'nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l')
if [ "$apps" = 0 ]; then "$R/tools/s194.sh" off >> $L 2>&1; echo "$(date '+%F %T') .194 powered off (run rc=$rc)" >> $L
else echo "$(date '+%F %T') .194 LEFT ON: $apps compute processes (run rc=$rc)" >> $L; fi
