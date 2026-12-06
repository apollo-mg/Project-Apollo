#!/bin/bash
# PREREG_RETEST_GP100ALL.md, deviation path: run INSIDE the branch's rmapi_namespace_launcher as mark, with only 0000:83:00.0
# presented (the one card whose GP100 bring-up completed). Probe, llama-bench, KLD, then llama-server for M1 (driven from the
# desktop) until ~/nvdab/g2_stop exists. Started by Mark:
#   sudo nohup python3 ~/nvdriver-gp100all/tools/rmapi_namespace_launcher.py --gpu-node 3=/dev/nvidia-rs-rmapi-gpu3 \
#     --bdf 3=0000:83:00.0 --user 1000:1000 -- bash ~/gp100all_card83.sh > ~/nvdab/g2_launcher.out 2>&1 &
export HOME=$(getent passwd "$(id -u)" | cut -d: -f6)   # sudo leaves HOME=/root after the launcher drops to mark
W=$HOME/nvdab; BIN=$HOME/llama.cpp-33aeb17f-fp32/build_sm60/bin; Q=$HOME/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf
L=$W/g2_card83.log; log() { echo "$(date '+%F %T') $*" >> $L; }
rm -f $W/g2_stop
log "inside launcher as $(id -u): nodes $(ls /dev/nvidia* 2>/dev/null | tr '\n' ' '); gpus $(ls /proc/driver/nvidia/gpus 2>/dev/null | tr '\n' ' ')"
timeout 120 python3 -I $HOME/cuda_probe.py 0 > $W/g2_probe83.txt 2>&1; rc=$?
log "probe rc=$rc $(tail -3 $W/g2_probe83.txt | tr '\n' ' ')"
[ $rc = 0 ] || { log "G2_FAILED"; exit 1; }
export GGML_CUDA_ALLREDUCE=internal
timeout 1800 $BIN/llama-bench -m $Q -ngl 99 -sm layer -p 512 -n 128 -r 3 -o md > $W/bench9_GP100ALL83.md 2>&1
log "bench rc=$? $(grep -E 'pp512|tg128' $W/bench9_GP100ALL83.md | awk -F'|' '{print $(NF-1)}' | tr '\n' ' ') (stock card 0: 368.28 / 30.43)"
timeout 3600 $BIN/llama-perplexity -m $Q --kl-divergence-base $HOME/drift/kld_base.bin --kl-divergence -c 512 --chunks 10 -ngl 99 -sm layer -fit off -ctk f16 -ctv f16 > $W/kld_GP100ALL83.log 2>&1
log "kld rc=$? $(grep -E 'Mean    KLD|Same top p|failed to initialize' $W/kld_GP100ALL83.log | tr '\n' ' ') (stock 0.000603 / 99.059 %)"
$BIN/llama-server -m $Q -ngl 99 -sm layer -fit off -c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0 --host 0.0.0.0 --port 8190 > $W/server_GP100ALL83.log 2>&1 &
S=$!; log "server pid $S"
while [ ! -e $W/g2_stop ] && kill -0 $S 2>/dev/null; do sleep 5; done
kill $S 2>/dev/null; wait $S 2>/dev/null; log "G2_DONE server stopped"
