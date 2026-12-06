#!/bin/bash
# Desktop side of gp100all_card83.sh: wait for its llama-server (card 83:00.0 under dcr000/nvdriver gp100-all 97834896), run M1
# 9B thinking off greedy (arm NVDAB_GP100ALL83_9B), compare with the stock baseline, then stop the server and fetch the logs.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state_gp100all.log; log() { echo "GP100ALL83 $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; IP=10.0.0.194; PORT=8190; rx() { ssh -o BatchMode=yes $HOST "$1"; }
ok=0; for i in $(seq 720); do
  rx 'grep -q "G2_FAILED\|G2_DONE" ~/nvdab/g2_card83.log 2>/dev/null' && break
  curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; sleep 5; done
log "card83 log: $(rx 'cat ~/nvdab/g2_card83.log' | cut -c1-400 | tr '\n' '|')"
if [ $ok = 1 ]; then
  ( cd $QA && $PY run_main.py --url http://$IP:$PORT --arm NVDAB_GP100ALL83_9B --max-tokens 1024 --usage \
      --meta "{\"model\": \"Qwen3.5-9B-Q8_0.gguf (f904644b)\", \"commit\": \"33aeb17f8 +sm60-fp32-carveout\", \"stack\": \"n194 card 83:00.0 alone (namespace launcher) on dcr000/nvdriver gp100-all 97834896, boot clocks, kernel 7.0.0-44\", \"prereg\": \"nvdriver-p100/PREREG_RETEST_GP100ALL.md (deviation path)\"}" ) > $H/raw/run_GP100ALL83.log 2>&1
  log "G4 M1 rc=$? rows=$(( $(wc -l < $QA/raw/main_NVDAB_GP100ALL83_9B.jsonl) - 1 ))"
  $PY - <<'PY' >> $S
import json
P="/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_NVDAB_%s_9B.jsonl"
a={r["id"]:r for r in map(json.loads,open(P%"GP100ALL83")) if "id" in r}
b={r["id"]:r for r in map(json.loads,open(P%"STOCK")) if "id" in r}
print(f"GP100ALL83 G4 same answer text as NVDAB_STOCK_9B (card 02, stock): {sum(a[i]['content']==b[i]['content'] for i in b if i in a)}/{len(b)}; same grade: {sum(a[i]['grade']==b[i]['grade'] for i in b if i in a)}/{len(b)}")
PY
fi
rx 'touch ~/nvdab/g2_stop'; sleep 10
for f in g2_card83.log g2_probe83.txt bench9_GP100ALL83.md kld_GP100ALL83.log server_GP100ALL83.log g2_launcher.out; do scp -q $HOST:nvdab/$f $H/raw/ 2>/dev/null; done
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/g2_*.txt $H/raw/g2_*.log $H/raw/g2_*.out $H/raw/kld_GP100ALL83.log $H/raw/server_GP100ALL83.log 2>/dev/null
rx "journalctl -k --since '-3h' --no-pager -o short-iso" | sed -E 's#/home/[a-z_][a-z0-9_-]*#~#g' > $H/raw/g2_kernel.txt 2>&1
log "G6 kernel log lines: $(wc -l < $H/raw/g2_kernel.txt); Xid/trace/oops: $(grep -c -i -E 'xid|call trace|oops|BUG:' $H/raw/g2_kernel.txt)"
log CARD83_DONE
