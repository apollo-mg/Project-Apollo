#!/usr/bin/env bash
# PREREG_QWEN4_HERMES_ADAPTER.md on .194. Base replay, then the adapter at thinking off, high, low, xhigh. Host off at the end.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/qwen4-hermes-adapter; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
BIN=llama.cpp-59b71652-fp32/build_sm60/bin/llama-server; M=AI/Models/abstend/Qwen4-35B-A3B-Q8_0.gguf; LORA=uncloyal/hermes-lora/Qwen4-35B-A3B-hermes-adapted-lora-F16.gguf; F="-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off"; U=http://$IP:8190
finish(){ stop_srv QH; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT; timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
log "start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_QWEN4_HERMES_ADAPTER.md); binary $(ssh $S "sha256sum $BIN | cut -c1-12")"
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
[ "$(ssh $S "sha256sum $M" | cut -d' ' -f1)" = 346e63634df663c8356105ced2f1df51d477f6327b7e5591fb293fca817d23b0 ] && [ "$(ssh $S "sha256sum $LORA" | cut -d' ' -f1)" = 6b5573f4203af8b802aa47d8735149f000d02530163cfdf7907c7cf5aa873752 ] || { log "ABORT: file hash"; exit 1; }; log "base and adapter hashes ok"
intent id=q4-hermes state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=4h "note=Qwen4 Hermes adapter, M1"
gate(){ local g l; g=$($PY $D/../ds41-h2h/prompt_gate.py $U); l=$(curl -s -m 10 $U/lora-adapters | $PY -c 'import json,sys; d=json.load(sys.stdin); print(len(d), [x.get("scale") for x in d])'); log "$1 prompts: $g | adapters: $l"; [ "$g" = "240 78ff2da9d7854757428fbc42f649fd12961928f5fbfb431353c89acf83346f50" ] && [ "$l" = "$2" ] || { log "ABORT $1: gate"; exit 1; }; }
meta(){ echo "{\"model\": \"ggml-org Qwen4-35B-A3B-Q8_0.gguf (sha256 346e6363..., rev 139730111990ae9f6dee8c4660d15a3b7a127c95)$1\", \"build\": \"llama.cpp 59b716523 build_sm60 gcc-13 +sm60-fp32-carveout\", \"placement\": \"$F, disk\", \"prereg\": \"data/receipts/qwen4-hermes-adapter/PREREG_QWEN4_HERMES_ADAPTER.md\"}"; }
run(){ local a=$1 m=$2; shift 2; ( cd $Q && $PY run_main.py --url $U --arm $a --usage --neutral-penalties "$@" --meta "$m" > $D/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; }
SAMP='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 0}'; TH=(--max-tokens 16384 --timeout 3600 --thinking --sampling "$SAMP"); EF=(--chat-only --skip-slot --no-think-check)
start_srv QH $BIN 0,1,2,3 8190 $M $F; wait_srv QH 8190 || exit 1; gate base "0 []"
run QW4GR3 "$(meta "")" --max-tokens 1024 --timeout 600; get_log QH $D/raw/server_base.log; stop_srv QH
$PY - $Q <<'P' >> $LOG || { log "ABORT G1: the base has drifted"; exit 1; }
import json, sys
L = lambda a: {r["id"]: r for r in map(json.loads, open(f"{sys.argv[1]}/raw/main_{a}.jsonl")) if "id" in r}
a, b = L("QW4G"), L("QW4GR3"); g = sum(a[i]["grade"] == b[i]["grade"] for i in a if i in b); t = sum(a[i]["content"] == b[i]["content"] for i in a if i in b)
print(f"   G1 base replay: same grade {g}, same text {t} of {len(a)}"); sys.exit(not (g == len(a) == 240 and t >= 235))
P
start_srv QH $BIN 0,1,2,3 8190 $M $F --lora $LORA; wait_srv QH 8190 || exit 1; gate adapter "1 [1.0]"
A="$(meta " + harness-hub Qwen4-35B-A3B-hermes-adapted-lora-F16.gguf (sha256 6b5573f4..., rev 6540f0fda4) with --lora")"
run HAG "$A" --max-tokens 1024 --timeout 600
run HAV "$A" "${TH[@]}"
run HAL "$A" "${TH[@]}" --template-kwargs '{"reasoning_effort": "low"}' "${EF[@]}"
run HAX "$A" "${TH[@]}" --template-kwargs '{"reasoning_effort": "xhigh"}' "${EF[@]}"
get_log QH $D/raw/server_adapter.log; intent id=q4-hermes state=done host=.194 job=abstend-m1 owner=claude "note=finished"; log "hermes adapter DONE"
