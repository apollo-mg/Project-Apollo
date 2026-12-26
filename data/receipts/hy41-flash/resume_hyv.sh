#!/usr/bin/env bash
# The desktop crashed at 17:07 on 12-26 with 11 of 240 HYV rows written; the server on .194 kept running. Same server process, same settings, copied from run_hy2.sh; run_main.py skips the ids already written and the question in flight starts again. Host stays on (KEEP_ON).
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/hy41-flash; LOG=$D/state3.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190
curl -s -m 5 $U/props | grep -q 'Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001' || { log "ABORT resume: the server is not up with Hy4.1"; exit 1; }
[ "$(ssh $S 'readlink /proc/$(cat ~/uncloyal/srv_HY.pid)/exe | grep -c "nemochonk/src/build/bin/llama-server"')" = 1 ] || { log "ABORT resume: not the normal build"; exit 1; }
META=$($PY -c 'import json;print(json.dumps(json.loads(open("'$Q'/raw/main_HYV.jsonl").readline())["meta"]))')
log "resume HYV after the desktop crash; $(rows HYV) rows kept; same server, up since $(ssh $S 'ps -o lstart= -p $(cat ~/uncloyal/srv_HY.pid)')"
intent id=hy41b state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=3h "note=Hy4.1-flash thinking arm, resumed after a desktop crash"
( cd $Q && $PY run_main.py --url $U --arm HYV --usage --neutral-penalties --no-think-check --max-tokens 16384 --timeout 3600 --thinking --skip-slot --template-kwargs '{"reasoning_effort": "high"}' --sampling '{"temperature": 0.9, "top_p": 1.0, "top_k": 0, "min_p": 0.0}' --meta "$META" >> $D/raw/run_HYV.log 2>&1 ); log "HYV rc=$? rows=$(rows HYV)"
get_log HY $D/raw/server_HYV.log; stop_srv HY; intent id=hy41b state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "hy41 DONE"
