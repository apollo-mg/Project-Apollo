#!/bin/bash
# Exploratory (12-06): Strata Qwen4-35B-A3B Balanced on the desktop 9070 after Mark closed the large apps. 32K context, MTP off
# then on, decode tests first, one ~16K prompt last; a memory guard stops the server if MemAvailable < 2 GiB.
cd "$(dirname "$0")"; M=balanced; OUT=raw/speed_desktop_balanced_retry.jsonl; L=raw/speed_desktop_balanced_retry.log; : > $OUT; : > $L
F="--family qwen4-35b-a3b --model $M --context 32k --kv fp16 --vision off --parallel 1 --drafting off --loop off --ple q4 --effort high --tune skip --access local --port 8085 --data-dir $HOME/AI/strata-data --yes --no-tui"
guard() { while ss -ltn | grep -q ':8085 '; do a=$(awk '/MemAvailable/{print int($2/1024)}' /proc/meminfo); s=$(awk '/SwapTotal/{t=$2} /SwapFree/{f=$2} END{print int((t-f)/1024)}' /proc/meminfo)
  echo "$(date +%T) avail ${a} MiB swap_used ${s} MiB" >> raw/speed_balanced_retry_mem.log
  [ "$a" -lt 2048 ] && { echo "GUARD: MemAvailable ${a} MiB < 2048, stopping" | tee -a $L; timeout 120 strata launch --stop > /dev/null 2>&1; return; }; sleep 5; done; }
for m in off on; do
  for i in $(seq 30); do ss -ltn | grep -q ':8085 ' || break; sleep 2; done
  timeout 600 strata launch $F --mtp $m > raw/speed_launch_balanced_retry_mtp$m.log 2>&1; rc=$?; echo "launch mtp $m rc=$rc" | tee -a $L
  [ $rc = 0 ] || { tail -3 raw/speed_launch_balanced_retry_mtp$m.log | tee -a $L; continue; }
  for i in $(seq 120); do curl -s -m 3 127.0.0.1:8085/health | grep -q '"loaded": true' && break; sleep 5; done
  guard & G=$!
  E=$(ls -t ~/.local/state/strata/launch/*.engine.log | head -1)
  echo "mtp $m: $(grep -h -o -E 'q4lite tier: [0-9]+ of [0-9]+ MiB of experts on the card \([0-9.]+ %' $E | tail -1); $(grep -c 'engine started' $E) starts" | tee -a $L
  timeout 1800 /mnt/TG_2TB/Projects/Apollo/venv_cachyos/bin/python3 speed_mtp_desktop.py http://127.0.0.1:8085 "${M}_retry_mtp_$m" $OUT 16384 decode-first 2>&1 | grep -v RuntimeWarning | cut -c1-260 | tee -a $L
  timeout 120 strata launch --stop > /dev/null 2>&1; kill $G 2>/dev/null; wait $G 2>/dev/null
  for i in $(seq 60); do rocm-smi --showpids 2>/dev/null | grep -q 'No KFD PIDs' && break; sleep 2; done   # the card is free before the next start
done
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' raw/speed_launch_balanced_retry_*.log $L
