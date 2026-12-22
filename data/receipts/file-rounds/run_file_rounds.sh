#!/usr/bin/env bash
# PREREG_FILE_ROUNDS.md on .194: UD3NEW and UD3XXSR in two lanes, then MG15K5G on all four cards; host off at the end if no GPU process is left.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/file-rounds; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
finish(){ stop_srv UN UO K5; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT
log "file rounds start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_FILE_ROUNDS.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1
for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || { log "ABORT: GPUs busy"; exit 1; }
intent id=file-rounds state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=4h "note=Unsloth UD-IQ3_XXS (new vs August), then buun KFC 5.10, M1"
W=/dev/shm/rounds; K=AI/Models/abstend/Muse-Glimmer-1.5-30B-EXL3-KFC-5.10bpw; ssh $S "mkdir -p $W/new $W/old ~/$K"
NS=c0b7c3038681ed2e3040456c1dd45f9858b6c2290bed172c70388a94874f3eee; OS=0a6129dcbbbe72f423dc67e0e3bbfbbdf3e923981a3637687ebb96a46c59d6be; N=Qwen3.8-27B-UD-IQ3_XXS.gguf
# all three transfers at once: today's Unsloth file, the August file from the NAS copy, buun's folder
ssh $S "~/uncloyal/fetch.sh https://huggingface.co/unsloth/Qwen3.8-27B-GGUF/resolve/4af51b3542f775b0a8e4b310bfb3f17e01c306c9/$N $W/new/$N $NS" & T1=$!
( scp -q /mnt/HDD/apollo-mirror/$N $S:$W/old/$N && ssh $S "sha256sum $W/old/$N | cut -d' ' -f1 > $W/old/$N.ok" ) & T2=$!
scp -q $D/kfc_510_files.txt $S:uncloyal/
ssh $S 'cd ~/AI/Models/abstend/Muse-Glimmer-1.5-30B-EXL3-KFC-5.10bpw; U=https://huggingface.co/spiritbuun/Muse-Glimmer-1.5-30B-EXL3-KFC-5.10bpw/resolve/f3f1f3d8; bad=0
 while read -r f size sha; do if [ "$sha" = - ]; then curl -fsSL --retry 5 -o "$f" "$U/$f" || bad=1; [ "$(stat -c %s "$f")" = "$size" ] || bad=1; else ~/uncloyal/fetch.sh "$U/$f" "$f" "$sha"; [ -f "$f.ok" ] || bad=1; fi; done < ~/uncloyal/kfc_510_files.txt; echo "bad=$bad" > ~/uncloyal/kfc510.done' & T3=$!
wait $T1 $T2
[ "$(ssh $S "cat $W/new/$N.ok")" = $NS ] && [ "$(ssh $S "cat $W/old/$N.ok")" = $OS ] || { log "ABORT: Unsloth hashes"; exit 1; }
log "both UD-IQ3_XXS files verified"
B=buun-0b278/build_sm60/bin/llama-server; F="-ngl 99 -sm layer -c 4096 -ctk f16 -ctv f16 -np 1 -fit off -lv 4"
start_srv UN $B 0,1 8190 $W/new/$N $F; start_srv UO $B 2,3 8191 $W/old/$N $F; wait_srv UN 8190 && wait_srv UO 8191 || exit 1
for n in UN UO; do ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_$n.log" || { log "ABORT $n: no f16 KV line"; exit 1; }; done
g1=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190); g2=$($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8191); log "prompts new $g1 | August $g2"
[ -n "$g1" ] && [ "$g1" = "$g2" ] || { log "ABORT: prompts differ"; exit 1; }
cd $Q; $PY -c 'import json; h=json.loads(open("raw/main_C.A.jsonl").readline()); open("/tmp/rounds_var.json","w").write(json.dumps(h["variant_ids"])); open("/tmp/rounds_tail.txt","w").write(h["render_tail"])'
T=$(cat /tmp/rounds_tail.txt; printf x); T=${T%x}
ud(){ $PY -s run_main.py --url http://$IP:$2 --arm $1 --usage --expect-variants "$(cat /tmp/rounds_var.json)" --expect-render-tail "$T" --meta "{\"arm\": \"$1\", \"model\": \"$N\", \"sha256\": \"$3\", \"commit\": \"0b2789f23\", \"flags\": \"$F\", \"prereg\": \"data/receipts/file-rounds/PREREG_FILE_ROUNDS.md\"}" > $D/raw/run_$1.log 2>&1; log "$1 rc=$? rows=$(rows $1)"; }
ud UD3NEW 8190 $NS & P1=$!; ud UD3XXSR 8191 $OS & P2=$!; wait $P1 $P2
[ "$(rows UD3NEW)" = 240 ] && [ "$(rows UD3XXSR)" = 240 ] || { log "ABORT: a UD arm is incomplete"; exit 1; }
get_log UN $D/raw/server_UD3NEW.log; get_log UO $D/raw/server_UD3XXSR.log; stop_srv UN UO; wait $T3
ssh $S 'cat ~/uncloyal/kfc510.done' | grep -q 'bad=0' || { log "ABORT: KFC 5.10 files"; exit 1; }; log "KFC 5.10 files verified"
start_srv K5 kfc/buun/build60/bin/llama-server 0,1,2,3 8190 $K -ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4; wait_srv K5 8190 || exit 1
[ "$(ssh $S "grep -c 'K (f16).*V (f16)' ~/uncloyal/srv_K5.log")" -ge 2 ] || { log "ABORT K5: KV not f16"; exit 1; }
$PY -s run_main.py --url http://$IP:8190 --arm MG15K5G --usage --neutral-penalties --max-tokens 8192 --timeout 1800 --meta '{"model": "spiritbuun Muse-Glimmer-1.5-30B-EXL3-KFC-5.10bpw (rev f3f1f3d8, sha256-verified)", "build": "buun-llama-cpp 130974ea0 static sm_60 gcc-13", "placement": "-ngl 99 -sm layer -c 20480 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4, disk", "prereg": "data/receipts/file-rounds/PREREG_FILE_ROUNDS.md"}' --thinking --no-think-check --skip-slot --template-kwargs '{"reasoning_effort": "low", "current_date": "2026-12-19"}' > $D/raw/run_MG15K5G.log 2>&1; log "MG15K5G rc=$? rows=$(rows MG15K5G)"
get_log K5 $D/raw/server_MG15K5G.log
intent id=file-rounds state=done host=.194 job=abstend-m1 owner=claude "note=file rounds finished"
log "file rounds DONE"
