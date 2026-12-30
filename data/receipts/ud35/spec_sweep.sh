#!/bin/bash
# Exploratory: no drafting, the built-in MTP head, and the dflash drafter on the RX 9070 XT. Usage: LLAMA_SERVER=... spec_sweep.sh PART1.gguf DFLASH.gguf
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/ud35; PY=$R/venv_cachyos/bin/python3; M=$1; DF=$2; P=8195; U=http://127.0.0.1:$P
vram() { cat /sys/class/drm/card*/device/mem_info_vram_used | sort -n | tail -1 | awk '{printf "%.2f",$1/1e9}'; }; gtt() { cat /sys/class/drm/card*/device/mem_info_gtt_used | sort -n | tail -1 | awk '{printf "%.2f",$1/1e9}'; }
run() { local L=$1 S=$2; shift 2; "$LLAMA_SERVER" -m "$M" -ngl 99 -c 8192 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja "$@" --host 127.0.0.1 --port $P > "$D/raw/server_$L.log" 2>&1 & local s=$!
  for i in $(seq 90); do curl -s -m 2 $U/health 2>/dev/null | grep -q '"ok"' && break; kill -0 $s 2>/dev/null || { echo "$L did not start: $(grep -aiE ' E ' "$D/raw/server_$L.log" | head -2 | cut -c1-200)"; return; }; sleep 1; done
  timeout 400 $PY $D/spec_sweep.py $U $L $D/raw/spec_sweep.jsonl $S; echo "$L: card $(vram) GB, spill area $(gtt) GB"; kill $s; wait $s 2>/dev/null; }
# One server per depth: this llama.cpp ignores a depth sent with the request (server-schema.cpp, "#if 0"). Forwards, then backwards.
go() { case $1 in 0) run none-$2 0;; m*) run mtp${1#m}-$2 ${1#m} --spec-type draft-mtp --spec-draft-n-max ${1#m};; d*) run dflash${1#d}-$2 ${1#d} --spec-type draft-dflash --spec-draft-n-max ${1#d} -md "$DF" -ngld 99;; esac; }
for x in 0 m1 m2 m3 m4 m6 d2 d3 d5 d7; do go $x a; done
for x in d7 d5 d3 d2 m6 m4 m3 m2 m1 0; do go $x b; done
echo SWEEP_DONE
