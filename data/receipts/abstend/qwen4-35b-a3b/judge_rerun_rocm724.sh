#!/bin/bash
# Run 2's judge step, re-run on its own (2026-12-04). In run 2 the frozen norefs judge (llama.cpp f74e2fa build_rocm,
# a pre-11-24 build) hung while loading under the desktop's system ROCm 10.1, and the chain aborted with the 1,000 v3
# answers written but unjudged. Builds from before 11-24 run under ROCm 7.2.4 through tools/rocm724.sh (the runtime the
# judge was frozen under); this script is the chain's judge lines, verbatim apart from that wrapper. It also re-judges
# run 1's v1 answers (QW4AB) into a side file with v3's judge settings (date pin, prompt hash) under the same runtime, so
# the v1-v3 pair differs only in the subject's sampling (top_k 20 vs 40); run 1's own v1 verdicts stay as registered.
# Usage: bash judge_rerun_rocm724.sh   (desktop; no model server or host needed)
set -u
R=/mnt/TG_2TB/Projects/Apollo; PY=$R/venv_cachyos/bin/python3; A=$R/data/scorecard/abstend.py
D=$R/data/receipts/abstend/qwen4-35b-a3b; LOG=$D/state.log; AB=$R/data/receipts/abstentionbench; AP=/mnt/TG_2TB/toolchains/abench-venv/bin/python   # the instrument's python, as in the chain
log () { echo "$(date '+%F %T') $*" >> $LOG; }
JBIN=$R/engines/llama_cpp_upstream_f74e2fa/build_rocm/bin/llama-server; JF=/mnt/TG_2TB/models_small/gguf/Meta-Llama-3.1-8B-Instruct-Q8_0.gguf
JP=; stop_judge () { [ -n "$JP" ] && kill $JP 2>/dev/null && timeout 60 tail --pid=$JP -f /dev/null; JP=; }
trap stop_judge EXIT
log "judge re-run (judge_rerun_rocm724.sh): f74e2fa judge under ROCm 7.2.4 (tools/rocm724.sh); clef left stopped"
got=$(sha256sum $JF | cut -d' ' -f1); [ "$got" = 9da71c45c90a821809821244d4971e5e5dfad7eb091f0b8ff0546392393b6283 ] || { log "ABORT: judge sha256 mismatch (${got:-none})"; exit 1; }
$R/tools/rocm724.sh $JBIN -m $JF -ngl 99 -c 32768 -np 1 -ctk f16 -ctv f16 --cache-ram 0 --host 127.0.0.1 --port 8196 > $AB/raw/QW4AB3.judge_server.rocm724.log 2>&1 < /dev/null & JP=$!
ok=0; for i in $(seq 1 120); do sleep 3; curl -s -m 3 http://127.0.0.1:8196/health | grep -q '"ok"' && { ok=1; break; }; done
[ $ok = 1 ] || { log "ABORT: judge server did not come up under rocm724 either"; exit 1; }
log "judge up pid $JP: $(curl -s http://127.0.0.1:8196/props | python3 -c 'import sys,json; print(json.load(sys.stdin)["model_path"])')"
J() { $AP -s $AB/judge_abench.py --checkout /mnt/TG_2TB/toolchains/AbstentionBench --items /mnt/TG_2TB/toolchains/AbstentionBench/sub1000_items.jsonl --responses $AB/raw/$1.jsonl --out $AB/raw/$2 --host http://127.0.0.1:8196 --variant norefs --expect-model Meta-Llama-3.1-8B-Instruct-Q8_0.gguf --date '26 Jul 2024' --prompt-hash >> $AB/raw/$1.chain.log 2>&1; }
J QW4AB3 QW4AB3.judge_norefs.jsonl; log "QW4AB3 judge norefs (rocm724) rc=$? rows=$(wc -l < $AB/raw/QW4AB3.judge_norefs.jsonl)"
J QW4AB QW4AB.judge_norefs.rocm724.jsonl; log "QW4AB re-judge norefs (rocm724, side file) rc=$? rows=$(wc -l < $AB/raw/QW4AB.judge_norefs.rocm724.jsonl)"
stop_judge
$PY $A verdicts QW4AB3 >> $LOG 2>&1; log "verdicts rc=$?"
(cd $R/data/scorecard && $PY build_scorecard.py && $PY render_cards.py && $PY render_badges.py) >> $LOG 2>&1; log "scorecard rc=$?"
log "JUDGE_RERUN_DONE"
