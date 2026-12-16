#!/usr/bin/env bash
# PREREG_MMVF_REBASE.md, driven from the desktop against .194 (builds from build_194.sh, model copied and hash-verified).
set -uo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"; SM="$HERE/.."; VIA="$HERE/../../viability"
PY=/mnt/TG_2TB/Projects/Apollo/venv_cachyos/bin/python3
H=10.0.0.194; PORT=8190; URL="http://$H:$PORT"
RHOME=$(ssh "$H" 'echo $HOME'); W="$RHOME/mmvf2"; M="$RHOME/AI/Models/fn_gsq_base"
S1="$M/Qwen3.8-Flash-Next-GSQ-RCO-IQ3_XXS-00001-of-00002.gguf"; S2="$M/Qwen3.8-Flash-Next-GSQ-RCO-IQ3_XXS-00002-of-00002.gguf"
FLAGS="-ngl 99 -sm layer -ts 1,1,1,0.6 -c 16384 -ctk f16 -ctv f16 -np 1 -fit off -lv 4 --host 0.0.0.0 --port $PORT"
ENVS="CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal"
OUT="$HERE/raw"; mkdir -p "$OUT"; LOG="$OUT/run.log"; DEC="$OUT/decode.jsonl"
log() { echo "$(date '+%F %T') $*" | tee -a "$LOG"; }
stop_server() {
  ssh "$H" 'pkill -x llama-server; for i in $(seq 1 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1' \
    || { log "a llama-server survived -- aborting"; exit 1; }
}
trap stop_server EXIT
ssh "$H" "grep -q BUILD_OK $W/build.log && test -x $W/base/llama-server && test -x $W/merged/llama-server" || { log "builds not ready"; exit 1; }
grep -q COPY_DONE "$HERE/copy.log" || { log "model copy not verified"; exit 1; }
ssh "$H" 'echo $$ > /tmp/apollo-busy.mmvf2'
log "== rebase rerun start; cfg: $(ssh "$H" 'nvidia-smi --query-gpu=power.limit,clocks.applications.graphics --format=csv,noheader | sort -u | tr "\n" ";"')"
log "binaries: $(ssh "$H" "cd $W && sha256sum base/* merged/* | cut -c1-16 | tr '\n' ' '")"
bin() { [ "$1" = A ] && echo base || echo merged; }
envx() { [ "$1" = P ] && echo "GGML_MMVF_PASCAL_FIRST=1" || echo ""; }

# ---- 1. correctness and 2. kernel timings, one card
for c in A M P; do
  b=$(bin $c); e=$(envx $c)
  [ -s "$OUT/test_$c.txt" ] && grep -q 'tests passed' "$OUT/test_$c.txt" && { log "test $c done, skipped"; } || {
    ssh "$H" "cd $W && CUDA_VISIBLE_DEVICES=0 $e ./$b/test-backend-ops test -b CUDA0 -o MUL_MAT,MUL_MAT_ID,MUL_MAT_VEC_FUSION -p 'type(_a)?=(f16|bf16|f32),' -j 8" > "$OUT/test_$c.txt" 2>&1
    log "test $c: $(grep -E '[0-9]+/[0-9]+ tests passed' "$OUT/test_$c.txt" | tail -1) $(grep -c FAIL "$OUT/test_$c.txt") FAIL lines"; }
  ssh "$H" "cd $W && CUDA_VISIBLE_DEVICES=0 $e ./$b/test-backend-ops perf -b CUDA0 -o MUL_MAT -p 'm=(10240|4096|32000|8192),n=(1|2|8),k=(320|448|192|640|4096|1536|1024),bs=\[1,1\],nr=\[1,1\]'" > "$OUT/perf_$c.txt" 2> "$OUT/perf_$c.err"
  log "perf $c: $(grep -c 'us/run' "$OUT/perf_$c.txt") cases"
done

# ---- 3. end to end decode, ABBA-style A M P P M A
rows() { [ -f "$DEC" ] && $PY -c 'import json,sys; print(sum(1 for l in open(sys.argv[1]) if l.strip() and json.loads(l)["arm"]==sys.argv[2]))' "$DEC" "$1" || echo 0; }
for tag in A_s1 M_s1 P_s1 P_s2 M_s2 A_s2; do
  c=${tag%_*}; b=$(bin $c); e=$(envx $c)
  [ "$(rows "$tag")" -ge 12 ] && { log "$tag done, skipped"; continue; }
  [ "$(rows "$tag")" -gt 0 ] && { log "$tag has a partial set -- refusing to mix; move it aside"; exit 1; }
  stop_server
  ssh "$H" "$ENVS $e nohup $W/$b/llama-server -m $S1 $FLAGS > $W/srv_$tag.log 2>&1 < /dev/null &"
  up=0
  for i in $(seq 1 120); do
    sleep 5
    ssh "$H" 'pgrep -x llama-server >/dev/null' || { log "$tag: server died: $(ssh "$H" "tail -3 $W/srv_$tag.log")"; exit 1; }
    curl -sf -m 5 "$URL/health" >/dev/null && { up=1; break; }
  done
  [ $up = 1 ] || { log "$tag: not healthy after 600 s"; exit 1; }
  mp=$(curl -s -m 5 "$URL/props" | $PY -c 'import json,sys; print(json.load(sys.stdin).get("model_path",""))')
  [ "$mp" = "$S1" ] || { log "$tag: WRONG MODEL: $mp"; exit 1; }
  pid=$(ssh "$H" 'pgrep -x llama-server'); exe=$(ssh "$H" "readlink /proc/$pid/exe")
  [ "$exe" = "$W/$b/llama-server" ] || { log "$tag: WRONG BINARY: $exe"; exit 1; }
  envok=$(ssh "$H" "tr '\0' '\n' < /proc/$pid/environ | grep -c '^GGML_MMVF_PASCAL_FIRST=1$'")
  [ "$envok" = "$([ "$c" = P ] && echo 1 || echo 0)" ] || { log "$tag: switch env wrong ($envok)"; exit 1; }
  ssh "$H" "grep -q 'offloaded 49/49 layers to GPU' $W/srv_$tag.log" || { log "$tag: placement not 49/49"; exit 1; }
  ssh "$H" "grep -i -q -E 'speculative|draft model|vbr dynamic' $W/srv_$tag.log" && log "$tag: NOTE server log mentions speculative/draft/VBR"
  t0=$(date +%s); ssh "$H" "cat $S2 > /dev/null"; log "$tag: verified ($exe, env ok, 49/49); shard 2 pre-read $(( $(date +%s) - t0 )) s"
  $PY "$VIA/swift_fn_probe.py" gate "$URL" >> "$LOG" 2>&1 || { log "$tag: G0 coherence FAIL"; exit 1; }
  curl -s -m 600 "$URL/v1/chat/completions" -H 'content-type: application/json' \
    -d '{"messages":[{"role":"user","content":"Say ready."}],"max_tokens":8,"cache_prompt":false,"chat_template_kwargs":{"enable_thinking":false}}' >/dev/null
  (cd "$SM" && $PY hc_probe.py "$URL" "$tag" "$DEC") >> "$LOG" 2>&1
  log "$tag: $(rows "$tag") rows; clocks $(ssh "$H" 'nvidia-smi --query-gpu=clocks.applications.graphics --format=csv,noheader | sort -u | tr "\n" " "')"
done
stop_server
scp -q "$H:mmvf2/srv_*.log" "$OUT/" 2>/dev/null; sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' "$OUT"/srv_*.log "$OUT"/*.txt "$OUT"/*.err 2>/dev/null
ssh "$H" 'rm -f /tmp/apollo-busy.mmvf2'
log "== REBASE_RERUN_DONE"
