#!/usr/bin/env bash
# PREREG_HY41_FLASH.md on .194. Fetch, gates, HYG, HYV; host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/hy41-flash; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh; U=http://$IP:8190
B=nemochonk/src/build/bin; M=/dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001-of-00002.gguf; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 --jinja --reasoning-format deepseek -ot per_layer_token_embd[.]weight=CPU"
finish(){ stop_srv HY; [ -f $D/KEEP_ON ] && { log "KEEP_ON is set; host stays on"; return; }; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT; timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_HY41_FLASH.md); llama.cpp $(ssh $S 'git -C ~/nemochonk/src rev-parse --short=9 HEAD'), binary $(ssh $S "sha256sum $B/llama-server | cut -c1-12")"
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=hy41 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=5h "note=Tencent Hy4.1-flash 2-bit, M1"
scp -q $D/fetch_hy.sh /mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw $S:uncloyal/; r=$(ssh $S 'bash ~/uncloyal/fetch_hy.sh' 2>&1); log "fetch: $(echo $r)"; [ "$(echo "$r" | tail -1)" = OK ] || { log "ABORT G1"; exit 1; }
ppl(){ ssh $S "cd ~; GGML_CUDA_ALLREDUCE=internal timeout 2400 $B/llama-perplexity -m $M -f uncloyal/wiki.test.raw -c 512 --chunks 2 -ctk f16 -ctv f16 $* 2>&1" > $D/raw/ppl_$T.log; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/ppl_$T.log; grep -oE '\[[12]\][0-9.]+' $D/raw/ppl_$T.log | tr '\n' ' '; }
T=cards; g=$(ppl "-ngl 99 -sm layer -fit off -ot 'per_layer_token_embd[.]weight=CPU'"); log "G2 cards: $g"; T=cpu; c=$(ppl "--device none -t 20"); log "G2 processor: $c"
$PY - "$g" "$c" <<'P' >> $LOG || { log "ABORT G2: the cards and the processor disagree"; exit 1; }
import re, sys
a, b = ([float(x) for x in re.findall(r"\](\d+\.\d+)", s)] for s in sys.argv[1:3]); d = [abs(x / y - 1) for x, y in zip(a, b)]; print("   G2 largest difference", f"{max(d):.3%}" if d else "none read"); sys.exit(not (len(a) == len(b) == 2 and max(d) <= 0.01))
P
start_srv HY $B/llama-server 0,1,2,3 8190 $M $F; wait_srv HY 8190 || { get_log HY $D/raw/server_HY.log; exit 1; }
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
META="{\"model\": \"AtomicChat Hy4.1-flash-GSQ-RCO-IQ2_XXS (part 1 sha256 6b1065c9..., part 2 f160130d..., rev ecded50676)\", \"build\": \"llama.cpp 42d85ab2d static sm_60 gcc-13 +sm60-fp32-carveout-b13465 +rmsnorm\", \"placement\": \"4x P100 .194, $F\", \"prereg\": \"data/receipts/hy41-flash/PREREG_HY41_FLASH.md\"}"
run(){ local a=$1; shift; ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties --no-think-check "$@" --meta "$META" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; }
run HYG --max-tokens 1024 --timeout 900 --template-kwargs '{"reasoning_effort": "no_think"}'
run HYV --max-tokens 16384 --timeout 3600 --thinking --skip-slot --template-kwargs '{"reasoning_effort": "high"}' --sampling '{"temperature": 0.9, "top_p": 1.0, "top_k": 0, "min_p": 0.0}'
get_log HY $D/raw/server_HY.log; intent id=hy41 state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "hy41 DONE"
