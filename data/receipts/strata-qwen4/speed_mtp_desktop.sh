#!/bin/bash
# Exploratory: Strata Qwen4-35B-A3B Compact on the desktop 9070, normal (not deterministic) mode, MTP off then on; speed_mtp_desktop.py.
cd "$(dirname "$0")"; OUT=raw/speed_mtp_desktop.jsonl; L=raw/speed_mtp_desktop.log; : > $OUT; : > $L
F="--family qwen4-35b-a3b --model compact --context 128k --kv fp16 --vision off --parallel 1 --drafting off --loop off --ple q4 --effort high --tune skip --access local --port 8085 --yes --no-tui"
for m in off on; do
  timeout 600 strata launch $F --mtp $m > raw/speed_launch_mtp$m.log 2>&1; rc=$?; echo "launch mtp $m rc=$rc" | tee -a $L
  [ $rc = 0 ] || { tail -3 raw/speed_launch_mtp$m.log | tee -a $L; continue; }
  for i in $(seq 120); do curl -s -m 3 127.0.0.1:8085/health | grep -q '"loaded": true' && break; sleep 5; done
  E=$(ls -t ~/.local/state/strata/launch/*.engine.log | head -1)
  echo "mtp $m: $(grep -h -o -E 'q4lite tier: [0-9]+ of [0-9]+ MiB of experts on the card \([0-9.]+ %|[Mm][Tt][Pp][^,]{0,80}' $E | sort -u | head -5 | tr '\n' ' ')" | tee -a $L
  timeout 900 /mnt/TG_2TB/Projects/Apollo/venv_cachyos/bin/python3 speed_mtp_desktop.py http://127.0.0.1:8085 "mtp_$m" $OUT 2>&1 | cut -c1-260 | tee -a $L
  timeout 120 strata launch --stop > /dev/null 2>&1; for i in $(seq 30); do ss -ltn | grep -q ':8085 ' || break; sleep 2; done
done
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' raw/speed_launch_mtp*.log $L
