#!/bin/bash
# Give .73 back after PREREG_BUUN_QWEN4.md: stop any test server, drop the busy lock, start the wake proxy, release the desktop
# benchmark lock, then prove the daily server answers (a real completion through the proxy, thinking off). Idempotent.
set -u
R=/mnt/TG_2TB/Projects/Apollo; S=$R/data/receipts/qwen4-engines/raw/state.log; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }; BUSY=/tmp/apollo-busy.qwen4eng
rx "kill \$(cat /mnt/models/q4eng/server.pid 2>/dev/null) 2>/dev/null; kill \$(cat $BUSY 2>/dev/null) 2>/dev/null; rm -f $BUSY"
systemctl --user start apollo-wake-proxy; $R/tools/benchmark_lock.sh release > /dev/null
log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), busy lock dropped, benchmark lock released"
for i in $(seq 30); do curl -s -m 3 -o /dev/null 127.0.0.1:8099/health && break; sleep 2; done
A=$(curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' \
  | $R/venv_cachyos/bin/python3 -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1)
log "restore: daily server answered: '$A'"
