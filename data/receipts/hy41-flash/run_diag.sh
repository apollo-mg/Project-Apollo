#!/usr/bin/env bash
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/hy41-flash; LOG=$D/state_diag.log; . $D/../loyal-6gb/loyal_lib.sh
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
intent id=hy41-diag state=start host=.194 job=hy41-paths owner=claude gpus=all eta=1h "note=Hy4.1 card against processor, unscored"
scp -q $D/fetch_hy.sh $D/diag_paths.sh $D/pairwise_kl.py $S:uncloyal/; r=$(ssh $S 'bash ~/uncloyal/fetch_hy.sh' 2>&1); log "fetch: $(echo $r)"; [ "$(echo "$r" | tail -1)" = OK ] || { log "ABORT fetch"; exit 1; }
ssh $S 'bash ~/uncloyal/diag_paths.sh' >> "$LOG" 2>&1; intent id=hy41-diag state=done host=.194 job=hy41-paths owner=claude "note=finished; host left on"; log "DIAG finished, host left on"
