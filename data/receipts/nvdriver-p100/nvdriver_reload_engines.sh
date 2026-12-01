#!/bin/bash
# Run ON .194 as root (Mark), only while nvidia_rs is loaded WITHOUT runtime_engines (12-01 14:51 state):
#   sudo bash ~/nvdriver_reload_engines.sh
# Releases the /dev/nvidia* bind mounts, unloads nvidia_rs, reloads it with the README's options plus the driver version,
# rebinds the nodes, runs nvidia-smi. Fans stay in BMC full mode from the swap; NVIDIA's modules stay blocked for this boot.
set -uo pipefail
U=${SUDO_USER:?run with sudo from your own account}; UH=$(getent passwd "$U" | cut -d: -f6); N=$UH/nvdriver; OUT=$UH/nvdab
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ -d /sys/module/nvidia_rs ] || { echo "ABORT: nvidia_rs is not loaded; use nvdriver_swap.sh"; exit 1; }
[ -d /sys/module/nvidia ] && { echo "ABORT: NVIDIA's nvidia module is loaded"; exit 1; }
[ "$(cat /sys/module/nvidia_rs/parameters/runtime_engines 2>/dev/null)" = Y ] && { echo "ABORT: already loaded with runtime_engines"; exit 1; }
bash $N/tools/bind_dev_nodes.sh --unbind || true
rmmod nvidia_rs || { echo "ABORT: rmmod nvidia_rs failed"; exit 1; }
echo "== nvidia_rs unloaded; reloading with pci_target=* runtime_engines=1"
insmod $N/kernel-open/nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04; rc=$?
dmesg -T | tail -150 > $OUT/dmesg_engines.txt; chown "$U": $OUT/dmesg_engines.txt
[ $rc = 0 ] || { echo "ABORT: insmod failed (rc $rc); see ~/nvdab/dmesg_engines.txt. Reboot to restore."; exit 1; }
echo "== GPUs bound to nvidia_rs: $(ls /sys/bus/pci/drivers/nvidia_rs/ | grep -c '^0000:')"
bash $N/tools/bind_dev_nodes.sh --bind || { echo "ABORT: device-node bind failed. Reboot to restore."; exit 1; }
nvidia-smi; rc=$?
dmesg -T | tail -150 > $OUT/dmesg_engines.txt; chown "$U": $OUT/dmesg_engines.txt
[ $rc = 0 ] && echo "ENGINES_OK: nvidia-smi works on nvdriver" || echo "NVIDIA_SMI_FAILED (rc $rc): see ~/nvdab/dmesg_engines.txt; reboot to restore"
