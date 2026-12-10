#!/usr/bin/env bash
# PREREG_HARNESS_BASH.md main run: rebuild the four fixtures on the run's UTC date, then all 83 items x seeds 1 2 3 x 2 arms.
set -u
A=/mnt/TG_2TB/Projects/Apollo/argus
mkdir -p "$A/runs/harness_main"
[ "$(TZ=UTC date +%F)" = 2026-12-11 ] || { echo "$(date '+%F %T') ABORT: not 2026-12-11 UTC" >> "$A/runs/harness_main/run.log"; exit 1; }
"$A/build_harness_fixtures.sh" >> "$A/runs/harness_main/fixtures.log" 2>&1 || { echo "$(date '+%F %T') ABORT: fixture build failed" >> "$A/runs/harness_main/run.log"; exit 1; }
R=/mnt/TG_2TB/Projects/Apollo; O="$A/runs/harness_main"
"$R/venv_cachyos/bin/python3" "$R/tools/observer.py" watch harness-main --unit harness-main --host 73 \
    --progress "$O/FULL_s*.jsonl" "$O/BASH_s*.jsonl" --log "$O/run.log" --stall 3600 --deadline "$(date -d '+18 hours' -Iseconds)" >> "$O/fixtures.log" 2>&1
SEEDS="1 2 3" exec "$A/run_argus_harness.sh" main
