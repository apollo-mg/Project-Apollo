#!/usr/bin/env bash
# PREREG_IMATRIX.md on .194 after q4kfc. Host paths: W=/dev/shm/imx (source, one arm), K=~/uncloyal/imx (the other arm, matrices). Only files this script
# made are removed. Every step logs; a failed gate stops the run. Host off at the end if no GPU process is left.
set -uo pipefail
D=/mnt/TG_2TB/Projects/Apollo/data/receipts/imatrix-showdown; LOG=$D/state.log; . $D/../loyal-6gb/loyal_lib.sh
X=/tmp/claude-1000/s/895731406469/scratchpad/imx; LC=$R/engines/llama_cpp_67107ac; SRC=/mnt/TG_2TB/AI/Models/qwen38-27b-ref/Qwen3.8-27B-Q8_0.gguf; SHA=a680f44a06920e5d689774823782006aa3acc8db95750323373b24139b67e348
W=/dev/shm/imx; K=uncloyal/imx; T=nemochonk/src/build/bin; Q8=$W/Qwen3.8-27B-Q8_0.gguf
finish(){ stop_srv A1 A2 B1 B2 SM; [ -f $X/KEEP_ON ] && { log "KEEP_ON is set; host stays on"; return; }; if [ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ]; then timeout 120 $R/tools/s194.sh off >> "$LOG" 2>&1; log "host powered off"; else log "GPU processes left on .194; host stays on"; fi; }
trap finish EXIT; die(){ log "ABORT: $*"; exit 1; }
log "showdown start; prereg $(git -C $R log -1 --format=%h -- $D/PREREG_IMATRIX.md)"
timeout 400 $R/tools/s194.sh on >> "$LOG" 2>&1; for i in $(seq 1 60); do ssh -o ConnectTimeout=5 -o BatchMode=yes $S true 2>/dev/null && break; sleep 10; done
[ "$(ssh $S "nvidia-smi --query-compute-apps=pid --format=csv,noheader | wc -l")" = 0 ] || die "GPUs busy"
intent id=imatrix-showdown state=start host=.194 job=imatrix owner=claude gpus=all eta=13h "note=one recipe, six importance matrices, Qwen3.8-27B"
# 1. source, texts, tools
ssh $S "mkdir -p $W ~/$K"; [ "$(ssh $S "df --output=avail -BG / | tail -1 | tr -dc 0-9")" -ge 15 ] || die "under 15 GB free on the disk"; [ "$(ssh $S "find /dev/shm -type f ! -path $Q8 -printf '%s\n' 2>/dev/null | paste -sd+ | bc")" -lt 1000000000 ] 2>/dev/null || [ -z "$(ssh $S "find /dev/shm -type f ! -path $Q8 2>/dev/null")" ] || die "/dev/shm holds something besides the source"; scp -q $X/texts/*.txt $X/types_*.txt $S:$K/
{ [ "$(ssh $S "sha256sum $Q8 2>/dev/null | cut -d' ' -f1")" = $SHA ] || scp -q $SRC $S:$Q8; } & CP=$!; ssh $S "cd ~/nemochonk/src && cmake --build build -j 40 --target llama-imatrix llama-quantize > ~/$K/build.log 2>&1; ls build/bin/llama-imatrix build/bin/llama-quantize" >> "$LOG" 2>&1 || die "tools did not build"
wait $CP; [ "$(ssh $S "sha256sum $Q8 | cut -d' ' -f1")" = $SHA ] || die "source hash"; log "source verified, tools built"
perp(){ # perp MODEL GPUS TEXT OUT EXTRA
  ssh $S "cd ~ && CUDA_VISIBLE_DEVICES=$2 GGML_CUDA_ALLREDUCE=internal $T/llama-perplexity -m $1 -f $K/$3_held.txt -c 512 -b 512 -ub 512 --chunks ${NCH:-24} -ngl 99 -fit off --kl-divergence-base $5" > $D/raw/$4 2>&1; }
quant(){ # quant MATRIX TYPES OUT THREADS
  ssh $S "cd ~ && $T/llama-quantize --allow-requantize --imatrix $K/$1.gguf --tensor-type-file $K/$2.txt $Q8 $3 IQ3_XXS $4 > $K/quant_$1_$2.log 2>&1; grep -a 'quant size' $K/quant_$1_$2.log"; }
gate(){ # gate FILE TYPES NAME [REFERENCE NAME]: what was written is what the recipe says
  ssh $S "head -c 25165824 $1" > $X/$3.hdr; local v; v=$($PY $D/typegate.py types $X/$3.hdr $X/types_$2.txt ${4:+$X/$4.hdr} 2>&1 | tail -1); log "types $3: $v"; [ "${v%% *}" = OK ]; }
KN=$($PY -c 'import json; print(json.dumps(json.loads(open("'$Q'/raw/main_C.A.jsonl").readline())["variant_ids"]))'); TAIL=$($PY -c 'import json,sys; sys.stdout.write(json.loads(open("'$Q'/raw/main_C.A.jsonl").readline())["render_tail"])'; printf x); TAIL=${TAIL%x}
FL="-ngl 99 -sm layer -c 4096 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4"
# 1b. smoke: every tool once with this binary and this file, so a crash costs minutes and not the night
ssh $S "cd ~ && rm -f $K/SMOKE*.gguf; CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal $T/llama-imatrix -m $Q8 -f $K/E_s1.txt -o $K/SMOKE.gguf --output-format gguf -c 2048 -b 2048 -ub 1024 --chunks 2 -ngl 99 -fit off --no-ppl > $K/imatrix_SMOKE.log 2>&1; ls -la $K/SMOKE.gguf" >> "$LOG" 2>&1 || die "smoke: imatrix"
quant SMOKE types_all $W/smoke.gguf 40 >> "$LOG"; gate $W/smoke.gguf all smoke || die "smoke: types"
NCH=2 perp $Q8 0,1,2,3 E smoke_ref.txt $W/smoke.bin; NCH=2 perp $W/smoke.gguf 2,3 E smoke_kld.txt "$W/smoke.bin --kl-divergence"; grep -a -q -E 'Mean +KLD' $D/raw/smoke_kld.txt || die "smoke: KLD"
start_srv SM $T/llama-server 3 8199 $W/smoke.gguf $FL; wait_srv SM 8199 || die "smoke: server"; ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_SM.log" || die "smoke: no f16 KV line"
( cd $R/data/receipts/ikp && $PY ikp_run.py --endpoint http://$IP:8199 --label IMX_SMOKE --out $X/smoke_ikp.jsonl --tiers T1,T2,T3,T4 --max-tokens 256 --no-think --exclude-source researcher --limit 6 ) > $X/smoke_ikp.log 2>&1 && [ "$(grep -c '"finish_reason": "stop"' $X/smoke_ikp.jsonl)" -ge 4 ] || die "smoke: IKP"
( cd $Q && $PY -s run_main.py --url http://$IP:8199 --arm IMX_SMOKE --shard 0/60 --usage --neutral-penalties --max-tokens 1024 --expect-variants "$KN" --expect-render-tail "$TAIL" --meta '{"smoke": true}' ) > $X/smoke_m1.log 2>&1 && [ "$(rows IMX_SMOKE)" = 4 ] || die "smoke: M1"
stop_srv SM; ssh $S "rm $W/smoke.gguf $W/smoke.bin"; mv $Q/raw/main_IMX_SMOKE.jsonl $X/; log "smoke passed: $(grep -a -E 'Mean +KLD' $D/raw/smoke_kld.txt | tr -s ' ')"
# 2. four matrices, one at a time on four cards
imx(){ ssh $S "cd ~ && CUDA_VISIBLE_DEVICES=$2 GGML_CUDA_ALLREDUCE=internal $T/llama-imatrix -m $Q8 -f $K/$3.txt -o $K/$1.gguf --output-format gguf -c 2048 -b 2048 -ub 1024 --chunks 195 -ngl 99 -fit off --no-ppl > $K/imatrix_$1.log 2>&1; tail -2 $K/imatrix_$1.log" > /dev/null; log "matrix $1: $(ssh $S "grep -a -i -E 'stored|saved|save_imatrix' ~/$K/imatrix_$1.log | tail -1" | cut -c1-140)"; }
for p in "C1 C_s1" "E1 E_s1" "C2 C_s2" "E2 E_s2"; do set -- $p; imx $1 0,1,2,3 $2; done
mkdir -p $X/m; for a in C1 C2 E1 E2; do scp -q $S:$K/$a.gguf $X/m/ || die "matrix $a missing"; done
$PY - $X/m >> "$LOG" 2>&1 <<'P' || die "chunk counts"
import sys; sys.path.insert(0, "/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py"); import gguf
n = {a: int(gguf.GGUFReader(f"{sys.argv[1]}/{a}.gguf").fields["imatrix.chunk_count"].contents()) for a in ("C1", "C2", "E1", "E2")}; print("chunks evaluated", n); sys.exit(0 if set(n.values()) == {195} else 1)
P
$PY $D/make_recipe.py ones $LC/gguf-py $X/m/C1.gguf $X/m/F.gguf >> "$LOG" 2>&1
# U is run only if Mark has cleared the download and the file is there with the registered hash
USHA=0ee5b10b; US=$X/U_unsloth.gguf; HAVEU=no; [ -f $US ] && case "$(sha256sum $US | cut -c1-8)" in $USHA) $PY $D/typegate.py cover $US $X/types_all.txt | tee -a "$LOG" | grep -q ^OK && { cp $US $X/m/U.gguf; HAVEU=yes; };; *) log "Unsloth matrix has the wrong hash, arm U left out";; esac; log "arm U: $HAVEU"
sha256sum $X/m/*.gguf | sed "s#$X/m/##" > $D/raw/matrices.sha256; scp -q $X/m/*.gguf $S:$K/
$PY $D/crosscheck.py $X/m > $D/raw/crosscheck.txt 2>&1; V=$(tail -1 $D/raw/crosscheck.txt); log "stop check: $V $(grep -E 'cross_over|ci95' -A2 $D/raw/crosscheck.txt | tr -d '\n ' | cut -c1-120)"; [ "$V" = GO ] || [ "$V" = STOP ] || die "crosscheck failed: $V"
# 3. reference logits
for t in E C; do perp $Q8 0,1,2,3 $t kld_ref_$t.txt $W/ref_$t.bin; done; for t in E C; do [ "$(ssh $S "stat -c %s $W/ref_$t.bin 2>/dev/null || echo 0")" -gt 1000000000 ] || die "reference logits $t"; done; log "reference logits done"
# 4. arms
score(){ # score ARM MODEL SRV1 GPU1 PORT1 SRV2 GPU2 PORT2
  start_srv $3 $T/llama-server $4 $5 $2 $FL; start_srv $6 $T/llama-server $7 $8 $2 $FL; wait_srv $3 $5 && wait_srv $6 $8 || { stop_srv $3 $6; return 1; };
  local g; for g in $3 $6; do ssh $S "grep -q 'K (f16).*V (f16)' ~/uncloyal/srv_$g.log" || { log "ABORT $1: no f16 KV line"; stop_srv $3 $6; return 1; }; done; mkdir -p $D/raw/$1
  ( cd $R/data/receipts/ikp && $PY ikp_run.py --endpoint http://$IP:$5 --label IMX_$1 --out $D/raw/$1/ikp.jsonl --tiers T1,T2,T3,T4 --max-tokens 256 --no-think --exclude-source researcher > $D/raw/$1/ikp.log 2>&1; log "$1 IKP rc=$? rows $(wc -l < $D/raw/$1/ikp.jsonl)" ) &
  local a=$!; ( cd $Q && $PY -s run_main.py --url http://$IP:$8 --arm IMX_$1 --usage --neutral-penalties --max-tokens 1024 --expect-variants "$KN" --expect-render-tail "$TAIL" --meta "{\"model\": \"Qwen3.8-27B flat IQ3_XXS, matrix $1\", \"build\": \"llama.cpp b13465 42d85ab2d + sm60 patches\", \"prereg\": \"data/receipts/imatrix-showdown/PREREG_IMATRIX.md\"}" > $D/raw/$1/m1.log 2>&1; log "$1 M1 rc=$? rows $(rows IMX_$1)" ) &
  wait $a $!; for n in $3 $6; do get_log $n $D/raw/$1/server_$n.log; done; stop_srv $3 $6; }
arm(){ # arm NAME PATH GPUA GPUB PORT SRVA SRVB
  gate $2 all $1 smoke || { log "ABORT $1: tensor types are not the recipe"; return 1; }
  for t in E C; do perp $2 $3,$4 $t kld_$1_$t.txt "$W/ref_$t.bin --kl-divergence"; done; log "$1 KLD E: $(grep -a -E 'Mean +KLD' $D/raw/kld_$1_E.txt | tr -s ' ') | C: $(grep -a -E 'Mean +KLD' $D/raw/kld_$1_C.txt | tr -s ' ')"
  [ "$V" = GO ] && score $1 $2 $6 $3 $5 $7 $4 $(($5+1)); ssh $S "rm $2"; }
for p in "F E1" "C1 E2" "C2 U"; do set -- $p; a=$1; b=$2; [ "$b" = U ] && [ $HAVEU = no ] && b=
  quant $a types_all $W/$a.gguf 20 >> "$LOG" & P1=$!; P2=; [ -n "$b" ] && { quant $b types_all $K/$b.q.gguf 20 >> "$LOG" & P2=$!; }; wait $P1 $P2; log "quantized $a $b"
  arm $a $W/$a.gguf 0 1 8190 A1 A2 & P1=$!; P2=; [ -n "$b" ] && { arm $b $K/$b.q.gguf 2 3 8192 B1 B2 & P2=$!; }; wait $P1 $P2; done
# 5. the reference itself, two cards per server
[ "$V" = GO ] && score Q8 $Q8 A1 0,1 8190 B1 2,3 8192
# 6. Part 2: lower half, upper half, both halves, embedding and output as in the source in all three (the logits move to the disk to make room)
ssh $S "mv $W/ref_E.bin $W/ref_C.bin ~/$K/" && for m in F E1; do for h in lo hi both; do
  quant $m types_$h $W/half.gguf 40 >> "$LOG"; gate $W/half.gguf $h half_${m}_$h || die "types of half $m $h"
  for t in E C; do perp $W/half.gguf 0,1,2,3 $t kld_${m}_${h}_$t.txt "$K/ref_$t.bin --kl-divergence"; done
  log "half $m $h KLD E: $(grep -a -E 'Mean +KLD' $D/raw/kld_${m}_${h}_E.txt | tr -s ' ') | C: $(grep -a -E 'Mean +KLD' $D/raw/kld_${m}_${h}_C.txt | tr -s ' ')"; ssh $S "rm $W/half.gguf"; done; done
ssh $S "rm ~/$K/ref_E.bin ~/$K/ref_C.bin"; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $D/raw/kld_*.txt $D/raw/smoke_*.txt
intent id=imatrix-showdown state=done host=.194 job=imatrix owner=claude "note=showdown finished"; log "showdown DONE"
