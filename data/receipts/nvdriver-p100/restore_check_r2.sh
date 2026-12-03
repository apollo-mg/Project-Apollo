#!/bin/bash
# After the 2026-12-02 nvdriver 846728b retest: graceful poweroff + boot restored NVIDIA 580.178.04 (kernel 7.0.0-44).
# Same patched binary: KLD against the CPU (stock: 0.000603 / 99.059 %) and M1 9B (stock: NVDAB_STOCK_9B) must match.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_ab.log; log() { echo "RESTORE_R2 $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; BIN='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; WD='~/nvdab'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'; ENV1="CUDA_VISIBLE_DEVICES=0 GGML_CUDA_ALLREDUCE=internal"; GPU1="-ngl 99 -sm layer -fit off"
FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
log "driver: $(rx 'head -1 /proc/driver/nvidia/version'); kernel $(rx 'uname -r'); binary $(rx "sha256sum $BIN/llama-server | cut -c1-16"); fan daemon $(rx 'systemctl is-active gpu-fan-control')"
rx "$ENV1 $BIN/llama-perplexity -m $Q35 --kl-divergence-base ~/drift/kld_base.bin --kl-divergence -c 512 --chunks 10 $GPU1 -ctk f16 -ctv f16 > $WD/kld_RESTORE_R2.log 2>&1"
log "KLD rc=$? $(rx "grep -E 'Mean    KLD|Same top p|failed to initialize' $WD/kld_RESTORE_R2.log | tr '\n' ' '")"
rx "$ENV1 setsid nohup $BIN/llama-server -m $Q35 $GPU1 $FL --host 0.0.0.0 --port $PORT > $WD/server_RESTORE_R2.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 2; done; log "M1 server healthy=$ok"
if [ $ok = 1 ]; then
  ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm NVDAB_RESTORE_R2_9B --max-tokens 1024 --usage \
      --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"stack\": \"n194 stock after nvdriver 846728b retest, kernel 7.0.0-44\", \"prereg\": \"nvdriver-p100/PREREG_RETEST_MASTER.md\"}" > $H/raw/run_NVDAB_RESTORE_R2_9B.log 2>&1 )
  log "M1 rc=$? rows=$(( $(wc -l < $QA/raw/main_NVDAB_RESTORE_R2_9B.jsonl) - 1 ))"
fi
rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 3
scp -q $HOST:nvdab/kld_RESTORE_R2.log $H/raw/; sed -i 's#/home/[^/]*/#~/#g' $H/raw/kld_RESTORE_R2.log
$PY - <<'PY' >> $S
import json
a={r["id"]:r["content"] for r in map(json.loads,open("/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_NVDAB_RESTORE_R2_9B.jsonl")) if "id" in r}
b={r["id"]:r["content"] for r in map(json.loads,open("/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_NVDAB_STOCK_9B.jsonl")) if "id" in r}
print(f"RESTORE_R2 M1 same answer text as NVDAB_STOCK_9B (kernel -43): {sum(a.get(i)==b[i] for i in b)}/{len(b)}")
PY
log RESTORE_DONE
