#!/bin/bash
# nvdriver A/B on .194: one measurement set, run once per driver. Usage: ab_measure.sh LABEL   (STOCK or NVD)
# Fixed binary: mainline 33aeb17f8 + sm60 fp32 carve-out (~/llama.cpp-33aeb17f-fp32); op tests from the PR 32891 build.
set -u
L=${1:?label}; R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_ab.log; log() { echo "$L $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; BIN='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; OPS='~/llama.cpp-pr32891/build_sm60/bin'; WD='~/nvdab'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'; Q27='~/AI/Models/qwopus/Qwen3.8-27B-Q8_0.gguf'
ENV1="CUDA_VISIBLE_DEVICES=0 GGML_CUDA_ALLREDUCE=internal"; ENV2="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; GPU1="-ngl 99 -sm layer -fit off"
FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
rx "mkdir -p $WD; nvidia-smi -q > $WD/smi_before_$L.txt 2>&1; cat /proc/driver/nvidia/version > $WD/version_$L.txt 2>&1; lsmod | grep -E '^nvidia' > $WD/lsmod_$L.txt"
log "driver: $(rx "head -1 $WD/version_$L.txt"); modules: $(rx "awk '{print \$1}' $WD/lsmod_$L.txt | tr '\n' ' '"); binary $(rx "sha256sum $BIN/llama-server | cut -c1-16")"
rx "$ENV1 $BIN/llama-perplexity -m $Q35 --kl-divergence-base ~/drift/kld_base.bin --kl-divergence -c 512 --chunks 10 $GPU1 -ctk f16 -ctv f16 > $WD/kld_$L.log 2>&1"
log "KLD rc=$? $(rx "grep -E 'Mean    KLD|Same top p' $WD/kld_$L.log | tr '\n' ' '")"
rx "$ENV1 setsid nohup $BIN/llama-server -m $Q35 $GPU1 $FL --host 0.0.0.0 --port $PORT > $WD/server_$L.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "M1 server healthy=$ok"
if [ $ok = 1 ]; then
  ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm NVDAB_${L}_9B --max-tokens 1024 --usage \
      --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"stack\": \"n194 $L\", \"prereg\": \"nvdriver-p100/PROTOCOL_DRAFT.md\"}" > $H/raw/run_NVDAB_${L}_9B.log 2>&1 )
  log "M1 rc=$? rows=$(( $(wc -l < $QA/raw/main_NVDAB_${L}_9B.jsonl) - 1 ))"
fi
rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 5
rx "$ENV1 $BIN/llama-bench -m $Q35 $GPU1 -p 512 -n 128 -r 3 -o md > $WD/bench9_$L.md 2>&1"; log "bench 9B rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench9_$L.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '")"
rx "$ENV2 $BIN/llama-bench -m $Q27 $GPU1 -p 512 -n 128 -r 3 -o md > $WD/bench27_$L.md 2>&1"; log "bench 27B rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench27_$L.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '")"
for op in MUL_MAT FLASH_ATTN_EXT; do rx "$OPS/test-backend-ops -b CUDA0 -o $op > $WD/ops_${op}_$L.log 2>&1"; log "ops $op rc=$? $(rx "grep -E 'tests passed' $WD/ops_${op}_$L.log | tail -1")"; done
rx "nvidia-smi -q > $WD/smi_after_$L.txt 2>&1"
for f in kld_$L.log server_$L.log bench9_$L.md bench27_$L.md ops_MUL_MAT_$L.log ops_FLASH_ATTN_EXT_$L.log smi_before_$L.txt smi_after_$L.txt version_$L.txt lsmod_$L.txt; do scp -q $HOST:nvdab/$f $H/raw/ 2>/dev/null; done
grep -l '/home/' $H/raw/*_$L.* 2>/dev/null | while read -r f; do sed -i 's#/home/[^/]*/#~/#g' "$f"; done
log AB_DONE
