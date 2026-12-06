# Shared helpers for PREREG_STRATA_QWEN4_BALANCED.md on .73 (sourced). Strata serves on .73's loopback only; the desktop
# reaches it through an ssh tunnel (127.0.0.1:18085 -> .73 127.0.0.1:8085). Launch flags fixed here for every arm.
# Adapted from inkling-strata/strata73.sh: family, readiness check (/health "loaded": true, not a model-name match),
# data dir on /mnt/models, and the restore lives in restore73q4.sh (also the chain unit's ExecStopPost).
HOST=mark@10.0.0.73; ST='~/.local/bin/strata'; TPORT=18085; BUSY=/tmp/apollo-busy.strataq4
LAUNCH="--family qwen4-35b-a3b --context 32k --kv fp16 --vision off --parallel 1 --mtp off --drafting off --loop off --ple q4 --effort high --tune skip --access local --port 8085 --gpu 0,1 --deterministic --data-dir /mnt/models/strata-data --yes --no-tui"
rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }
serve() {  # serve TAG balanced|compact: launch on .73, open the tunnel, wait until the model is loaded
  rx "$ST launch --model $2 $LAUNCH > ~/strata_launch_$1.log 2>&1"; local rc=$?
  log "$1 launch --model $2 rc=$rc"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:8085 $HOST & TUN=$!
  for i in $(seq 180); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q '"loaded": true' && break; sleep 5; done
  curl -s -m 3 127.0.0.1:$TPORT/health | grep -q '"loaded": true' || { log "$1 not loaded after 15 min"; return 1; }
  E=$(rx 'ls -t ~/.local/state/strata/launch/*.engine.log | head -1')
  log "$1 up: $(rx "grep -o -E 'tier: [0-9]* of [0-9]* chunks|q4lite: loop[^ ]*|deterministic[^,]*' $E | sort -u | tr '\n' ' '")"
  log "$1 vram: $(rx "nvidia-smi --query-gpu=memory.used,clocks.sm,power.draw --format=csv,noheader | tr '\n' ' '"); ram: $(rx "free -m | awk '/Mem/{print \$3\" used, \"\$7\" avail MiB\"}'")"
}
stop() {  # stop the server and the tunnel; wait until .73's port 8085 is free
  rx "timeout 120 $ST launch --stop > /dev/null 2>&1"; kill $TUN 2>/dev/null; wait $TUN 2>/dev/null
  for i in $(seq 30); do rx 'ss -ltn | grep -q ":8085 "' || return 0; sleep 2; done; log "ABORT: .73 port 8085 still held"; exit 1
}
