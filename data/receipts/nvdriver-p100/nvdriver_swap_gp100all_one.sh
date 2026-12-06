#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/nvdriver_swap_gp100all_one.sh [BDF, default 0000:02:00.0]
# 2026-12-06 dcr000's one-card test (#141): the same warm hand-over, nvidia_rs bound to ONE failing card only.
# 2026-12-06 retest (PREREG_RETEST_GP100ALL.md). Swaps NVIDIA's 580.178.04 kernel modules for dcr000/nvdriver gp100-all 97834896
# (~/nvdriver-gp100all, built with `make modules uvm-bridge modeset-bridge`) for THIS boot only. Nothing is installed:
# no install.sh, no DKMS, no /etc or /lib change. The GP100 firmware pack goes to /run and firmware_class.path points there
# (both reset at reboot). A reboot restores NVIDIA's driver. Logs to ~/nvdab/g3_*.
set -uo pipefail
BDF=${1:-0000:02:00.0}
U=${SUDO_USER:?run with sudo from your own account}; UH=$(getent passwd "$U" | cut -d: -f6)
N=$UH/nvdriver-gp100all; OUT=$UH/nvdab; mkdir -p $OUT
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
[ "$(git -C $N rev-parse --short=8 HEAD)" = 97834896 ] || { echo "ABORT: $N is not at 97834896"; exit 1; }
for f in kernel-open/nvidia_rs.ko kernel-open/uvm_bridge/nvidia_rs_uvm_bridge.ko kernel-open/modeset_bridge/nvidia_rs_modeset_bridge.ko \
         target/firmware/nvidia-rs/580.178.04/gp100.fw; do
  [ -f $N/$f ] || { echo "ABORT: missing $f"; exit 1; }
done
if nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null | grep -q .; then echo "ABORT: GPU processes running"; nvidia-smi; exit 1; fi
# Stock reference: temperatures and memory as NVIDIA's driver reports them, just before the swap
nvidia-smi --query-gpu=index,pci.bus_id,temperature.gpu,memory.total,clocks.sm,clocks.mem,power.draw,ecc.mode.current --format=csv > $OUT/g3_stock_before_swap.csv
dmesg -T | tail -5 > $OUT/g3_dmesg_before_swap.txt
# Fans: stop the daemon and set BMC full-fan for the whole session.
systemctl stop gpu-fan-control 2>/dev/null || true
ipmitool raw 0x30 0x45 0x01 0x01 > /dev/null && echo "== fans: daemon stopped, BMC full mode (100 %) until reboot" || { echo "ABORT: could not set full fan mode"; systemctl start gpu-fan-control; exit 1; }
systemctl stop nvidia-persistenced 2>/dev/null || true
mkdir -p /run/modprobe.d
printf 'install nvidia /bin/false\ninstall nvidia_uvm /bin/false\ninstall nvidia_drm /bin/false\ninstall nvidia_modeset /bin/false\n' > /run/modprobe.d/nvdriver-ab.conf
for m in nvidia_uvm nvidia_drm nvidia_modeset nvidia_peermem nvidia; do
  if [ -d /sys/module/$m ]; then rmmod $m || { echo "ABORT: rmmod $m failed (holders: $(ls /sys/module/$m/holders 2>/dev/null | tr '\n' ' '))"; exit 1; }; fi
done
[ -d /sys/module/nvidia ] && { echo "ABORT: NVIDIA's nvidia module still loaded"; exit 1; }
echo "== NVIDIA modules unloaded"
# GP100 firmware pack (the branch requests nvidia-rs/580.178.04/gp100.fw at bring-up); /run + firmware_class.path, this boot only
install -D -m 0644 $N/target/firmware/nvidia-rs/580.178.04/gp100.fw /run/nvdriver-fw/nvidia-rs/580.178.04/gp100.fw
printf '/run/nvdriver-fw' > /sys/module/firmware_class/parameters/path
echo "== firmware path: $(cat /sys/module/firmware_class/parameters/path); linux-firmware gp100: $(ls /lib/firmware/nvidia/gp100/acr /lib/firmware/nvidia/gp100/gr | grep -c bin)"
insmod $N/kernel-open/nvidia_rs.ko pci_target=$BDF runtime_engines=1 driver_version=580.178.04 gp100_pmu_rtos=0; rc=$?
echo "== GPUs bound to nvidia_rs: $(ls /sys/bus/pci/drivers/nvidia_rs/ 2>/dev/null | grep -c '^0000:')"
dmesg -T | tail -200 > $OUT/g3_dmesg_swap.txt
[ $rc = 0 ] || { chown -R "$U": $OUT; echo "ABORT: insmod failed (rc $rc); see ~/nvdab/g3_dmesg_swap.txt. Reboot to restore."; exit 1; }
# Bridges, best effort, as install.sh loads them
insmod $N/kernel-open/uvm_bridge/nvidia_rs_uvm_bridge.ko && echo "== uvm bridge loaded" || echo "== uvm bridge did not load (continuing)"
insmod $N/kernel-open/modeset_bridge/nvidia_rs_modeset_bridge.ko && echo "== modeset bridge loaded" || echo "== modeset bridge did not load (continuing)"
bash $N/tools/bind_dev_nodes.sh --bind || { chown -R "$U": $OUT; echo "ABORT: device-node bind failed. Reboot to restore."; exit 1; }
lsmod > $OUT/g3_lsmod.txt
nvidia-smi > $OUT/g3_nvidia_smi.txt 2>&1; rc=$?
cat $OUT/g3_nvidia_smi.txt
dmesg -T | tail -300 > $OUT/g3_dmesg_swap.txt; chown -R "$U": $OUT
[ $rc = 0 ] && echo "SWAP_OK: nvdriver gp100-all 97834896 is serving $BDF for this boot; a reboot restores NVIDIA's 580.178.04" \
            || echo "SWAP_LOADED_BUT_NVIDIA_SMI_FAILED (rc $rc): see ~/nvdab/g3_dmesg_swap.txt; reboot to restore"
