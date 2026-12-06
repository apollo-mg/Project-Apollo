#!/bin/bash
# Give .73 back (PREREG_STRATA_QWEN4_BALANCED.md): stop Strata, drop the busy lock, start the wake proxy, release the
# desktop benchmark lock, then prove the daily server answers (a real completion through the proxy, thinking off).
# Idempotent; the chain calls it at the end and its systemd unit runs it again as ExecStopPost.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/strata-qwen4; S=$H/raw/state_balanced.log
log() { echo "$(date '+%F %T') $*" >> $S; }
. $H/strata73q4.sh
rx "timeout 120 $ST launch --stop > /dev/null 2>&1; kill \$(cat $BUSY 2>/dev/null) 2>/dev/null; rm -f $BUSY"
systemctl --user start apollo-wake-proxy; $R/tools/benchmark_lock.sh release > /dev/null
log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), busy lock dropped, benchmark lock released"
for i in $(seq 30); do curl -s -m 3 -o /dev/null 127.0.0.1:8099/health && break; sleep 2; done   # 12-05: the first check ran 1 s before the proxy listened
A=$(curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' \
  -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' \
  | $R/venv_cachyos/bin/python3 -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip()[:40])' 2>&1)
log "restore: daily server answered: '$A'"
