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
# Fans: gpu-fan-control reads GPU temperature through nvidia-smi and treats a failed read as 0 C (30 % duty). Stop it and
# put the BMC in full-fan mode for the whole session; the reboot that restores NVIDIA's driver restarts the daemon.
systemctl stop gpu-fan-control 2>/dev/null || true
ipmitool raw 0x30 0x45 0x01 0x01 > /dev/null && echo "== fans: daemon stopped, BMC full mode (100 %) until reboot" || { echo "ABORT: could not set full fan mode"; systemctl start gpu-fan-control; exit 1; }
systemctl stop nvidia-persistenced 2>/dev/null || true
# 12-01, second attempt: after the swap, nvidia-smi's library found the GPUs unclaimed and loaded NVIDIA's driver back
# through nvidia-modprobe. Block NVIDIA's modules for THIS boot only (/run is tmpfs; nothing under /etc changes).
mkdir -p /run/modprobe.d
printf 'install nvidia /bin/false\ninstall nvidia_uvm /bin/false\ninstall nvidia_drm /bin/false\ninstall nvidia_modeset /bin/false\n' > /run/modprobe.d/nvdriver-ab.conf
# 12-01: module presence by /sys/module, not `lsmod | grep -q` (under pipefail an early grep exit can SIGPIPE lsmod and
# read as "not loaded", which skipped nvidia_uvm on the first attempt)
for m in nvidia_uvm nvidia_drm nvidia_modeset nvidia_peermem nvidia; do
  if [ -d /sys/module/$m ]; then rmmod $m || { echo "ABORT: rmmod $m failed (holders: $(ls /sys/module/$m/holders 2>/dev/null | tr '\n' ' '); sudo fuser -v /dev/nvidia*)"; exit 1; }; fi
done
if [ -d /sys/module/nvidia ]; then echo "ABORT: NVIDIA's nvidia module still loaded"; exit 1; fi
echo "== NVIDIA modules unloaded; loading nvdriver"
# pci_target: nvdriver acquires no GPUs unless told (default empty); '*' = every NVIDIA display-class device
# runtime_engines=1: the README's recommended options line (`pci_target=* runtime_engines=1`); without it nvdriver stops at
# a software-only gate (no engine bring-up), which is what the 12-01 14:51 attempt showed
insmod $N/kernel-open/nvidia_rs.ko 'pci_target=*' runtime_engines=1 driver_version=580.178.04; rc=$?
ls /sys/bus/pci/drivers/nvidia_rs/ | grep -c '^0000:' | sed 's/^/== GPUs bound to nvidia_rs: /'
dmesg -T | tail -80 > $OUT/dmesg_swap.txt; chown "$U": $OUT/dmesg_swap.txt $OUT/dmesg_before_swap.txt
[ $rc = 0 ] || { echo "ABORT: insmod failed (rc $rc); see ~/nvdab/dmesg_swap.txt. Reboot to restore NVIDIA's driver."; exit 1; }
bash $N/tools/bind_dev_nodes.sh --bind || { echo "ABORT: device-node bind failed; see ~/nvdab/dmesg_swap.txt. Reboot to restore."; exit 1; }
lsmod > $OUT/lsmod_swap.txt; chown "$U": $OUT/lsmod_swap.txt
nvidia-smi && echo "SWAP_OK: nvdriver is serving the GPUs for this boot; a reboot restores NVIDIA's 580.178.04" || echo "SWAP_LOADED_BUT_NVIDIA_SMI_FAILED: see ~/nvdab/dmesg_swap.txt; reboot to restore"
