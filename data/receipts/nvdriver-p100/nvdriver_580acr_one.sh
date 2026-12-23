#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/nvdriver_580acr_one.sh 0000:83:00.0      PREREG_580ACR.md, one card, one load, one program, one unload, per cold boot.
# dcr000/nvdriver gp100-cuda-580 d86decdd (~/nvdriver-580), his parameters, no option for clocks, voltage, power or memory. Nothing is installed: modules, firmware path and
# the block on NVIDIA's modules live in /run and memory only. The host is powered OFF afterwards (never restarted). Logs: ~/nvdab/a5_<card>_*.
set -uo pipefail
BDF=${1:?which card, e.g. 0000:83:00.0}; T=$(echo $BDF | cut -d: -f2); U=${SUDO_USER:?run with sudo from your own account}; UH=$(getent passwd "$U" | cut -d: -f6)
N=$UH/nvdriver-580; O=$UH/nvdab/a5_$T; say(){ echo "== $*" | tee -a ${O}_run.log; }; stop(){ say "ABORT: $*"; chown -R "$U": $UH/nvdab; exit 1; }
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }; say "$(date '+%F %T') card $BDF, up $(cut -d. -f1 /proc/uptime) s"
[ -e /run/a5_loaded ] && stop "nvidia_rs was already loaded once in this boot; power off first"
[ "$(cut -d. -f1 /proc/uptime)" -lt 7200 ] || stop "this boot is older than two hours; start from a cold boot"
[ "$(git -C $N -c safe.directory=$N rev-parse HEAD)" = d86decdd0dc874be16c626090081e8082ad10712 ] || stop "source is not d86decdd"
(cd $N && sha256sum --quiet -c $UH/nvdab/a5_files.sha256) || stop "built files differ from the recorded ones"
[ "$(cat /sys/bus/pci/devices/$BDF/device)" = 0x15f8 ] || stop "$BDF is not a P100 16 GB"
[ -z "$(nvidia-smi --query-compute-apps=pid --format=csv,noheader 2>/dev/null)" ] || stop "GPU processes are running"
# 1. NVIDIA's driver first: brings the card up, and proves the test program on this very card
nvidia-smi --query-gpu=index,pci.bus_id,temperature.gpu,clocks.sm,clocks.mem,power.draw,ecc.mode.current --format=csv > ${O}_stock.csv || stop "nvidia-smi"
ID=$(nvidia-smi -i $BDF --query-gpu=uuid --format=csv,noheader); sudo -u "$U" env CUDA_VISIBLE_DEVICES=$ID python3 -I $UH/cuda_probe_kernel.py > ${O}_probe_stock.txt 2>&1; tail -2 ${O}_probe_stock.txt
grep -q '^PROBE_OK' ${O}_probe_stock.txt && grep -qi " at 0000:$T:" ${O}_probe_stock.txt || stop "the test program does not pass on NVIDIA's driver; nothing was changed"
# 2. hand over
systemctl stop gpu-fan-control 2>/dev/null; ipmitool raw 0x30 0x45 0x01 0x01 > /dev/null || { systemctl start gpu-fan-control; stop "could not set full fan mode"; }; say "fans full"
systemctl stop nvidia-persistenced 2>/dev/null; mkdir -p /run/modprobe.d; for m in nvidia nvidia_uvm nvidia_drm nvidia_modeset; do echo "install $m /bin/false"; done > /run/modprobe.d/nvdriver-ab.conf
for m in nvidia_uvm nvidia_drm nvidia_modeset nvidia_peermem nvidia; do [ -d /sys/module/$m ] && { rmmod $m || stop "rmmod $m"; }; done; [ -d /sys/module/nvidia ] && stop "NVIDIA's module is still loaded"
say "NVIDIA's driver unloaded; waiting 12 s"; sleep 12
install -D -m 0644 $N/target/firmware/nvidia-rs/580.178.04/gp100.fw /run/nvdriver-fw/nvidia-rs/580.178.04/gp100.fw; printf '/run/nvdriver-fw' > /sys/module/firmware_class/parameters/path
# 3. one load, one program, one unload
touch /run/a5_loaded; MARK="a5-$T-start-$(date +%s)"; echo "$MARK" > /dev/kmsg; keep(){ journalctl -k -b --no-pager -o short-monotonic | sed -n "/$MARK/,\$p" > ${O}_kernel.txt; sync; chown -R "$U": $UH/nvdab; }
insmod $N/kernel-open/nvidia_rs.ko pci_target=$BDF runtime_engines=1 driver_version=580.178.04 gp100_signed_gr=1; rc=$?; say "insmod nvidia_rs rc=$rc"; keep; [ $rc = 0 ] || stop "module did not load; power off"
insmod $N/kernel-open/uvm_bridge/nvidia_rs_uvm_bridge.ko; say "uvm bridge rc=$?"; sleep 2
NODE=$(ls /dev/nvidia-rs-rmapi-gpu* 2>/dev/null); [ "$(echo "$NODE" | wc -w)" = 1 ] && I=${NODE##*gpu} || I=; say "nodes: $(ls /dev/nvidia-rs* 2>/dev/null | tr '\n' ' ')"
if [ -n "$I" ]; then say "test program (no time limit; if it prints nothing new for five minutes, leave it alone and tell Claude)"
  python3 $N/tools/rmapi_namespace_launcher.py --gpu-node $I=$NODE --bdf $I=$BDF --user $(id -u "$U"):$(id -g "$U") -- python3 -I $UH/cuda_probe_kernel.py 2>&1 | tee ${O}_probe_580.txt; else say "no single card node; program not run"; fi
keep; sleep 3; rmmod nvidia_rs_uvm_bridge; say "rmmod uvm bridge rc=$?"; rmmod nvidia_rs; say "rmmod nvidia_rs rc=$?"; sleep 2; keep
# 4. verdict
say "ACR mailbox: $(grep -oE '4c470033 [0-9a-f]+' ${O}_kernel.txt | sort | uniq -c | tr '\n' ' ') | unload result: $(grep -oE '4c470317 [0-9a-f]+' ${O}_kernel.txt | tr '\n' ' ') | program: $(tail -1 ${O}_probe_580.txt 2>/dev/null)"
grep -n -E 'STOPPED|CHANGED|STILL PROTECTED|refuses|Xid|DMAR.*fault|BUG:|Oops|Call Trace' ${O}_kernel.txt | cut -c1-220 | tee -a ${O}_run.log
grep -q 'STILL PROTECTED' ${O}_kernel.txt && say "MEMORY STILL PROTECTED: after Claude powers the host off, pull the mains for a minute before the next start"
chown -R "$U": $UH/nvdab; say "A5_DONE $T. Leave NVIDIA's driver unloaded. Tell Claude; Claude powers the host off."
