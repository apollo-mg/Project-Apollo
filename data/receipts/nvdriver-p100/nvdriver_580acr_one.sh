#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/nvdriver_580acr_one.sh 0000:83:00.0      PREREG_580ACR.md, one card, one load, one program, one unload, per cold boot.
# dcr000/nvdriver gp100-cuda-580 d86decdd (~/nvdriver-580), his parameters, no option for clocks, voltage, power or memory. Nothing is installed: modules, firmware path and
# the block on NVIDIA's modules live in /run and memory only. The host is powered OFF afterwards (never restarted). Logs: ~/nvdab/a5_<card>_*.
set -uo pipefail
BDF=${1:?which card, e.g. 0000:83:00.0}; T=$(echo $BDF | cut -d: -f2); U=${SUDO_USER:?run with sudo from your own account}; UH=$(getent passwd "$U" | cut -d: -f6)
N=$UH/nvdriver-580; O=$UH/nvdab/a5_$T; say(){ echo "== $*" | tee -a ${O}_run.log; }; stop(){ say "ABORT: $*"; chown -R "$U": $UH/nvdab; exit 1; }
[ "$(id -u)" = 0 ] || { echo "run with sudo"; exit 1; }
if [ "${2:-}" = finish ]; then   # Deviation 1: boot 1 stopped before the release step; this does only that and the verdict, on the module that is still loaded
  [ -d /sys/module/nvidia_rs ] && [ -e /run/a5_loaded ] && [ -e /sys/bus/pci/drivers/nvidia_rs/$BDF ] || stop "nothing to finish: nvidia_rs does not hold $BDF"
  MARK=$(journalctl -k -b --no-pager -o cat | grep -oE "a5-$T-start-[0-9]+" | tail -1); [ -n "$MARK" ] || stop "start marker not found"; R1=0; [ -d /sys/module/nvidia_rs_uvm_bridge ] && { rmmod nvidia_rs_uvm_bridge; R1=$?; }
else
say "$(date '+%F %T') card $BDF, up $(cut -d. -f1 /proc/uptime) s"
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
fi
# 3. one load, one program, one unload. From here a closed terminal or Ctrl-C is ignored (children inherit it): the program must end by itself and the module must be unloaded
trap '' HUP INT
keep(){ journalctl -k -b --no-pager -o short-monotonic | sed -n "/$MARK/,\$p" > ${O}_kernel.txt; dmesg > ${O}_dmesg.txt; sync; chown -R "$U": $UH/nvdab; }
if [ "${2:-}" != finish ]; then
touch /run/a5_loaded; MARK="a5-$T-start-$(date +%s)"; echo "$MARK" > /dev/kmsg
insmod $N/kernel-open/nvidia_rs.ko pci_target=$BDF runtime_engines=1 driver_version=580.178.04 gp100_signed_gr=1; rc=$?; say "insmod nvidia_rs rc=$rc"; keep; [ $rc = 0 ] || stop "module did not load; power off"
insmod $N/kernel-open/uvm_bridge/nvidia_rs_uvm_bridge.ko; say "uvm bridge rc=$?"; sleep 2
NODE=$(ls /dev/nvidia-rs-rmapi-gpu* 2>/dev/null); [ "$(echo "$NODE" | wc -w)" = 1 ] && I=${NODE##*gpu} || I=; say "nodes: $(ls /dev/nvidia-rs* 2>/dev/null | tr '\n' ' ')"
if [ -n "$I" ]; then say "test program (no time limit; if it prints nothing new for five minutes, leave it alone and tell Claude)"
  python3 $N/tools/rmapi_namespace_launcher.py --gpu-node $I=$NODE --bdf $I=$BDF --user $(id -u "$U"):$(id -g "$U") -- python3 -I $UH/cuda_probe_kernel.py 2>&1 | tee ${O}_probe_580.txt; else say "no single card node; program not run"; fi
keep; sleep 3; rmmod nvidia_rs_uvm_bridge; R1=$?; say "rmmod uvm bridge rc=$R1"
fi
# the driver holds the card until it is unbound (docs/GPU_BRINGUP_GUIDE.md, line 243); this is where the protected region is released
say "releasing the card"; echo $BDF > /sys/bus/pci/drivers/nvidia_rs/unbind; say "unbind rc=$?"; for i in $(seq 1 30); do [ -e /sys/bus/pci/drivers/nvidia_rs/$BDF ] || break; sleep 1; done; keep; sleep 2; rmmod nvidia_rs; R2=$?; say "rmmod nvidia_rs rc=$R2"; sleep 2; keep
# 4. verdict: CLEAN needs positive evidence for every point; anything missing is NOT CLEAN
K=${O}_kernel.txt; say "bring-up notes in order (033 = PMU mailbox after EACH ACR run, load then unload; 317 = unload result; 350 = failed stop steps):"
grep -oE '4c4703(10|13|14|15|16|17|18|31|32|33|44|45|46|47|50) [0-9a-f]+|4c470033 [0-9a-f]+' $K | tr '\n' ';' | tee -a ${O}_run.log; echo
BAD=$(grep -n -i -E 'STOPPED|CHANGED|REFUSE|STILL PROTECTED|not released cleanly|did not answer|did not start|not started|starting without it|lacks a usable|is damaged|in use, the card|Xid|DMAR.*fault|BUG:|Oops|Call Trace' $K | cut -c1-220)
last(){ grep -oE "$1 [0-9a-f]+" $K | tail -1 | cut -d' ' -f2; }; zero(){ [ -n "$1" ] && [ -z "$(echo "$1" | tr -d 0)" ]; }; W=
grep -q "$MARK" $K || W="$W no-marker-in-log"; grep -q '^PROBE_OK' ${O}_probe_580.txt 2>/dev/null || W="$W program-not-ok"; [ "$R1" = 0 ] && [ "$R2" = 0 ] || W="$W unload-of-modules"
zero "$(last 4c470317)" || W="$W region-release($(last 4c470317))"; zero "$(last 4c470350)" || W="$W stop-steps($(last 4c470350))"; [ -z "$BAD" ] || { W="$W warning-lines"; echo "$BAD" | tee -a ${O}_run.log; }
[ -z "$W" ] && say "VERDICT $T: CLEAN" || say "VERDICT $T: NOT CLEAN:$W"
grep -q 'STILL PROTECTED' $K && say "MEMORY STILL PROTECTED: after Claude powers the host off, pull the mains for a minute before the next start"
chown -R "$U": $UH/nvdab; say "A5_DONE $T. Leave NVIDIA's driver unloaded. Tell Claude; Claude powers the host off."
