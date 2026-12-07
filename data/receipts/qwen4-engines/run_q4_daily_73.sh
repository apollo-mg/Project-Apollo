#!/bin/bash
# PREREG_Q4_DAILY_73.md: Part 1 split/MTP legs (DTS, DLM, DTM), Part 2 the n-gram table on the Optane vs the QLC drive with a cold
# page cache (QLC1, OPT1, QLC2, OPT2). Expects .73 taken; leaves it taken (the daily swap follows). ExecStopPost stops a test server.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; PY=$R/venv_cachyos/bin/python3; SP=$R/data/receipts/strata-qwen4/speed_mtp_desktop.py
S=$H/raw/state_daily.log; log() { echo "$(date '+%F %T') $*" >> $S; }; OUT=$H/raw/q4_daily_speed.jsonl
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }
BUSY=/tmp/apollo-busy.qwen4eng; D=/mnt/models/q4eng; PORT=8190; TPORT=18190
SRC=/mnt/models/qwen4-35b-a3b-ud-iq4xs/UD-IQ4_XS; OPTD=/mnt/models/q4optane/UD-IQ4_XS; OPTF=/mnt/optane/models
S1=Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf; S2=Qwen4-35B-A3B-UD-IQ4_XS-00002-of-00002.gguf; S2SHA=419b93856e79a6f2338160d98d3b6b75042c57786af92c3010405b7b808dc4b4
BB='~/q4eng/buun-1c48293/build_sm60/bin'; ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"
COMMON="-ngl 99 -fit off -c 32768 -ctk f16 -ctv f16 -np 1 --cache-ram 0 --jinja"
systemctl --user is-active -q apollo-wake-proxy && { log "ABORT: wake proxy is running"; exit 1; }
rx "test -s $BUSY && kill -0 \$(cat $BUSY)" || { log "ABORT: no busy lock on .73"; exit 1; }
rx 'pgrep -x llama-server > /dev/null' && { log "ABORT: a llama-server runs on .73"; exit 1; }
evict() { rx "python3 -c 'import os,sys
for p in sys.argv[1:]:
    fd=os.open(p,os.O_RDONLY); os.posix_fadvise(fd,0,0,os.POSIX_FADV_DONTNEED); os.close(fd)' $SRC/$S1 $SRC/$S2 $OPTF/$S2 2>/dev/null"; }
cached() { rx "fincore -b -n $SRC/$S2 $OPTF/$S2 2>/dev/null | awk '{print \$1}' | tr '\n' '/'"; }
leg() {  # leg NAME MODEL_DIR FLAGS COLD(0|1)
  local L=$1 MD=$2 F="$3" COLD=$4
  grep -q "\"label\": \"$L\", \"case\": \"prefill-16k\"" $OUT 2>/dev/null && { log "$L already done"; return 0; }
  [ $COLD = 1 ] && { evict; log "$L evicted; shard2 cached bytes (QLC/OPT) before start: $(cached)"; }
  rx "$ENV setsid nohup $BB/llama-server -m $MD/$S1 $COMMON $F --host 127.0.0.1 --port $PORT > $D/server_$L.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & local TUN=$!
  local ok=0 t0=$(date +%s); for i in $(seq 180); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q ok && { ok=1; break; }; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 2; done
  log "$L healthy=$ok after $(( $(date +%s) - t0 )) s; flags: $F; $(rx "grep -o -E 'draft-mtp[^,]{0,60}|MTP[^,]{0,60}|not supported[^,]{0,80}|spec[^ ]* disabled[^,]{0,60}' $D/server_$L.log | sort -u | head -3 | tr '\n' ' '")"
  [ $ok = 1 ] && { timeout 2400 $PY $SP http://127.0.0.1:$TPORT $L $OUT 16384 decode-first > $H/raw/daily_run_$L.log 2>&1; log "$L client rc=$?; shard2 cached after (QLC/OPT): $(cached)"; }
  rx "kill \$(cat $D/server.pid) 2>/dev/null"; kill $TUN 2>/dev/null; wait $TUN 2>/dev/null
  for i in $(seq 60); do rx 'pgrep -x llama-server > /dev/null' || break; sleep 2; done
  scp -q $HOST:$D/server_$L.log $H/raw/ 2>/dev/null; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/server_$L.log
}
log "chain start; clocks $(rx "nvidia-smi --query-gpu=clocks.sm,power.limit --format=csv,noheader | tr '\n' ' '")"
leg DTS $SRC "-sm tensor" 0
leg DLM $SRC "-sm layer --spec-type draft-mtp --draft-max 3" 0
leg DTM $SRC "-sm tensor --spec-type draft-mtp --draft-max 3" 0
# Part 2: the table on the Optane
if ! rx "test -s $OPTF/$S2 && [ \"\$(sha256sum $OPTF/$S2 | cut -c1-64)\" = $S2SHA ]"; then
  rx "cp $SRC/$S2 $OPTF/$S2.part && mv $OPTF/$S2.part $OPTF/$S2"; log "copied shard 2 to the Optane: sha $(rx "sha256sum $OPTF/$S2 | cut -c1-12")"
fi
rx "[ \"\$(sha256sum $OPTF/$S2 | cut -c1-64)\" = $S2SHA ]" || { log "ABORT: Optane copy sha mismatch"; exit 1; }
rx "mkdir -p $OPTD && ln -sfn $SRC/$S1 $OPTD/$S1 && ln -sfn $OPTF/$S2 $OPTD/$S2 && ls -l $OPTD | tail -2"; log "Optane folder: $(rx "readlink $OPTD/$S2")"
leg QLC1 $SRC "-sm tensor" 1
leg OPT1 $OPTD "-sm tensor" 1
leg QLC2 $SRC "-sm tensor" 1
leg OPT2 $OPTD "-sm tensor" 1
log DAILY_TESTS_DONE
