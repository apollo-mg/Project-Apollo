#!/usr/bin/env bash
# PREREG_LOYAL_6GB.md, Loyal arms: kernel gate, then LOY6G (GPU 0), LOY6L (GPU 1) and LOY6V in four shards (GPUs 2, 3, then
# 0 and 1 as they free up), one Loyal server per GPU on .194. The control LOYB runs later from run_loyb.sh.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/loyal-6gb; LOG=$D/state.log; . $D/loyal_lib.sh
BIN=uncloyal/src/build/bin/llama-server; M=AI/Models/abstend/loyal-6gb/loyal-6gb.gguf; SHA=fd6c4ab8bad7bd626b70c14fe139818b2501c54ced96130672afc01aed8ec079
F="-ngl 99 -sm layer -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4"
cleanup(){ stop_srv LG LL LV0 LV1 LV2 LV3; }
trap cleanup EXIT
log "loyal start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_LOYAL_6GB.md)"
[ "$(ssh $S "cat ~/$M.ok")" = $SHA ] || { log "ABORT: loyal-6gb.gguf hash not confirmed"; exit 1; }
# G0: their TQ1_0 kernel on sm_60, CUDA vs CPU reference
ssh $S 'cd ~/uncloyal/src/build/bin && CUDA_VISIBLE_DEVICES=0 ./test-backend-ops test -b CUDA0 -o MUL_MAT -p "type_a=tq1_0"' > $D/raw/test_backend_ops_tq1_0.txt 2>&1
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/test_backend_ops_tq1_0.txt
log "G0: $(grep -a -E 'tests passed' $D/raw/test_backend_ops_tq1_0.txt | tr '\n' ' ') FAIL lines: $(grep -a -c 'FAIL' $D/raw/test_backend_ops_tq1_0.txt)"
np=$(grep -a -c 'type_a=tq1_0.*OK' $D/raw/test_backend_ops_tq1_0.txt); nf=$(grep -a -c 'FAIL' $D/raw/test_backend_ops_tq1_0.txt)
[ "$np" -gt 0 ] && [ "$nf" = 0 ] || { log "ABORT G0: $np OK, $nf FAIL"; exit 1; }
start_srv LG $BIN 0 8190 $M $F -c 4096; start_srv LL $BIN 1 8191 $M $F -c 20480; start_srv LV0 $BIN 2 8192 $M $F -c 20480; start_srv LV1 $BIN 3 8193 $M $F -c 20480
wait_srv LG 8190 && wait_srv LL 8191 && wait_srv LV0 8192 && wait_srv LV1 8193 || exit 1
for n in LG LL LV0 LV1; do ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_$n.log" || { log "ABORT $n: no f16 KV line"; exit 1; }; done
log "prompt gate LG: $($PY $D/../ds41-h2h/prompt_gate.py http://$IP:8190)"
cd $Q
$PY -c 'import json; h=json.loads(open("raw/main_C.A.jsonl").readline()); open("/tmp/loyal_var.json","w").write(json.dumps(h["variant_ids"])); open("/tmp/loyal_tail.txt","w").write(h["render_tail"])'
T=$(cat /tmp/loyal_tail.txt; printf x); T=${T%x}
META='{"model": "LoyalAI/loyal-6gb@5a1e0aad loyal-6gb.gguf (sha256 fd6c4ab8...)", "build": "llama.cpp 1f1e6cb26 + loyal explicit-post patch (sha256 ca5c760c) + sm60-fp32-carveout, sm_60 gcc-13 static", "placement": "one P100, -ngl 99 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0", "prereg": "data/receipts/loyal-6gb/PREREG_LOYAL_6GB.md"}'
VS='{"temperature": 1.0, "top_p": 0.95, "top_k": 20, "min_p": 0, "presence_penalty": 1.5}'
rv(){ $PY -s run_main.py --url http://$IP:$2 --arm LOY6V.s$1 --shard $1/4 --usage --neutral-penalties --max-tokens 16384 --timeout 3600 --thinking --skip-slot --no-think-check --sampling "$VS" --meta "$META" > $D/raw/run_LOY6V.s$1.log 2>&1; log "LOY6V.s$1 rc=$? rows=$(rows LOY6V.s$1)"; }
intent id=loyal-m1 state=start host=.194 job=abstend-m1 owner=claude gpus=all eta=2h "note=Loyal 6GB M1, three modes"
( $PY -s run_main.py --url http://$IP:8190 --arm LOY6G --usage --neutral-penalties --max-tokens 1024 --meta "$META" --expect-variants "$(cat /tmp/loyal_var.json)" --expect-render-tail "$T" > $D/raw/run_LOY6G.log 2>&1; log "LOY6G rc=$? rows=$(rows LOY6G)"
  get_log LG $D/raw/server_LOY6G.log; stop_srv LG; start_srv LV2 $BIN 0 8194 $M $F -c 20480; wait_srv LV2 8194 && rv 2 8194 ) &
( $PY -s run_main.py --url http://$IP:8191 --arm LOY6L --usage --neutral-penalties --max-tokens 4096 --timeout 900 --thinking --skip-slot --template-kwargs '{"reasoning_effort": "low"}' --meta "$META" > $D/raw/run_LOY6L.log 2>&1; log "LOY6L rc=$? rows=$(rows LOY6L)"
  rv 3 8191 ) &
rv 0 8192 & rv 1 8193 &
wait
intent id=loyal-m1 state=done host=.194 job=abstend-m1 owner=claude "note=Loyal arms finished"
log "loyal arms DONE"
