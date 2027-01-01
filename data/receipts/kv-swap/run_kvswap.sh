#!/usr/bin/env bash
# Keys or values first, at equal bytes, at growing text length. Rules: PREREG_KV_SWAP_BY_LENGTH.md
# usage: run_kvswap.sh smoke | run      (stop after the current arm: touch $D/STOP)
set -uo pipefail
R=/mnt/TG_2TB/Projects/Apollo
H=$R/data/receipts/kv-swap
D=/mnt/TG_2TB/AI/kld/kvswap
P=$R/engines/buun-llama-cpp/build_rocm/bin/llama-perplexity      # buun 38ada0e1b, as in kv-depth
W=/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw
LOCK=$R/run/benchmark.lock
TOK=294912                                                         # 9 blocks of 32768, the kv-depth text
MODE=${1:?smoke or run}
say() { echo "$(date '+%F %T') $*" | tee -a "$H/state.log"; }

model() { case $1 in
  Q9) M=/mnt/TG_2TB/AI/Models/from_downloads/Qwen_Qwen3.5-9B-Q8_0.gguf; V=248320; LENS="256 1024 8192" ;;
  L3) M=/mnt/TG_2TB/AI/Models/Llama-3.2-3B-Instruct-BF16.gguf;          V=128256; LENS="256 1024 8192 16384" ;;
  F4) M=/mnt/HDD/Models/FastContext/fastcontext-1.0-4b-rl-q8_0.gguf;    V=151936; LENS="256 1024 8192 16384" ;;
esac; }
kv() { case $1 in
  BASE|C0) KV=(-ctk f16 -ctv f16) ;;
  Q8)  KV=(-ctk q8_0 -ctv q8_0) ;;   Q4)  KV=(-ctk q4_0 -ctv q4_0) ;;
  KR)  KV=(-ctk q8_0 -ctv q4_0) ;;   VR)  KV=(-ctk q4_0 -ctv q8_0) ;;
  T84) KV=(-ctk turbo8 -ctv turbo4) ;; T48) KV=(-ctk turbo4 -ctv turbo8) ;;
esac; }

arm() { # model length arm chunks tag
  local m=$1 L=$2 A=$3 C=$4 T=$5 b=512 need av t0 rc fin
  local BASE=$D/base_$T.kld OUT=$H/raw/${T}_$A.kld.bin LOG=$D/logs/${T}_$A.log
  kv "$A"; [ "$L" -lt 512 ] && b=$L
  if [ "$A" = BASE ]; then EX=(--kl-divergence-base "$BASE"); unset TURBO_KLD_DUMP
  else [ -s "$OUT" ] && { say "$T $A skip (exists)"; return 0; }
       EX=(--kl-divergence --kl-divergence-base "$BASE"); export TURBO_KLD_DUMP=$OUT.part; fi
  need=$(( L * V * 4 / 1048576 + 2500 ))                           # MiB: worst case (base mode) plus room for the desktop
  for _ in $(seq 60); do av=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo); [ "$av" -ge "$need" ] && break; sleep 10; done
  [ "$av" -ge "$need" ] || { say "$T $A SKIPPED: $av MiB free, needs $need"; return 7; }
  t0=$(date +%s)
  HIP_VISIBLE_DEVICES=0 "$R/tools/rocm724.sh" "$P" -m "$M" -f "$W" -ngl 99 -fa on -c "$L" -b "$b" -ub "$b" --chunks "$C" -v \
    "${KV[@]}" "${EX[@]}" > "$LOG" 2>&1; rc=$?
  if [ "$A" = BASE ]; then fin=$(grep -c 'Final estimate' "$LOG"); else fin=$(grep -c 'Mean    KLD:' "$LOG"); fi
  if [ "$A" != BASE ] && [ "$fin" -ge 1 ] && [ -s "$OUT.part" ]; then mv "$OUT.part" "$OUT"; fi
  # never prints a KLD: nothing about the answer is visible before the scoring
  say "$T $A rc=$rc $(( $(date +%s) - t0 ))s final=$fin kv=$(grep -oE 'K \([a-z0-9_]+\): *[0-9.]+ MiB, V \([a-z0-9_]+\): *[0-9.]+ MiB' "$LOG" | sort -u | tr '\n' ';')"
  [ "$fin" -ge 1 ]
}
block() { # model length chunks tag arms...
  local m=$1 L=$2 C=$3 T=$4; shift 4; model "$m"
  local BASE=$D/base_$T.kld
  arm "$m" "$L" BASE "$C" "$T" || { say "$T BASE failed, block skipped"; rm -f -- "$D/base_$T.kld"; return 1; }
  for A in "$@"; do [ -e "$D/STOP" ] && break; arm "$m" "$L" "$A" "$C" "$T" || say "$T $A FAILED"; done
  rm -f -- "$D/base_$T.kld"
}
"$R/tools/benchmark_lock.sh" check >/dev/null 2>&1 && { say "benchmark lock held; refusing"; exit 4; }
"$R/tools/benchmark_lock.sh" acquire "kv-swap $MODE" $$ >/dev/null
trap '[ "$(cut -f1 "$LOCK" 2>/dev/null)" = "$$" ] && rm -f -- "$LOCK"' EXIT
ARMS="C0 Q8 Q4 KR VR T84 T48"
if [ "$MODE" = smoke ]; then
  block L3 1024 2 smokeL3 $ARMS; block Q9 1024 2 smokeQ9 $ARMS
  mkdir -p "$D/smoke"; mv "$H"/raw/smoke*.bin "$D/smoke/" 2>/dev/null
else
  for m in Q9 L3 F4; do model $m; for L in $LENS; do
    [ -e "$D/STOP" ] && { say "STOP file"; exit 0; }
    block $m $L $(( TOK / L )) "${m}_$L" $ARMS
  done; done
fi
say "ALL_DONE $MODE"
