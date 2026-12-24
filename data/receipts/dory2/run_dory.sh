#!/bin/bash
# PREREG_DORY2.md on the desktop RX 9070 XT. Stages: gates -> speed -> m1off -> m1on. Usage: run_dory.sh STAGE...   One GPU job at a time; servers stopped by their recorded PID.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/dory2; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3; PORT=8096
E=$R/engines/llama_cpp_c7a20095; NEW=$E/build_rocm/bin; OLD=$E/bin_stock
M=$HOME/models/dory2/NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16.gguf; Q8=$HOME/models/dory2/Dory2.0-4B-Q8_0.gguf; WIKI=/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw
log(){ echo "$(date '+%F %T') $*" >> $H/state.log; }
intent(){ $PY $R/tools/intent.py post id=dory2-1223 host=desktop job=dory2-loops owner=claude-apollo-e1f7 "$@" >> $H/state.log 2>&1 || log "intent post failed"; }
stop(){ log "ABORT: $*"; intent state=abort; exit 1; }
kv(){ echo "dory2.num_loops=int:$1,dory2.recurrent_kv_cache_mode=str:$2"; }
serve(){ # serve BIN MODEL TAG K CACHE FLAGS...
  local b=$1 m=$2 t=$3 k=$4 c=$5 i; shift 5; pgrep -x llama-server > /dev/null && stop "another llama-server is running"
  LD_LIBRARY_PATH=$b $b/llama-server -m $m --override-kv "$(kv $k $c)" -ngl 99 -ctk f16 -ctv f16 --jinja --cache-ram 0 --host 127.0.0.1 --port $PORT "$@" > $H/raw/server_$t.log 2>&1 &
  SP=$!; echo $SP > $H/raw/server.pid
  for i in $(seq 120); do curl -s -m 2 127.0.0.1:$PORT/health | grep -q '"ok"' && { awk '{print $6}' /proc/$SP/maps | sort -u | grep "^$E/" | grep -qv "^$b/" && { kill $SP; stop "$t loaded libraries from the other build"; }
      log "$t up: $(cat /sys/class/drm/card1/device/mem_info_vram_used | awk '{printf "%d MiB card memory in use", $1/1048576}')"; return 0; }
    kill -0 $SP 2>/dev/null || return 1; sleep 1; done; return 1; }
down(){ kill $SP 2>/dev/null; wait $SP 2>/dev/null; sed -i "s#$HOME#~#g" $H/raw/server_$1.log; sleep 2; }
ppl(){ # ppl TAG K CHUNKS EXTRA...  -> prints the running values
  local t=$1 k=$2 n=$3; shift 3; LD_LIBRARY_PATH=$NEW $NEW/llama-perplexity -m $M -f $WIKI -c 512 --chunks $n --override-kv "$(kv $k per_loop)" -ctk f16 -ctv f16 "$@" > $H/raw/ppl_$t.log 2>&1 || return 1
  sed -i "s#$HOME#~#g" $H/raw/ppl_$t.log; grep -oE '\[[0-9]+\][0-9.]+' $H/raw/ppl_$t.log | tr '\n' ' '; }
gates(){
  local a b k
  for a in OLD NEW; do b=${!a}; LD_LIBRARY_PATH=$b $b/test-backend-ops -o GATED_DELTA_NET -b ROCm0 > $H/raw/gdn_$a.txt 2>&1; echo "rc=$?" >> $H/raw/gdn_$a.txt; done
  a=$(grep -oE '[0-9]+/[0-9]+ tests passed' $H/raw/gdn_OLD.txt | head -1); b=$(grep -oE '[0-9]+/[0-9]+ tests passed' $H/raw/gdn_NEW.txt | head -1); log "G1 published: $a | patched: $b"
  $PY - "$a" "$b" <<'P' || stop "G1 failed"
import re, sys
o, n = ([int(x) for x in re.findall(r"\d+", s)] for s in sys.argv[1:3]); sys.exit(0 if n[0] == n[1] and n[1] > o[1] > 0 else 1)
P
  grep -q 'rc=0' $H/raw/gdn_NEW.txt || stop "G1 exit code"
  for k in 1 2 3 4; do echo "$k $(ppl gpu_K$k $k 20 -ngl 99)" >> $H/raw/ppl_gpu.txt || stop "ppl gpu $k"; done
  for k in 2 4; do echo "$k $(ppl cpu_K$k $k 4 --device none -t 8)" >> $H/raw/ppl_cpu.txt || stop "ppl cpu $k"; done
  $PY - $H/raw/ppl_gpu.txt $H/raw/ppl_cpu.txt >> $H/state.log <<'P' || stop "G2 or G3 failed"
import re, sys
L = lambda f: {l.split()[0]: [float(x) for x in re.findall(r"\](\d+\.\d+)", l)] for l in open(f) if l.strip()}
g, c = map(L, sys.argv[1:3]); bad = 0
for k, v in g.items(): print(f"   loops {k}: perplexity {v[-1]:.4f} after {len(v)} chunks"); bad |= len(v) != 20
for k, v in c.items():
    d = [abs(a / b - 1) for a, b in zip(g[k], v)]; print(f"   G2 loops {k}: card {g[k][:4]} processor {v} largest difference {max(d):.4%}"); bad |= len(v) != 4 or max(d) > 0.01
bad |= len(g) != 4 or len({v[-1] for v in g.values()}) != 4; sys.exit(bad)
P
  log "GATES_OK"; }
one(){ serve $1 $2 sp_$3 $4 $5 -c 16384 -np 1 && $PY $H/speed.py http://127.0.0.1:$PORT $3 $H/raw/speed.jsonl >> $H/state.log 2>&1 || log "speed $3 FAILED"; down sp_$3; }
speed(){
  local k; for k in 1 2 3 4; do one $NEW $M bf16_K$k $k per_loop; done
  one $NEW $M bf16_K4_last 4 last_loop; one $OLD $M published_K1 1 per_loop; one $OLD $M published_K4 4 per_loop
  [ -s $Q8 ] || { LD_LIBRARY_PATH=$NEW $NEW/llama-quantize $M $Q8 q8_0 8 > $H/raw/quantize_q8.log 2>&1 || log "quantize FAILED"; sed -i "s#$HOME#~#g" $H/raw/quantize_q8.log; sha256sum $Q8 | cut -c1-64 >> $H/raw/quantize_q8.log; }
  for k in 1 2 3 4; do one $NEW $Q8 q8_K$k $k per_loop; done; log "SPEED_DONE"; }
meta(){ echo "{\"model\": \"$(basename $M)\", \"sha256\": \"9cbc59e3100d768affe4372fb0cc5cbc2ed28c3e19529171aadd254f344ccd17\", \"commit\": \"c7a200958 (llama.cpp PR 32766) + dory2-gdn-rocm.patch, ROCm 10.2\", \"loops\": $1, \"kv_cache_mode\": \"per_loop\", \"flags\": \"$2\", \"host\": \"RX 9070 XT\", \"prereg\": \"dory2/PREREG_DORY2.md\"}"; }
rows(){ echo $(( $(wc -l < $QA/raw/main_$1.jsonl) - 1 )); }
off(){ local a=$1 k=$2 F="-ngl 99 -c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
  serve $NEW $M $a $k per_loop -c 16384 -np 1 || { down $a; stop "$a server failed"; }
  ( cd $QA && $PY run_main.py --url http://127.0.0.1:$PORT --arm $a --max-tokens 1024 --usage --meta "$(meta $k "$F")" > $H/raw/run_$a.log 2>&1 ); log "$a rc=$? rows=$(rows $a)"; down $a; }
m1off(){ grep -q GATES_OK $H/state.log || stop "gates not passed"; local k; for k in 1 2 3 4; do off D2K$k $k; done; off D2K2R 2; log "M1OFF_DONE"; }
on(){ local a=$1 k=$2 i P=() F="-ngl 99 -c 51200 -ctk f16 -ctv f16 -np 3 --kv-unified --jinja --cache-ram 0"
  serve $NEW $M $a $k per_loop -c 51200 -np 3 --kv-unified || { down $a; stop "$a server failed"; }
  for i in 0 1 2; do ( cd $QA && $PY run_main.py --url http://127.0.0.1:$PORT --arm $a.s$i --shard $i/3 --max-tokens 16384 --usage --thinking --timeout 7200 --sampling '{"temperature": 1.0, "top_p": 0.95, "top_k": 0, "min_p": 0.0}' --meta "$(meta $k "$F")" > $H/raw/run_${a}_s$i.log 2>&1 ) & P+=($!); done
  wait ${P[@]}; ( cd $QA && $PY merge_shards.py $a 3 >> $H/raw/run_${a}_merge.log 2>&1 ); log "$a merged rc=$? rows=$(rows $a)"; down $a; }
m1on(){ grep -q GATES_OK $H/state.log || stop "gates not passed"; local k; for k in 2 4 1 3; do on D2K${k}T $k; done; log "M1ON_DONE"; }
intent state=start gpus=0 "note=Dory 2.0 4B loop test on the 9070: $*"
for s in "$@"; do log "stage $s"; $s; done; intent state=done; log "ALL_DONE $*"
