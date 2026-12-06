#!/bin/bash
# After the 2026-12-06 gp100-all retest (PREREG_RETEST_GP100ALL.md): a power cycle restored NVIDIA 580.178.04 (kernel 7.0.0-44).
# Same patched binary as every stock reference. Card 0 (02:00.0): KLD (stock 0.000603 / 99.059 %) and M1 9B (NVDAB_STOCK_9B)
# must match. Card 83:00.0 (PCI order index 3), the one card the branch brought up: the same on NVIDIA's driver, the stock
# control for that card's numbers under the branch (NVDAB_GP100ALL83_9B, kld_GP100ALL83.log, bench9_GP100ALL83.md).
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_gp100all.log; log() { echo "RESTORE_G $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; BIN='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; WD='~/nvdab'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'; GPU1="-ngl 99 -sm layer -fit off"; FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
log "driver: $(rx 'head -1 /proc/driver/nvidia/version' | cut -c1-80); kernel $(rx 'uname -r'); binary $(rx "sha256sum $BIN/llama-server | cut -c1-16"); fan daemon $(rx 'systemctl is-active gpu-fan-control'); nvidia_rs loaded: $(rx 'test -d /sys/module/nvidia_rs && echo yes || echo no')"
check() {  # check TAG CUDA_ENV ARM META_CARD
  local T=$1 ENV="$2 GGML_CUDA_ALLREDUCE=internal" ARM=$3
  rx "$ENV $BIN/llama-bench -m $Q35 -ngl 99 -sm layer -p 512 -n 128 -r 3 -o md > $WD/bench9_$T.md 2>&1"
  log "$T bench rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench9_$T.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '")"
  rx "$ENV $BIN/llama-perplexity -m $Q35 --kl-divergence-base ~/drift/kld_base.bin --kl-divergence -c 512 --chunks 10 $GPU1 -ctk f16 -ctv f16 > $WD/kld_$T.log 2>&1"
  log "$T KLD rc=$? $(rx "grep -E 'Mean    KLD|Same top p|failed to initialize' $WD/kld_$T.log | tr '\n' ' '")"
  rx "$ENV setsid nohup $BIN/llama-server -m $Q35 $GPU1 $FL --host 0.0.0.0 --port $PORT > $WD/server_$T.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
  local ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "$T M1 server healthy=$ok"
  if [ $ok = 1 ]; then
    ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm $ARM --max-tokens 1024 --usage \
        --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"stack\": \"n194 NVIDIA 580.178.04 after the gp100-all retest, $4, kernel 7.0.0-44\", \"prereg\": \"nvdriver-p100/PREREG_RETEST_GP100ALL.md\"}" ) > $H/raw/run_$T.log 2>&1
    log "$T M1 rc=$? rows=$(( $(wc -l < $QA/raw/main_$ARM.jsonl) - 1 ))"
  fi
  rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 3
  scp -q $HOST:nvdab/kld_$T.log $HOST:nvdab/bench9_$T.md $H/raw/; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/kld_$T.log
}
check RESTORE_G "CUDA_VISIBLE_DEVICES=0" NVDAB_RESTORE_G_9B "card 0 (02:00.0)"
check RESTORE_G83 "CUDA_DEVICE_ORDER=PCI_BUS_ID CUDA_VISIBLE_DEVICES=3" NVDAB_RESTORE_G83_9B "card 83:00.0"
$PY - <<'PY' >> $S
import json
P="/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_NVDAB_%s_9B.jsonl"
def load(a):
    try: return {r["id"]:r for r in map(json.loads,open(P%a)) if "id" in r}
    except Exception: return {}
st=load("STOCK")
for a,b in (("RESTORE_G","STOCK"),("RESTORE_G83","STOCK"),("GP100ALL83","RESTORE_G83"),("GP100ALL83","STOCK")):
    A,B=load(a),load(b)
    n=sum(A[i]["content"]==B[i]["content"] for i in B if i in A); g=sum(A[i]["grade"]==B[i]["grade"] for i in B if i in A)
    print(f"RESTORE_G compare {a} vs {b}: same answer text {n}/{len(B)}, same grade {g}/{len(B)}")
PY
log RESTORE_DONE
