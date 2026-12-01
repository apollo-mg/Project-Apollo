#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/nvdriver_swap.sh
# Swaps NVIDIA's 580.178.04 kernel modules for nvdriver (QuixiAI, ~/nvdriver at e83dd0e, built with `make modules`) for
# THIS boot only: nothing is installed, no DKMS, no blacklist, no /lib/modules change. A reboot restores NVIDIA's driver.
# Saves dmesg either way to ~/nvdab/dmesg_swap.txt.
set -uo pipefail
U=${SUDO_USER:?run with sudo from your own account}; UH=$(getent passwd "$U" | cut -d: -f6); N=$UH/nvdriver; OUT=$UH/nvdab; mkdir -p $OUT
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ "$(git -C $N rev-parse --short=7 HEAD)" = e83dd0e ] || { echo "ABORT: ~/nvdriver is not at e83dd0e"; exit 1; }
[ -f $N/kernel-open/nvidia_rs.ko ] || { echo "ABORT: module not built"; exit 1; }
if nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -q .; then echo "ABORT: GPU processes running"; nvidia-smi; exit 1; fi
dmesg -T | tail -5 > $OUT/dmesg_before_swap.txt
systemctl stop nvidia-persistenced 2>/dev/null || true
for m in nvidia_uvm nvidia_drm nvidia_modeset nvidia_peermem nvidia; do
  if lsmod | grep -q "^$m "; then rmmod $m || { echo "ABORT: rmmod $m failed (something holds it: fuser -v /dev/nvidia*)"; exit 1; }; fi
done
if lsmod | grep -q '^nvidia '; then echo "ABORT: NVIDIA's nvidia module still loaded"; exit 1; fi
echo "== NVIDIA modules unloaded; loading nvdriver"
insmod $N/kernel-open/nvidia_rs.ko driver_version=580.178.04; rc=$?
dmesg -T | tail -80 > $OUT/dmesg_swap.txt; chown "$U": $OUT/dmesg_swap.txt $OUT/dmesg_before_swap.txt
[ $rc = 0 ] || { echo "ABORT: insmod failed (rc $rc); see ~/nvdab/dmesg_swap.txt. Reboot to restore NVIDIA's driver."; exit 1; }
bash $N/tools/bind_dev_nodes.sh --bind || { echo "ABORT: device-node bind failed; see ~/nvdab/dmesg_swap.txt. Reboot to restore."; exit 1; }
lsmod | grep -E '^nvidia' > $OUT/lsmod_swap.txt; chown "$U": $OUT/lsmod_swap.txt
nvidia-smi && echo "SWAP_OK: nvdriver is serving the GPUs for this boot; a reboot restores NVIDIA's 580.178.04" || echo "SWAP_LOADED_BUT_NVIDIA_SMI_FAILED: see ~/nvdab/dmesg_swap.txt; reboot to restore"
