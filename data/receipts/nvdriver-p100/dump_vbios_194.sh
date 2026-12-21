#!/usr/bin/env bash
# PREREG_VBIOS_COMPARE.md: read-only copy of each P100's option ROM through sysfs, on .194, as root:
#   sudo bash dump_vbios_194.sh
# The dumps are NVIDIA firmware and may be unique to each board: they stay on this host and the desktop, never in a
# repo or a post (vbios-lab's own sharing rule). Only hashes, sizes and decoded fields leave.
set -uo pipefail
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)"; exit 1; }
u=${SUDO_USER:?run through sudo}; out=$(getent passwd "$u" | cut -d: -f6)/vbios-dumps; mkdir -p "$out"
for bdf in 0000:02:00.0 0000:03:00.0 0000:82:00.0 0000:83:00.0; do
  r=/sys/bus/pci/devices/$bdf/rom; f=$out/${bdf//:/-}.rom
  [ -e "$r" ] || { echo "$bdf: no rom file"; continue; }
  echo 1 > "$r"; if cat "$r" > "$f" 2>/dev/null && [ -s "$f" ]; then
    echo "$bdf $(stat -c %s "$f") bytes sha256 $(sha256sum "$f" | cut -d' ' -f1)"
  else echo "$bdf: read failed"; rm -f "$f"; fi
  echo 0 > "$r"
done
nvidia-smi --query-gpu=pci.bus_id,vbios_version,inforom.img --format=csv,noheader 2>/dev/null
chown -R "$u:" "$out"; chmod 700 "$out"; echo "dumps in $out"
