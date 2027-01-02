#!/usr/bin/env bash
# waits for the gpt-oss keys/values run, then starts the full folding run (which refuses without raw/smoke/PASSED)
while systemctl --user is-active kvswap3 fold-smoke | grep -qE '^(active|activating|deactivating)$'; do sleep 10; done; sleep 5
exec /mnt/TG_2TB/Projects/Apollo/data/receipts/fold-kv/run_fold.sh run
