#!/usr/bin/env bash
# PREREG_VBIOS_COMPARE.md: read-only copy of every NVIDIA GPU's option ROM through sysfs, on .194 or .73, as root:
#   sudo bash dump_vbios.sh
# Finds the cards itself (vendor 0x10de, display class 0x03xxxx). The dumps are NVIDIA firmware and may be unique to
# each board: they stay on this host and the desktop, never in a repo or a post (vbios-lab's own sharing rule).
# Only hashes, sizes and decoded fields leave.
set -uo pipefail
[ "$(id -u)" = 0 ] || { echo "run as root (sudo)"; exit 1; }
u=${SUDO_USER:?run through sudo}; out=$(getent passwd "$u" | cut -d: -f6)/vbios-dumps; mkdir -p "$out"; h=$(hostname -s)
n=0
for d in /sys/bus/pci/devices/*; do
  [ "$(cat "$d/vendor")" = 0x10de ] && case "$(cat "$d/class")" in 0x03*) ;; *) continue ;; esac || continue
  bdf=$(basename "$d"); r=$d/rom; f=$out/$h-${bdf//:/-}.rom; n=$((n+1))
  [ -e "$r" ] || { echo "$h $bdf: no rom file"; continue; }
  echo 1 > "$r"; if cat "$r" > "$f" 2>/dev/null && [ -s "$f" ]; then
    echo "$h $bdf $(cat "$d/device") $(stat -c %s "$f") bytes sha256 $(sha256sum "$f" | cut -d' ' -f1)"
  else echo "$h $bdf: read failed"; rm -f "$f"; fi
  echo 0 > "$r"
done
echo "$h: $n NVIDIA display device(s)"
nvidia-smi --query-gpu=pci.bus_id,name,vbios_version,inforom.img --format=csv,noheader 2>/dev/null
chown -R "$u:" "$out"; chmod 700 "$out"; echo "dumps in $out"
