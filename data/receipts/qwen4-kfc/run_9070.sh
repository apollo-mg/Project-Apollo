#!/bin/bash
# PREREG_KFC300_9070.md: waits until the desktop session is logged out, then sanity questions, 60 of the P100's items, speed, and the two exploratory runs.
# LLAMA_SERVER = patched buun build (kfc_hip_build.patch); MODEL = folder of the 3.00 file. Started as a user unit, so it survives the logout.
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/qwen4-kfc; Q=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; B=${LLAMA_SERVER:?}; M=${MODEL:?}; S=$D/state_9070.log; P=8195; U=http://127.0.0.1:$P; SRV=
log() { echo "$(date '+%F %T') $*" >> $S; }; say() { $PY "${ALOUD:-/bin/false}" say claude "$1" >/dev/null 2>&1; }
desk() { for s in $(loginctl list-sessions --no-legend | awk '{print $1}'); do [ "$(loginctl show-session $s -p Type -p Class --value | paste -sd' ')" = "wayland user" ] && return 0; [ "$(loginctl show-session $s -p Type -p Class --value | paste -sd' ')" = "x11 user" ] && return 0; done; return 1; }
mib() { cat /sys/class/drm/card*/device/mem_info_$1_used | sort -n | tail -1 | awk '{printf "%d",$1/1048576}'; }; ram() { awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo; }
down() { [ -n "$SRV" ] && { kill $SRV 2>/dev/null; wait $SRV 2>/dev/null; }; SRV=; }; trap down EXIT
up() { # log name, context, flags...
  local l=$1 c=$2; shift 2; "$B" -m "$M" -ngl 99 -c $c -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja "$@" --host 127.0.0.1 --port $P > $D/raw/server_9070_$l.log 2>&1 & SRV=$!
  for i in $(seq 300); do curl -s -m 2 $U/health 2>/dev/null | grep -q '"ok"' && return 0; kill -0 $SRV 2>/dev/null || break; [ "$(ram)" -lt 2500 ] && { log "$l: RAM guard"; break; }; sleep 1; done
  log "$l at $c did not start: $(grep -aiE 'error|failed|abort' $D/raw/server_9070_$l.log | tail -2 | tr '\n' ' ' | cut -c1-260)"; down; return 1; }
log "ready; waiting for the logout (engine $($B --version 2>&1 | grep -m1 version), patch $(sha256sum $D/kfc_hip_build.patch | cut -c1-12))"
for i in $(seq 2880); do desk || break; sleep 10; done; desk && { log "nobody logged out within 8 hours; stopped"; exit 1; }
sleep 25; V0=$(mib vram); G0=$(mib gtt); systemctl --user is-active -q after-run-moves && log "NOTE: the drive clean-up is still moving files"; log "logged out; card $V0 MiB, spill area $G0 MiB, RAM free $(ram) MiB"
CTX=; for c in 24576 16384 8192 4096; do up sanity_c$c $c --spec-type none || continue; g=$(( $(mib gtt) - G0 )); log "up at $c: card $(mib vram) MiB, spill area +$g MiB, RAM free $(ram) MiB"; [ $g -lt 600 ] && { CTX=$c; break; }; log "$c spills, next smaller"; down; done
[ -n "$CTX" ] || { log "ABORT: fits at no context without spilling"; say "The K F C test stopped, it does not fit on the card. You can log back in."; exit 1; }
$PY - $U > $D/raw/sanity_9070.txt 2>&1 <<'P'
import json,sys,urllib.request
for q in ("What is the capital of Australia? One word.","What is 17 times 23? Only the number.","Write the first eight prime numbers, comma separated.","Explain in two sentences why the sky is blue.","Write a Python function that reverses a string, nothing else."):
    b={"messages":[{"role":"user","content":q}],"max_tokens":200,"temperature":0,"cache_prompt":False,"chat_template_kwargs":{"enable_thinking":False}}
    r=json.load(urllib.request.urlopen(urllib.request.Request(sys.argv[1]+"/v1/chat/completions",json.dumps(b).encode(),{"Content-Type":"application/json"}),timeout=300)); print("Q:",q,"\nA:",r["choices"][0]["message"]["content"],"\n",round(r["timings"]["predicted_per_second"],1),"tok/s\n",flush=True)
P
log "sanity rc=$?"; (cd $Q && timeout 1500 $PY -s run_main.py --url $U --arm QK300_9070.s0 --shard 0/4 --usage --neutral-penalties --max-tokens 1024 --timeout 900 --meta "{\"model\": \"spiritbuun Qwen4-35B-A3B-EXL3-KFC-3.00bpw rev 76f252f4\", \"build\": \"buun e851c8a1f ROCm gfx1201 + kfc_hip_build.patch\", \"placement\": \"RX 9070 XT, -c $CTX, f16 KV, no drafter\", \"prereg\": \"data/receipts/qwen4-kfc/PREREG_KFC300_9070.md\"}") > $D/raw/run_QK300_9070.log 2>&1
log "60 items rc=$? rows=$(grep -c '"id"' $Q/raw/main_QK300_9070.s0.jsonl)"; down; sleep 5
speed() { local l=$1; shift; LLAMA_SERVER=$B $R/data/receipts/ud35/speed_9070.sh "$M" $l -c $CTX "$@" >> $S 2>&1; }
speed KFC300_9070 --spec-type none; desk && log "NOTE: somebody logged in during the run"
log "exploratory: drafter"; speed KFC300_9070_mtp --spec-type draft-mtp
# this build already reads tables over 4 GiB from disk on demand (--lazy-mode auto), so the comparison is the other way round
log "exploratory: table held in RAM"; speed KFC300_9070_ram --spec-type none --lazy-mode off
log ALL_DONE; say "The K F C speed test is finished. You can log back in."
