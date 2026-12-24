#!/bin/bash
# PREREG_PUZZLES.md on the desktop RX 9070 XT, after ../run_dory.sh m1on. Starts only if that finished by itself.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/dory2/puzzles; PY=$R/venv_cachyos/bin/python3; B=$R/engines/llama_cpp_c7a20095/build_rocm/bin; PORT=8096
M=$HOME/models/dory2/NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16.gguf; QW=/mnt/TG_2TB/AI/Models/dr-tulu2-gguf/Qwen3.5-4B-Q8_0.gguf; mkdir -p $H/raw
log(){ echo "$(date '+%F %T') $*" >> $H/state.log; }
intent(){ $PY $R/tools/intent.py post id=dory2-puzzles host=desktop job=dory2-puzzles owner=claude-apollo-e1f7 "$@" >> $H/state.log 2>&1; }
while systemctl --user is-active -q dory-run; do sleep 30; done
grep -q M1ON_DONE $H/../state.log || { log "NOT STARTED: Part 3 did not finish (stopped or failed)"; exit 0; }
[ "$(sha256sum $H/items.jsonl | cut -c1-16)" = 905016a5c134f2c9 ] || { log "ABORT: items changed"; exit 1; }
intent state=start gpus=0 "note=multi-step puzzles without written thinking, 1 to 4 loops"
arm(){ # arm NAME MODEL SERVERFLAGS -- RUNFLAGS
  local a=$1 m=$2 i ok=0 S=(); shift 2; while [ "$1" != -- ]; do S+=("$1"); shift; done; shift
  pgrep -x llama-server > /dev/null && { log "ABORT: another llama-server is running"; intent state=abort; exit 1; }
  LD_LIBRARY_PATH=$B $B/llama-server -m $m -ngl 99 -ctk f16 -ctv f16 --jinja --cache-ram 0 --host 127.0.0.1 --port $PORT "${S[@]}" > $H/raw/server_$a.log 2>&1 & SP=$!; echo $SP > $H/raw/server.pid
  for i in $(seq 120); do curl -s -m 2 127.0.0.1:$PORT/health | grep -q '"ok"' && { ok=1; break; }; kill -0 $SP 2>/dev/null || break; sleep 1; done
  if [ $ok = 1 ]; then $PY $H/puzzles.py run http://127.0.0.1:$PORT $H/items.jsonl $H/raw/$a.jsonl "$@" > $H/raw/run_$a.log 2>&1; log "$a rc=$? rows=$(wc -l < $H/raw/$a.jsonl)"; else log "$a server FAILED"; fi
  kill $SP 2>/dev/null; wait $SP 2>/dev/null; sed -i "s#$HOME#~#g" $H/raw/server_$a.log; sleep 2; }
L(){ echo "dory2.num_loops=int:$1,dory2.recurrent_kv_cache_mode=str:per_loop"; }
for k in 1 2 3 4; do arm PZ$k $M --override-kv "$(L $k)" -c 4096 -np 1 --; done
arm PZ1T $M --override-kv "$(L 1)" -c 27000 -np 3 --kv-unified -- --think --first 12 --par 3
arm PZQ $QW -c 4096 -np 1 --
$PY $H/puzzles.py score $H/raw/PZ*.jsonl --json $H/RESULT_puzzles.json > $H/raw/score.txt 2>&1; intent state=done; log "PUZZLES_DONE"
