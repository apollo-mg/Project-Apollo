#!/usr/bin/env bash
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/fold-kv; O=$H/diag; B=$HOME/src/llama.cpp-fold/build_rocm/bin; P=8197
"$R/tools/benchmark_lock.sh" check >/dev/null 2>&1 && { echo "lock held" > "$O/state3.log"; exit 4; }
"$R/tools/benchmark_lock.sh" acquire "fold diag" $$ >/dev/null || exit 4
SP=; trap '[ -n "$SP" ] && kill "$SP" 2>/dev/null; wait; "$R/tools/benchmark_lock.sh" release >/dev/null 2>&1' EXIT
LLAMA_FOLD_UNFOLD_SCORES=1 "$B/llama-server" -m /mnt/TG_2TB/AI/Models/gemma4/gemma-4-12b-it-Q4_K_M.gguf -ngl 99 -c 16384 -b 2048 -ub 512 -np 1 --jinja --cache-ram 0 --ctx-checkpoints 0 --host 127.0.0.1 --port $P --fold-kv --fold-unfold --fold-unfold-tau 0.35 --fold-unfold-span 24 > "$O/server3.log" 2>&1 & SP=$!
for i in $(seq 180); do kill -0 $SP 2>/dev/null || { echo "server died" >> "$O/state3.log"; exit 1; }; curl -sf -m 3 http://127.0.0.1:$P/health >/dev/null && break; sleep 2; done
"$R/venv_cachyos/bin/python3" "$O/look3.py" http://127.0.0.1:$P "$O/server3.log" "$O/rows3.jsonl" >> "$O/state3.log" 2>&1; echo "ALL_DONE rc=$?" >> "$O/state3.log"
