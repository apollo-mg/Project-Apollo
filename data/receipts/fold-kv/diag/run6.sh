#!/usr/bin/env bash
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/fold-kv; O=$H/diag; B=$HOME/src/llama.cpp-fold/build_rocm/bin; P=8197
"$R/tools/benchmark_lock.sh" check >/dev/null 2>&1 && { echo "lock held" > "$O/state6.log"; exit 4; }
"$R/tools/benchmark_lock.sh" acquire "fold controls" $$ >/dev/null || exit 4
SP=; trap '[ -n "$SP" ] && kill "$SP" 2>/dev/null; wait; "$R/tools/benchmark_lock.sh" release >/dev/null 2>&1' EXIT
M=/mnt/TG_2TB/AI/Models/gemma4/gemma-4-12b-it-Q4_K_M.gguf
up() { LLAMA_FOLD_UNFOLD_SCORES=1 "$B/llama-server" -m $M -ngl 99 -c 16384 -b 2048 -ub 512 -np 1 --jinja --cache-ram 0 --ctx-checkpoints 0 --host 127.0.0.1 --port $P "${@:2}" > "$O/server6$1.log" 2>&1 & SP=$!
  for i in $(seq 180); do kill -0 $SP 2>/dev/null || { echo "server died" >> "$O/state6.log"; exit 1; }; curl -sf -m 3 http://127.0.0.1:$P/health >/dev/null && return; sleep 2; done; }
go() { "$R/venv_cachyos/bin/python3" "$O/look6.py" http://127.0.0.1:$P "$O/server6$1.log" "$O/rows6_$1_$2.jsonl" "$2" >> "$O/state6.log" 2>&1; echo "$1 $2 rc=$?" >> "$O/state6.log"; }
U="--fold-kv --fold-unfold --fold-unfold-tau 0.35 --fold-unfold-span 24"
up F --fold-kv; go F told; kill $SP; wait $SP 2>/dev/null; SP=; sleep 4
up U $U; go U never; go U rule; echo "ALL_DONE" >> "$O/state6.log"
