#!/usr/bin/env bash
# 2026-12-21 night chain on .194: Loyal arms, then Qwen4-Uncensored arms, then the Loyal control; host off at the end if no GPU
# process is left. Each step logs to its own state.log; a failed step does not stop the next one.
set -uo pipefail
A=/mnt/TG_2TB/Projects/Apollo/data/receipts; LOG=$A/loyal-6gb/chain.log; . $A/loyal-6gb/loyal_lib.sh
trap 'if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi' EXIT
for i in $(seq 1 180); do ssh $S 'grep -q BUILD_OK ~/uncloyal/build.log' && break; ssh $S 'kill -0 $(cat ~/uncloyal/build.pid)' 2>/dev/null || { sleep 3; ssh $S 'grep -q BUILD_OK ~/uncloyal/build.log' && break; log "build failed"; break; }; sleep 10; done
log "build: $(ssh $S 'tail -1 ~/uncloyal/build.log')"
bash $A/loyal-6gb/run_loyal.sh; log "run_loyal rc=$?"
for i in $(seq 1 360); do [ "$(ssh $S 'ls /dev/shm/uncloyal/*.gguf.* ~/AI/Models/abstend/qwen4-uncensored-v6/*.gguf.* 2>/dev/null | wc -l')" -ge 2 ] && break; sleep 10; done
bash $A/qwen4-uncensored/run_q4u.sh; log "run_q4u rc=$?"
bash $A/loyal-6gb/run_loyb.sh; log "run_loyb rc=$?"
log "chain DONE"
