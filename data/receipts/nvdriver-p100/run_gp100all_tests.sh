#!/bin/bash
# PREREG_RETEST_GP100ALL.md tests, run from the desktop as mark AFTER Mark's `sudo bash ~/nvdriver_swap_gp100all.sh` printed
# SWAP_OK on .194. G1 nvidia-smi, G2 cuda_probe on each card, then card 0 only with the stock baseline's binary and flags:
# llama-bench 9B (as ab_bench_ops.sh), KLD (as restore_check_r2.sh), M1 9B thinking off greedy (arm NVDAB_GP100ALL_9B).
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_gp100all.log; mkdir -p $H/raw; log() { echo "GP100ALL $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; BIN='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; WD='~/nvdab'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'; ENV1="CUDA_VISIBLE_DEVICES=0 GGML_CUDA_ALLREDUCE=internal"
GPU1="-ngl 99 -sm layer -fit off"; FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
hw() { rx 'for h in /sys/class/hwmon/hwmon*; do [ "$(cat $h/name 2>/dev/null)" = nvdriver ] && echo "$(basename $(readlink -f $h/device 2>/dev/null)) t=$(( $(cat $h/temp1_input)/1000 ))C gpc=$(cat $h/gpc_clock_mhz 2>/dev/null) mem=$(cat $h/mem_clock_mhz 2>/dev/null)"; done | tr "\n" ";"'; }

rx 'lsmod | grep -q "^nvidia_rs"' || { log "ABORT: nvidia_rs not loaded"; exit 1; }
rx 'test -d /sys/module/nvidia' && { log "ABORT: NVIDIA's nvidia module is loaded"; exit 1; }
T0=$(rx 'date "+%F %T"')   # dmesg is restricted for mark on .194; journalctl -k is not
log "start; kernel $(rx 'uname -r'); binary $(rx "sha256sum $BIN/llama-server | cut -c1-16"); hwmon: $(hw)"
rx "nvidia-smi --query-gpu=index,name,memory.total,temperature.gpu,clocks.sm,clocks.mem --format=csv > $WD/g1_nvsmi_tests.csv 2>&1"; log "G1 nvidia-smi rc=$? $(rx "tail -n +2 $WD/g1_nvsmi_tests.csv | tr '\n' ';'")"
for d in 0 1 2 3; do
  rx "timeout 120 python3 -I ~/cuda_probe.py $d > $WD/g1_probe_dev$d.txt 2>&1"; log "G2 probe dev$d rc=$? $(rx "tail -2 $WD/g1_probe_dev$d.txt | tr '\n' ' '" | cut -c1-200)"
done
rx "$ENV1 timeout 1800 $BIN/llama-bench -m $Q35 -ngl 99 -sm layer -p 512 -n 128 -r 3 -o md > $WD/bench9_GP100ALL.md 2>&1"
log "G5 bench 9B rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench9_GP100ALL.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '") (stock 368.28 / 30.43); hwmon: $(hw)"
rx "$ENV1 timeout 3600 $BIN/llama-perplexity -m $Q35 --kl-divergence-base ~/drift/kld_base.bin --kl-divergence -c 512 --chunks 10 $GPU1 -ctk f16 -ctv f16 > $WD/kld_GP100ALL.log 2>&1"
log "G3 KLD rc=$? $(rx "grep -E 'Mean    KLD|Same top p|failed to initialize' $WD/kld_GP100ALL.log | tr '\n' ' '") (stock 0.000603 / 99.059 %)"
rx "$ENV1 setsid nohup $BIN/llama-server -m $Q35 $GPU1 $FL --host 0.0.0.0 --port $PORT > $WD/server_GP100ALL.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
ok=0; for i in $(seq 300); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "G4 M1 server healthy=$ok"
if [ $ok = 1 ]; then
  ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm NVDAB_GP100ALL_9B --max-tokens 1024 --usage \
      --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"stack\": \"n194 card 0 on dcr000/nvdriver gp100-all 97834896, boot clocks, kernel 7.0.0-44\", \"prereg\": \"nvdriver-p100/PREREG_RETEST_GP100ALL.md\"}" ) > $H/raw/run_GP100ALL.log 2>&1
  log "G4 M1 rc=$? rows=$(( $(wc -l < $QA/raw/main_NVDAB_GP100ALL_9B.jsonl) - 1 ))"
fi
rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 3
log "end hwmon: $(hw)"
rx "journalctl -k --since '$T0' --no-pager -o short-iso" > $H/raw/g1_dmesg_tests.txt 2>&1; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/g1_dmesg_tests.txt
log "G6 dmesg during tests: $(wc -l < $H/raw/g1_dmesg_tests.txt) lines, Xid/fault/trace lines: $(grep -c -i -E 'xid|fault|call trace|BUG|oops' $H/raw/g1_dmesg_tests.txt)"
for f in kld_GP100ALL.log bench9_GP100ALL.md server_GP100ALL.log g1_nvsmi_tests.csv g1_probe_dev0.txt g1_probe_dev1.txt g1_probe_dev2.txt g1_probe_dev3.txt; do scp -q $HOST:nvdab/$f $H/raw/ 2>/dev/null; done
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/kld_GP100ALL.log $H/raw/server_GP100ALL.log 2>/dev/null
$PY - <<'PY' >> $S
import json
P="/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_NVDAB_%s_9B.jsonl"
try:
    a={r["id"]:r for r in map(json.loads,open(P%"GP100ALL")) if "id" in r}
    b={r["id"]:r for r in map(json.loads,open(P%"STOCK")) if "id" in r}
    print(f"GP100ALL G4 same answer text as NVDAB_STOCK_9B: {sum(a[i]['content']==b[i]['content'] for i in b if i in a)}/{len(b)}; same grade: {sum(a[i]['grade']==b[i]['grade'] for i in b if i in a)}/{len(b)}")
except Exception as e: print("GP100ALL G4 compare failed:", e)
PY
log TESTS_DONE
