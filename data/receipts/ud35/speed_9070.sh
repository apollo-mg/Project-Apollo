#!/bin/bash
# Exploratory speed run of UD-IQ2_XS on the desktop RX 9070 XT (PREREG_UD35.md, "Speed"): same prompts and script as strata-qwen4/speed_mtp_desktop.py.
# Usage: speed_9070.sh PART1.gguf LABEL [extra llama-server flags]. Part 2 (the lookup table) must sit or be linked next to part 1.
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/ud35; PY=$R/venv_cachyos/bin/python3; B=${LLAMA_SERVER:?path of a llama-server that knows the qwen4 tokenizer (ours: ggml-org 59b71652, ROCm, gfx1201)}
M=${1:?part 1}; L=${2:?label}; shift 2; P=8195; U=http://127.0.0.1:$P; LOG=$D/raw/server_$L.log; O=$D/raw/speed_9070.jsonl
F="-ngl 99 -c 24576 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja"
avail() { awk '/MemAvailable/{printf "%.1f",$2/1e6}' /proc/meminfo; }; vram() { cat /sys/class/drm/card*/device/mem_info_vram_used | sort -n | tail -1 | awk '{printf "%.2f",$1/1e9}'; }
gtt() { cat /sys/class/drm/card*/device/mem_info_gtt_used | sort -n | tail -1 | awk '{printf "%.2f",$1/1e9}'; }
V0=$(vram); G0=$(gtt); echo "$(date '+%F %T') $L before: card $V0 GB, spill area $G0 GB, RAM free $(avail) GB"
"$B" -m "$M" $F "$@" --host 127.0.0.1 --port $P > "$LOG" 2>&1 & S=$!; trap 'kill $S 2>/dev/null; wait $S 2>/dev/null' EXIT
for i in $(seq 150); do curl -s -m 2 $U/health 2>/dev/null | grep -q '"ok"' && break; kill -0 $S 2>/dev/null || { echo "did not start:"; grep -aiE "error|failed|unable" "$LOG" | tail -4; exit 1; }; sleep 1; done
echo "$(date '+%F %T') $L up: card $(vram) GB, spill area $(gtt) GB, RAM free $(avail) GB"
( while kill -0 $S 2>/dev/null; do [ "$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo)" -lt 2500 ] && { echo "memory guard: stopping"; kill $S; }; sleep 1; done ) & W=$!
timeout 540 $PY "$D/../strata-qwen4/speed_mtp_desktop.py" $U "$L" "$O" 16384 decode-first | $PY -c '
import json,sys
for l in sys.stdin:
    r=json.loads(l); print("%-13s read %7.0f tok/s (%5d)  write %6.1f tok/s (%4d) %s"%(r["case"],r["prompt_tps"] or 0,r["prompt_tokens"],r["decode_tps"] or 0,r["completion_tokens"],r["finish"]),flush=True)'
echo "$(date '+%F %T') $L after: card $(vram) GB, spill area $(gtt) GB, RAM free $(avail) GB"; kill $W 2>/dev/null
