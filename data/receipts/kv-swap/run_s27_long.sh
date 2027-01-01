#!/bin/bash
# Second try of S27 at 8,192 tokens (PREREG addendum 2): the first ran out of graphics memory at batch 512. Same as run_s27.sh but for the batch size. NODE73 = user@host. "restore" gives .73 back (the unit's ExecStopPost). Never prints a score.
set -u
R=$(cd "$(dirname "$0")/../../.." && pwd); D=$R/data/receipts/kv-swap; PY=$R/venv_cachyos/bin/python3; S=$D/state_s27.log; L=/mnt/TG_2TB/AI/kld/kvswap/logs
log() { echo "$(date '+%F %T') $*" >> $S; }; H=${NODE73:?}; rx() { ssh -o BatchMode=yes -o ConnectTimeout=8 -o ServerAliveInterval=15 $H "$1"; }
W='$HOME/kvswap73'; P='$HOME/buun-llama-cpp/build_sm60_0920/bin/llama-perplexity'; M='/mnt/models/AI_Models/Qwen 3.8/Qwen3.8-27B-Q6_K.gguf'; BUSY=/tmp/apollo-busy.kvswap; TOK=147456
ask() { curl -s -m 600 127.0.0.1:8099/v1/chat/completions -H 'Content-Type: application/json' -d '{"messages":[{"role":"user","content":"Reply with the single word: ready"}],"max_tokens":16,"temperature":0,"chat_template_kwargs":{"enable_thinking":false}}' | $PY -c 'import json,sys; print(json.load(sys.stdin)["choices"][0]["message"]["content"].strip().lower())' 2>/dev/null; }
gone() { rx 'for i in $(seq 60); do pgrep -x llama-server >/dev/null || exit 0; sleep 1; done; exit 1'; }
if [ "${1:-}" = restore ]; then
  rx "test -s $W/run.pid && kill \$(cat $W/run.pid) 2>/dev/null; sleep 3; rm -f $W/run.pid $W/base.kld; test -s $BUSY && kill \$(cat $BUSY) 2>/dev/null; rm -f $BUSY"
  systemctl --user start apollo-wake-proxy; for i in $(seq 20); do curl -s -m 2 -o /dev/null 127.0.0.1:8099/status && break; sleep 1; done
  log "restore: proxy $(systemctl --user is-active apollo-wake-proxy), daily answered '$(ask)'"; exit 0; fi
arm() { # length arm chunks tag
  local b=$U k ex t0=$(date +%s)
  case $2 in BASE|C0) k="f16 -ctv f16";; Q8) k="q8_0 -ctv q8_0";; Q4) k="q4_0 -ctv q4_0";; KR) k="q8_0 -ctv q4_0";; VR) k="q4_0 -ctv q8_0";; esac
  if [ $2 = BASE ]; then ex="--kl-divergence-base base.kld"; else ex="--kl-divergence --kl-divergence-base base.kld"; fi
  rx "cd $W; rm -f dump.bin; echo \$\$ > run.pid; export TURBO_KLD_DUMP=dump.bin CUDA_VISIBLE_DEVICES=0,1; exec $P -m '$M' -f wiki.test.raw -ngl 99 -sm layer -fa on -c $1 -b $b -ub $b --chunks $3 -v -ctk $k $ex > arm.log 2>&1"; local rc=$?
  scp -q $H:kvswap73/arm.log $L/$4_$2.log; local fin; fin=$(grep -cE 'Final estimate|Mean    KLD:' $L/$4_$2.log)
  [ $2 = BASE ] || { scp -q $H:kvswap73/dump.bin $5/$4_$2.kld.bin || fin=0; }
  log "$4 $2 rc=$rc $(( $(date +%s) - t0 ))s final=$fin kv=$(grep -oE 'K \([a-z0-9_]+\): *[0-9.]+ MiB, V \([a-z0-9_]+\): *[0-9.]+ MiB' $L/$4_$2.log | sort -u | tr '\n' ';')"; [ "$fin" -ge 1 ]; }
block() { local a; arm $1 BASE $2 $3 $4 || { log "$3 BASE failed"; rx "rm -f $W/base.kld"; return 1; }; for a in C0 Q8 Q4 KR VR; do arm $1 $a $2 $3 $4 || log "$3 $a FAILED"; done; rx "rm -f $W/base.kld"; }
U=512; while systemctl --user is-active -q kvswap-s27; do sleep 15; done; sleep 20
[ "$(ask)" = ready ] || log "WARNING: the daily did not answer before the start"
systemctl --user stop apollo-wake-proxy; rx "mkdir -p $W; setsid nohup sleep 20000 > /dev/null 2>&1 < /dev/null & echo \$! > $BUSY"; rx 'P=$(pgrep -x llama-server) && kill $P'; gone || { log "ABORT: .73 busy"; exit 1; }
scp -q /mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw $H:kvswap73/
log "start; rules $(git -C $R log -1 --format=%h -- $D/PREREG_KV_SWAP_BY_LENGTH.md); clocks $(rx 'nvidia-smi --query-gpu=clocks.applications.gr,power.limit --format=csv,noheader' | paste -sd';'); text $(rx "sha256sum $W/wiki.test.raw" | cut -c1-8); free $(rx 'df -h --output=avail / | tail -1; free -g | sed -n 2p' | tr -s ' \n' ' ')"
mkdir -p /mnt/TG_2TB/AI/kld/kvswap/smoke; OK=
for U in 256 128 64; do   # the largest batch at which one full 8,192-token piece runs, for the reference and for one scored arm; scores are not looked at
  if arm 8192 BASE 1 tryU$U /mnt/TG_2TB/AI/kld/kvswap/smoke && arm 8192 C0 1 tryU$U /mnt/TG_2TB/AI/kld/kvswap/smoke; then OK=1; break; fi; done
rx "rm -f $W/base.kld"; [ -n "$OK" ] || { log "ABORT: 8192 does not fit at any batch"; exit 1; }
log "batch $U for every arm at 8192"
block 8192 $(( TOK / 8192 )) S27_8192 $D/raw
log "ALL_DONE 8192"
