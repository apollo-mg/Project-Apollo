#!/bin/bash
# Run ON .194 as root (Mark): sudo bash ~/stock_snapshot.sh      h4rm0n1c's read-only capture (#141, 7972927567) on NVIDIA's driver: one card + dmesg, four cards, then 60 s with a load.
set -uo pipefail
U=${SUDO_USER:?run with sudo}; UH=$(getent passwd "$U" | cut -d: -f6); P=$UH/p100snap.py; O=$UH/nvdab/snap; mkdir -p $O; cd $O; stop(){ echo "ABORT: $*"; chown -R "$U": $O; exit 1; }
[ "$(sha256sum $P | cut -d' ' -f1)" = a9e0b45a93d5cede003becc36ce2f794a984efdb56dfc560a57ddd4edbddb9e2 ] || stop "p100snap.py is not the file that was read"
[ -d /sys/module/nvidia_rs ] || [ -e /run/a5_loaded ] && stop "this boot has run nvdriver; needs a fresh boot on NVIDIA's driver"
[ -z "$(nvidia-smi --query-compute-apps=pid --format=csv,noheader)" ] || stop "GPU processes are running"; nvidia-smi -q > stock_smi_q_private.txt
# the eight fuse words after the 580 ACR has run under nvdriver (PREREG_580ACR.md A7); read-only, same tool and rule as on .73
[ "$(sha256sum $UH/fuse_classify.py | cut -c1-16)" = cdf5cb4c13e315aa ] || stop "fuse_classify.py is not the committed file"; python3 -I $UH/fuse_classify.py | tee fuses_after.txt
new(){ journalctl -k -b --no-pager -o short-monotonic | grep -v -i 'audit\|systemd' | tail -n +$((L+1)); }; L=$(journalctl -k -b --no-pager -o short-monotonic | grep -v -i 'audit\|systemd' | wc -l)
python3 -I $P capture --card 0000:83:00.0 --out p100-one.json || stop "one card"; sleep 3; new | tee dmesg_after_one.txt; [ -s dmesg_after_one.txt ] && stop "new kernel lines after the first card; not going on"
python3 -I $P capture --out p100-idle.json || stop "four cards"; sleep 2; new | tee dmesg_after_idle.txt; [ -s dmesg_after_idle.txt ] && stop "new kernel lines after four cards; not going on"
( sleep 10; exec sudo -u "$U" env GGML_CUDA_ALLREDUCE=internal timeout 35 $UH/llama.cpp-33aeb17f-fp32/build_sm60/bin/llama-bench -m $UH/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf -ngl 99 -sm layer -p 2048 -n 256 -r 50 > load.txt 2>&1 ) & B=$!
python3 -I $P watch --seconds 60 --out p100-load.json || stop "watch"; wait $B; new | tee dmesg_after_load.txt; chown -R "$U": $O; ls -la $O | cut -c20-; echo "SNAP_DONE. Tell Claude."
