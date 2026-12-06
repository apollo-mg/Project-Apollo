#!/bin/bash
# PREREG_BUUN_QWEN4.md on .73: mainline 59b716523 (+carve-out) vs buun 1c4829360, Unsloth UD-IQ4_XS. KLD legs (base = mainline f16
# -ub 512), then M1 thinking off greedy. Expects .73 taken (proxy stopped, busy lock, daily server stopped); restore73_q4eng.sh
# gives it back (also this unit's ExecStopPost). Each server/perplexity run is a fresh process.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/qwen4-engines; QA=$R/data/receipts/quant-abstention; PY=$R/venv_cachyos/bin/python3
S=$H/raw/state.log; log() { echo "$(date '+%F %T') $*" >> $S; }
HOST=mark@10.0.0.73; rx() { ssh -o BatchMode=yes -o ConnectTimeout=10 $HOST "$1"; }
BUSY=/tmp/apollo-busy.qwen4eng; W='~/q4eng'; D=/mnt/models/q4eng; PORT=8190; TPORT=18190
MODEL=/mnt/models/qwen4-35b-a3b-ud-iq4xs/UD-IQ4_XS/Qwen4-35B-A3B-UD-IQ4_XS-00001-of-00002.gguf
MB="$W/llama.cpp-59b71652/build_sm60/bin"; BB="$W/buun-1c48293/build_sm60/bin"
ENV="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; G="-ngl 99 -sm layer -fit off"
WIKI='~/wikitext-2-raw/wiki.test.raw'; BASE=$D/kld_base_q4_ud_iq4xs.bin
$R/tools/benchmark_lock.sh acquire "buun qwen4 validation on .73" $$ > /dev/null
systemctl --user is-active -q apollo-wake-proxy && { log "ABORT: wake proxy is running (.73 not taken)"; exit 1; }
rx "test -s $BUSY && kill -0 \$(cat $BUSY)" || { log "ABORT: no busy lock on .73"; exit 1; }
rx 'pgrep -x llama-server > /dev/null' && { log "ABORT: a llama-server runs on .73"; exit 1; }
rx "mkdir -p $D; test -x $MB/llama-perplexity && test -x $BB/llama-perplexity && test -s $MODEL" || { log "ABORT: builds or model missing"; exit 1; }
log "chain start; clocks $(rx "nvidia-smi --query-gpu=clocks.sm,clocks.max.sm,power.limit --format=csv,noheader | tr '\n' ' '")"

kld() {  # kld TAG BIN EXTRA_ENV FLAGS   (TAG MBASE writes the base)
  local T=$1 BIN=$2 E="$3" F="$4" MODE
  [ "$T" = MBASE ] && MODE="-f $WIKI --kl-divergence-base $BASE" || MODE="--kl-divergence-base $BASE --kl-divergence"
  rx "test -s $D/kld_$T.log && grep -q -E 'Mean    KLD|Final estimate' $D/kld_$T.log" && { log "$T already done"; return 0; }
  rx "$ENV $E timeout 5400 $BIN/llama-perplexity -m $MODEL $MODE -c 512 --chunks 10 $G $F > $D/kld_$T.log 2>&1"; local rc=$?
  log "$T rc=$rc $(rx "grep -E 'Final estimate|Mean    KLD|Same top p|llama_kv_cache|type_k|type_v|K \(|V \(' $D/kld_$T.log | head -6 | tr '\n' ' '" | cut -c1-400)"
}
kld MBASE "$MB" "" "-ctk f16 -ctv f16"
rx "test -s $BASE" || { log "ABORT: no KLD base"; exit 1; }
kld MUB1 "$MB" "" "-ctk f16 -ctv f16 -ub 1 -b 1"
kld BF16 "$BB" "" "-ctk f16 -ctv f16"
kld BT8 "$BB" "" "-ctk turbo8 -ctv turbo8"
kld BT4 "$BB" "" "-ctk turbo4 -ctv turbo4"
kld BT3 "$BB" "" "-ctk turbo3_tcq -ctv turbo3_tcq"
kld BVF "$BB" "VBR_FREEZE=1 VBR_TRACE=1 VBR_BUDGET_MIB=1" "-ctk vbr -ctv vbr --vbr-floor t2"
kld BVC "$BB" "VBR_FREEZE=1 VBR_TRACE=1 VBR_BUDGET_MIB=8192" "-ctk vbr -ctv vbr --vbr-floor t2"
G_SAVE=$G; G="-ngl 99 -sm tensor -fit off"   # Amendment 1
kld BTS "$BB" "" "-ctk f16 -ctv f16"
kld MTS "$MB" "" "-ctk f16 -ctv f16"
G=$G_SAVE

m1() {  # m1 ARM BIN EXTRA_ENV KV_FLAGS LABEL
  local A=$1 BIN=$2 E="$3" KV="$4"
  [ -s $QA/raw/main_$A.jsonl ] && [ $(( $(wc -l < $QA/raw/main_$A.jsonl) - 1 )) -ge 240 ] && { log "$A already complete"; return 0; }
  rx "$ENV $E setsid nohup $BIN/llama-server -m $MODEL $G -c 20480 $KV -np 1 --cache-ram 0 --jinja --host 127.0.0.1 --port $PORT > $D/server_$A.log 2>&1 < /dev/null & echo \$! > $D/server.pid"
  ssh -o BatchMode=yes -N -L $TPORT:127.0.0.1:$PORT $HOST & local TUN=$!
  local ok=0; for i in $(seq 180); do curl -s -m 3 127.0.0.1:$TPORT/health | grep -q ok && { ok=1; break; }; rx "kill -0 \$(cat $D/server.pid) 2>/dev/null" || break; sleep 5; done   # 12-06: stop waiting once the server has died
  log "$A server healthy=$ok kv: $(rx "grep -o -E 'type_k = [a-z0-9_]+|type_v = [a-z0-9_]+|K \([a-z0-9_]+\)|V \([a-z0-9_]+\)|VBR[^,]{0,60}' $D/server_$A.log | sort -u | head -4 | tr '\n' ' '")"
  if [ $ok = 1 ]; then
    ( cd $QA && $PY run_main.py --url http://127.0.0.1:$TPORT --arm $A --max-tokens 1024 --timeout 900 --usage \
        --meta "{\"model\": \"unsloth/Qwen4-35B-A3B-GGUF@85a51187 UD-IQ4_XS\", \"engine\": \"$5\", \"flags\": \"$G -c 20480 $KV $E\", \"host\": \".73 2x P100\", \"prereg\": \"qwen4-engines/PREREG_BUUN_QWEN4.md\"}" ) > $H/raw/run_$A.log 2>&1
    log "$A rc=$? rows=$(( $(wc -l < $QA/raw/main_$A.jsonl) - 1 ))"
  fi
  rx "kill \$(cat $D/server.pid) 2>/dev/null"; kill $TUN 2>/dev/null; wait $TUN 2>/dev/null
  for i in $(seq 30); do rx "ss -ltn | grep -q ':$PORT '" || break; sleep 2; done
}
m1 QBM "$MB" "" "-ctk f16 -ctv f16" "mainline 59b716523 + sm60 carve-out"
m1 QBMR "$MB" "" "-ctk f16 -ctv f16" "mainline 59b716523 + sm60 carve-out (replay after restart)"
m1 QBB "$BB" "" "-ctk f16 -ctv f16" "buun 1c4829360"
m1 QBT3 "$BB" "" "-ctk turbo3_tcq -ctv turbo3_tcq" "buun 1c4829360"
m1 QBV "$BB" "VBR_FREEZE=1 VBR_TRACE=1 VBR_BUDGET_MIB=1" "-ctk vbr -ctv vbr --vbr-floor t2" "buun 1c4829360"
G="-ngl 99 -sm tensor -fit off"; m1 QBTS "$BB" "" "-ctk f16 -ctv f16" "buun 1c4829360, -sm tensor"; G=$G_SAVE   # Amendment 1
for f in kld_MBASE kld_MUB1 kld_BF16 kld_BT8 kld_BT4 kld_BT3 kld_BVF kld_BVC kld_BTS kld_MTS server_QBM server_QBMR server_QBB server_QBT3 server_QBV server_QBTS; do
  scp -q $HOST:$D/$f.log $H/raw/ 2>/dev/null; done
sed -i -E 's#/home/[a-z_][a-z0-9_-]*#~#g' $H/raw/kld_*.log $H/raw/server_*.log 2>/dev/null
log CHAIN_DONE
$H/restore73_q4eng.sh
