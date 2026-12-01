#!/bin/bash
# Inkling-2-Mini on Strata 0.2.23 on the desktop RX 9070 XT (16 GB): Strata's standard-v1 benchmark (short, 4k and 16k
# prompts x 3, 512 output tokens, thinking on, as docs/BENCHMARK_PROTOCOL.md) for SQ-10 (fits on the card) and SQ-20
# (part in RAM), each with Strata's default drafting (DFlash 2 on Radeon) and with drafting off.
set -u
H=/mnt/TG_2TB/Projects/Apollo/data/receipts/inkling-desk; S=$H/raw/state.log; log() { echo "$* $(date '+%F %T')" >> $S; }
ST=$HOME/.local/bin/strata; P=$HOME/AI/strata-packs; PORT=8086
for spec in "SQ10-auto|Inkling-2-Mini-SQ-10.strata|auto" "SQ10-off|Inkling-2-Mini-SQ-10.strata|off" "SQ20-auto|Inkling-2-Mini-SQ-20.strata|auto" "SQ20-off|Inkling-2-Mini-SQ-20.strata|off"; do
  IFS='|' read -r TAG FILE DRAFT <<< "$spec"
  $ST launch --model-path $P/$FILE --custom-label $TAG --context 32k --vision off --parallel 1 --drafting $DRAFT --tune skip --access local --port $PORT --yes --no-tui > $H/raw/launch_$TAG.log 2>&1
  log "$TAG launch rc=$? $(grep -i -E 'serving|error|fail|draft' $H/raw/launch_$TAG.log | tail -3 | tr '\n' ' ')"
  ok=0; for i in $(seq 120); do curl -s -m 3 127.0.0.1:$PORT/v1/models | grep -q -i inkling && { ok=1; break; }; sleep 2; done
  if [ $ok = 1 ]; then
    log "$TAG VRAM $(cat /sys/class/drm/card*/device/mem_info_vram_used 2>/dev/null | head -1) bytes; models $(curl -s 127.0.0.1:$PORT/v1/models | head -c 200)"
    $ST bench run --url http://127.0.0.1:$PORT --out $H/raw/bench_$TAG --output json > $H/raw/bench_$TAG.json 2> $H/raw/bench_$TAG.err
    log "$TAG bench rc=$?"
  else log "$TAG did not serve"; fi
  $ST launch --stop > /dev/null 2>&1; sleep 5
done
log DESK_BENCH_DONE
