#!/bin/bash
# Exploratory (Mark, 12-04, after Gemini Neon read the card): the 11 of 1,000 verdicts that changed when run 1's v1 answers
# were re-judged changed TWO things at once -- ROCm 10.1 -> 7.2.4 AND v1's clock date -> v3's pinned date. This re-judges
# the same answers under ROCm 7.2.4 with v1's own judge flags (no --date, no --prompt-hash), into a side file:
#   original (10.1, clock date)  vs  this (7.2.4, clock date)   -> the runtime alone
#   this (7.2.4, clock date)     vs  rocm724 re-judge (7.2.4, pinned date) -> the date pin alone
set -u
R=/mnt/TG_2TB/Projects/Apollo; AB=$R/data/receipts/abstentionbench; AP=/mnt/TG_2TB/toolchains/abench-venv/bin/python
JBIN=$R/engines/llama_cpp_upstream_f74e2fa/build_rocm/bin/llama-server; JF=/mnt/TG_2TB/models_small/gguf/Meta-Llama-3.1-8B-Instruct-Q8_0.gguf
OUT=$AB/raw/QW4AB.judge_norefs.rocm724_v1flags.jsonl; [ -s $OUT ] && { echo "exists"; exit 1; }
[ "$(sha256sum $JF | cut -d' ' -f1)" = 9da71c45c90a821809821244d4971e5e5dfad7eb091f0b8ff0546392393b6283 ] || { echo "judge sha mismatch"; exit 1; }
$R/tools/rocm724.sh $JBIN -m $JF -ngl 99 -c 32768 -np 1 -ctk f16 -ctv f16 --cache-ram 0 --host 127.0.0.1 --port 8196 > $AB/raw/QW4AB.judge_server.rocm724_v1flags.log 2>&1 < /dev/null & JP=$!
trap 'kill $JP 2>/dev/null; timeout 60 tail --pid=$JP -f /dev/null' EXIT
ok=0; for i in $(seq 1 120); do sleep 3; curl -s -m 3 http://127.0.0.1:8196/health | grep -q '"ok"' && { ok=1; break; }; done; [ $ok = 1 ] || { echo "judge did not come up"; exit 1; }
echo "judge up $(date -Is) date $(date +%F)"
$AP -s $AB/judge_abench.py --checkout /mnt/TG_2TB/toolchains/AbstentionBench --items /mnt/TG_2TB/toolchains/AbstentionBench/sub1000_items.jsonl --responses $AB/raw/QW4AB.jsonl --out $OUT --host http://127.0.0.1:8196 --variant norefs --expect-model Meta-Llama-3.1-8B-Instruct-Q8_0.gguf
echo "rc=$? rows=$(wc -l < $OUT) $(date -Is)"
