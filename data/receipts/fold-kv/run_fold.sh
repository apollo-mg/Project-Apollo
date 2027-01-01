#!/usr/bin/env bash
# Folding test on the RX 9070 XT. run_fold.sh smoke | run        (rules: PREREG_FOLDED_AWAY.md)
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/fold-kv; B=$HOME/src/llama.cpp-fold/build_rocm/bin; PY=$R/venv_cachyos/bin/python3
M=/mnt/TG_2TB/AI/Models/gemma4/gemma-4-12b-it-Q4_K_M.gguf; P=8197; MODE=${1:?smoke or run}; RAW=$H/raw; LOG=$H/state.log; SP=
[ "$MODE" = smoke ] && { RAW=$H/raw/smoke; LOG=$H/state_smoke.log; }; mkdir -p "$RAW"
say() { echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
down() { [ -n "$SP" ] && kill "$SP" 2>/dev/null && wait "$SP" 2>/dev/null; SP=; }
[ "$MODE" = run ] && [ ! -f "$H/raw/smoke/PASSED" ] && { say "no passed smoke run; refusing"; exit 5; }
for i in $(seq 2900); do systemctl --user is-active -q kvswap || systemctl --user is-active -q kvswap2 || break; sleep 10; done
"$R/tools/benchmark_lock.sh" check >/dev/null 2>&1 && { say "benchmark lock held; refusing"; exit 4; }
"$R/tools/benchmark_lock.sh" acquire "fold-kv $MODE" $$ >/dev/null || { say "could not take the lock"; exit 4; }
trap 'down; "$R/tools/benchmark_lock.sh" release >/dev/null 2>&1' EXIT   # only once the lock is ours
up() { # name, ngl, flags...
  local n=$1 g=$2; shift 2; "$B/llama-server" -m "$M" -ngl "$g" -c 16384 -b 2048 -ub 512 -np 1 --jinja --cache-ram 0 --ctx-checkpoints 0 --host 127.0.0.1 --port $P "$@" > "$RAW/server_$n.log" 2>&1 & SP=$!
  for i in $(seq 180); do kill -0 "$SP" 2>/dev/null || { say "$n server died: $(tail -2 "$RAW/server_$n.log" | tr '\n' ' ' | cut -c1-200)"; SP=; return 1; }; curl -sf -m 3 http://127.0.0.1:$P/health >/dev/null && { say "$n up: $(grep -m1 -oE 'fold-KV base cache.*|non-SWA.*cells[^)]*\)' "$RAW/server_$n.log" | cut -c1-150)"; return 0; }; sleep 1; done; return 1; }
leg() { # name, ngl, tasks, ids-or-all, flags...
  local n=$1 g=$2 t=$3 ids=$4; shift 4; up "$n" "$g" "$@" || return 1; local a=(); [ "$ids" = all ] || a=(--ids "$ids")
  "$PY" "$H/ask.py" http://127.0.0.1:$P "$n" "$t" "$RAW/$n.jsonl" "${a[@]}" 2>&1 | tail -3 >> "$LOG"; say "$n rows $(wc -l < "$RAW/$n.jsonl")"; down; sleep 4; }
say "start $MODE; prereg $(git -C "$R" log -1 --format=%h -- data/receipts/fold-kv/PREREG_FOLDED_AWAY.md); code $(git -C "$HOME/src/llama.cpp-fold" rev-parse --short HEAD); items $(sha256sum "$H/items.json" | cut -c1-16)"
U="--fold-kv --fold-unfold --fold-unfold-tau 0.35 --fold-unfold-span 24"
ask() { local n=$1; shift; "$PY" "$H/ask.py" http://127.0.0.1:$P "$n" "$@" >> "$LOG" 2>&1; }
if [ "$MODE" = smoke ]; then   # throwaway details only; does a chat leak into the next one?
  for n in S F U; do f=; [ $n = F ] && f=--fold-kv; [ $n = U ] && f=$U
    up $n 99 $f || continue; o=$RAW/$n.jsonl
    ask $n told "$o" --ids 100; ask $n never "$o" --ids 100; ask $n told,late "$o" --ids 101,102; ask $n told "$o" --ids 100 --again; ask $n rule,rulerep "$o" --ids 100
    down; sleep 4; say "$n rows $(wc -l < "$o"); refused removals $(grep -c 'rejecting seq_rm' "$RAW/server_$n.log"), other trouble $(grep -ciE 'failed|abort|DISAGREES|truncat' "$RAW/server_$n.log")"; done
  export HIP_VISIBLE_DEVICES=-1; up C 0 --fold-kv && { ask C told,late "$RAW/C.jsonl" --ids 100,101; down; say "C devices named in its log: $(grep -ciE 'ROCm|HIP[0-9]|Radeon' "$RAW/server_C.log")"; }
else
  leg S 99 told,hint,never,late,rule,rulerep all
  leg F 99 told,hint,never,late,rule,rulerep all --fold-kv
  leg U 99 told,hint,never,rule all $U
  leg D 99 told all --fold-kv --fold-unfold
  export HIP_VISIBLE_DEVICES=-1; leg C 0 told 0,9,18 --fold-kv        # the same folding on the processor: his method, or this card's driver?
fi
say "ALL_DONE $MODE"
