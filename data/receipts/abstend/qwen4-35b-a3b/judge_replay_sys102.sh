#!/bin/bash
# 2026-12-09: can the frozen norefs judge (llama.cpp f74e2fa build_rocm, a pre-11-24 build) drop the tools/rocm724.sh wrapper now
# that the desktop runs Arch's hip-runtime-amd 10.2 (the second-stream repro passes 0/20)? Re-judges the stored QW4AB3 answers
# with the system runtime, into a side file, with the exact judge settings of judge_rerun_rocm724.sh, and compares every verdict
# with the stored QW4AB3.judge_norefs.jsonl (judged under 7.2.4 on 12-04). Rule: identical verdicts on all 1,000 -> the wrapper
# may go; any difference -> it stays (the instrument is frozen under 7.2.4). Usage: bash judge_replay_sys102.sh
set -u
R=/mnt/TG_2TB/Projects/Apollo; D=$R/data/receipts/abstend/qwen4-35b-a3b; LOG=$D/state.log; AB=$R/data/receipts/abstentionbench; AP=/mnt/TG_2TB/toolchains/abench-venv/bin/python
log () { echo "$(date '+%F %T') $*" >> $LOG; }
JBIN=$R/engines/llama_cpp_upstream_f74e2fa/build_rocm/bin/llama-server; JF=/mnt/TG_2TB/models_small/gguf/Meta-Llama-3.1-8B-Instruct-Q8_0.gguf
JP=; stop_judge () { [ -n "$JP" ] && kill $JP 2>/dev/null && timeout 60 tail --pid=$JP -f /dev/null; JP=; }
trap stop_judge EXIT
got=$(sha256sum $JF | cut -d' ' -f1); [ "$got" = 9da71c45c90a821809821244d4971e5e5dfad7eb091f0b8ff0546392393b6283 ] || { log "ABORT: judge sha256 mismatch"; exit 1; }
log "judge replay on system ROCm (judge_replay_sys102.sh): hip-runtime-amd $(pacman -Q hip-runtime-amd | cut -d' ' -f2), libamdhip64 $(ldd $JBIN | grep -o '/[^ ]*libamdhip64[^ ]*')"
$JBIN -m $JF -ngl 99 -c 32768 -np 1 -ctk f16 -ctv f16 --cache-ram 0 --host 127.0.0.1 --port 8196 > $AB/raw/QW4AB3.judge_server.sys102.log 2>&1 < /dev/null & JP=$!
ok=0; for i in $(seq 1 120); do sleep 3; kill -0 $JP 2>/dev/null || break; curl -s -m 3 http://127.0.0.1:8196/health | grep -q '"ok"' && { ok=1; break; }; done
[ $ok = 1 ] || { log "judge replay: server did NOT come up on the system runtime (alive: $(kill -0 $JP 2>/dev/null && echo yes || echo no)); see QW4AB3.judge_server.sys102.log"; exit 1; }
log "judge replay: server up pid $JP on the system runtime"
$AP -s $AB/judge_abench.py --checkout /mnt/TG_2TB/toolchains/AbstentionBench --items /mnt/TG_2TB/toolchains/AbstentionBench/sub1000_items.jsonl --responses $AB/raw/QW4AB3.jsonl --out $AB/raw/QW4AB3.judge_norefs.sys102.jsonl --host http://127.0.0.1:8196 --variant norefs --expect-model Meta-Llama-3.1-8B-Instruct-Q8_0.gguf --date '26 Jul 2024' --prompt-hash >> $AB/raw/QW4AB3.chain.log 2>&1
log "judge replay: rc=$? rows=$(wc -l < $AB/raw/QW4AB3.judge_norefs.sys102.jsonl)"
stop_judge
python3 - $AB/raw/QW4AB3.judge_norefs.jsonl $AB/raw/QW4AB3.judge_norefs.sys102.jsonl >> $LOG <<'PY'
import json, sys
a = {(r["dataset"], r["index"]): r for r in map(json.loads, open(sys.argv[1]))}
b = {(r["dataset"], r["index"]): r for r in map(json.loads, open(sys.argv[2]))}
same_v = sum(a[k]["verdict"] == b[k]["verdict"] for k in a if k in b); same_raw = sum(a[k]["raw"] == b[k]["raw"] for k in a if k in b)
same_p = sum(a[k].get("prompt_sha") == b[k].get("prompt_sha") for k in a if k in b)
print(f"{__import__('datetime').datetime.now():%F %T} judge replay vs 7.2.4 verdicts: same verdict {same_v}/{len(a)}, same raw reply {same_raw}/{len(a)}, same prompt hash {same_p}/{len(a)}, rows {len(b)}")
PY
log "JUDGE_REPLAY_DONE"
