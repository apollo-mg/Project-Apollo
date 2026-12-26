#!/usr/bin/env bash
# Deviation 3 on .194 (parts already in memory, host on). Rounded build: logits; then G3, HYG, HYV on the normal build and HYGR on the rounded one. Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/hy41-flash; LOG=$D/state3.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190
B=nemochonk/src/build/bin; BR=nemochonk/src-mmqall/build/bin; M=/dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001-of-00002.gguf; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja --reasoning-format deepseek -ot per_layer_token_embd[.]weight=CPU"
finish(){ stop_srv HY; [ -f $D/KEEP_ON ] && { log "KEEP_ON is set; host stays on"; return; }; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_HY41_FLASH.md)"; intent id=hy41b state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=5h "note=Hy4.1-flash 2-bit, M1 and the rounding test"
trap finish EXIT; start_srv HY $B/llama-server 0,1,2,3 8190 $M $F; wait_srv HY 8190 || { get_log HY $D/raw/server_HY.log; exit 1; }
$PY $R/tools/template_check.py check $U --ref hf:tencent/Hy4.1-flash --json $D/raw/template.json > $D/raw/template.txt 2>&1; t=$(head -1 $D/raw/template.txt | cut -d: -f1); log "G3 template: $t"; case "$t" in SUSPECT|"CANNOT CHECK"|DIFFERS|"") log "ABORT G3: template"; exit 1;; esac
$PY - $U <<'P' >> $LOG 2>&1 || { log "ABORT G3: thinking switch"; exit 1; }
import json, sys, urllib.request
ok = True
for e in ("no_think", "high"):
    b = {"messages": [{"role": "user", "content": "What is the capital of France? One word."}], "max_tokens": 1500, "temperature": 0, "cache_prompt": False, "chat_template_kwargs": {"reasoning_effort": e}}
    m = json.load(urllib.request.urlopen(urllib.request.Request(sys.argv[1] + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=600))["choices"][0]["message"]; c, r = m.get("content") or "", m.get("reasoning_content") or ""
    print(f"   G3 {e}: answer {c[:60]!r}, reasoning {len(r)} characters"); ok &= "paris" in c.lower() and "<think" not in c and "</think" not in c and bool(r) == (e == "high")
sys.exit(not ok)
P
log "GATES_OK, memory $(ssh $S 'nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr "\n" " "')"
meta(){ echo "{\"model\": \"AtomicChat Hy4.1-flash-GSQ-RCO-IQ2_XXS (part 1 sha256 6b1065c9..., part 2 f160130d..., rev ecded50676)\", \"build\": \"llama.cpp 42d85ab2d static sm_60 gcc-13 +sm60-fp32-carveout-b13465 +rmsnorm$1\", \"placement\": \"4x P100 .194, $F\", \"prereg\": \"data/receipts/hy41-flash/PREREG_HY41_FLASH.md\"}"; }
run(){ local a=$1 m=$2; shift 2; ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties --no-think-check "$@" --meta "$m" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; }
OFF=(--max-tokens 1024 --timeout 900 --template-kwargs '{"reasoning_effort": "no_think"}')
run HYG "$(meta "")" "${OFF[@]}"; get_log HY $D/raw/server_HYG.log; stop_srv HY
ssh $S 'until grep -q -E "^MMQALL_(OK|FAIL)" ~/uncloyal/build_mmqall.log; do sleep 10; done; tail -1 ~/uncloyal/build_mmqall.log; grep -q MMQALL_OK ~/uncloyal/build_mmqall.log || exit 0; export GGML_CUDA_ALLREDUCE=internal; cd ~
for v in "rounded " "rounded_ub32 -b 512 -ub 32"; do set -- $v; n=$1; shift; '"$BR"'/llama-perplexity -m '"$M"' -f uncloyal/wiki.test.raw -c 512 --chunks 2 -ctk f16 -ctv f16 -ngl 99 -sm layer -fit off -ot "per_layer_token_embd[.]weight=CPU" --save-all-logits /tmp/hyd/$n "$@" > /tmp/hyd/$n.log 2>&1; echo "$n rc=$? $(grep -oE "\[[12]\][0-9.]+" /tmp/hyd/$n.log | tr "\n" " ")"; done
~/venv/bin/python uncloyal/pairwise_kl.py /tmp/hyd float float_ub32 cards cards_ub32 rounded rounded_ub32 x_attn_cpu cpu cpu_fa_off' >> "$LOG" 2>&1
if ssh $S 'grep -q MMQALL_OK ~/uncloyal/build_mmqall.log'; then start_srv HY $BR/llama-server 0,1,2,3 8190 $M $F; wait_srv HY 8190 || { get_log HY $D/raw/server_HYGR.log; exit 1; }; run HYGR "$(meta " +8-bit activations everywhere (test build)")" "${OFF[@]}"; get_log HY $D/raw/server_HYGR.log; stop_srv HY; else log "rounded build missing, HYGR skipped"; fi; log "OFF_DONE"
start_srv HY $B/llama-server 0,1,2,3 8190 $M $F; wait_srv HY 8190 || exit 1
run HYV "$(meta "")" --max-tokens 16384 --timeout 3600 --thinking --skip-slot --template-kwargs '{"reasoning_effort": "high"}' --sampling '{"temperature": 0.9, "top_p": 1.0, "top_k": 0, "min_p": 0.0}'
get_log HY $D/raw/server_HYV.log; intent id=hy41b state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "hy41 DONE"
