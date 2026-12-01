#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/upgrade_194_to_580.178.04.sh
# Upgrades .194's NVIDIA server-branch driver packages 580.173.02 -> 580.178.04 (the version .73 runs and nvdriver was
# validated against), keeps everything else (CUDA 12.4 toolkit) as it is, re-holds the packages, checks the DKMS build.
# Does NOT reboot. Dry run on 2026-12-01 (apt-get -s): 11 upgraded, 1 newly installed (firmware 580.178.04), 0 removed.
set -euo pipefail
V=580.178.04-0ubuntu0.26.04.1
P="nvidia-headless-580-server nvidia-headless-no-dkms-580-server nvidia-dkms-580-server nvidia-kernel-common-580-server nvidia-kernel-source-580-server libnvidia-compute-580-server libnvidia-cfg1-580-server nvidia-compute-utils-580-server nvidia-utils-580-server nvidia-headless-535-server nvidia-utils-535-server"
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
if nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -q .; then echo "ABORT: GPU processes running"; nvidia-smi; exit 1; fi
echo "== before: $(head -1 /proc/driver/nvidia/version)"
apt-get update -qq
apt-get install -y --allow-change-held-packages $(for p in $P; do echo "$p=$V"; done)
apt-mark hold $P nvidia-firmware-580-server-580.178.04 > /dev/null
echo "== dkms:"; dkms status | grep -i nvidia
dkms status | grep -q "nvidia-srv/580.178.04, $(uname -r), x86_64: installed" || { echo "ABORT: no 580.178.04 module for the running kernel $(uname -r)"; exit 1; }
echo "== held: $(apt-mark showhold | grep -c 580-server) server-branch packages held"
echo "UPGRADE_OK: reboot to load 580.178.04 (Claude can power-cycle .194 through the BMC)"
