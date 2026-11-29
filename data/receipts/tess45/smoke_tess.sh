#!/bin/bash
# Pre-prereg smoke (no M1 item) on .73 (2x P100), mainline 33aeb17f8 with the sm60 fp32 carve-out (~/llama.cpp-33aeb17f-fp32):
#  1. the base Inkling-2-Mini-NVFP4.gguf (ggml-org) loads with -ts 1,3 and answers;
#  2. reasoning control: reasoning_effort "none" vs enable_thinking false (does llama.cpp turn reasoning off?);
#  3. NVFP4 on Pascal vs the CPU: wikitext KLD (10 x 512), GPU against a CPU base from the same build;
#  4. Tess-4.5 NVFP4 loads and answers.
set -u
R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/tess45; S=$H/raw/smoke.log; log() { echo "$* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.73; IP=10.0.0.73; PORT=8190; B='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; MD=/mnt/models/tess; WD='~/tess'
ENVG="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; GPU="-ngl 99 -sm layer -fit off -ts 1,3"
FL="-c 16384 -ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0"
rx() { ssh -o BatchMode=yes $HOST "$1"; }
curl -s -m 120 -X POST 127.0.0.1:8099/wake > /dev/null; sleep 3
systemctl --user stop apollo-wake-proxy; log "wake proxy stopped"
rx "mkdir -p $WD; setsid nohup sleep 14400 > /dev/null 2>&1 < /dev/null & echo \$! > /tmp/apollo-busy.tess"
P=$(rx 'pgrep -x llama-server'); [ -n "$P" ] && rx "kill $P"; log "daily server pids stopped: ${P:-none}"
for i in $(seq 60); do u=$(rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader,nounits | sort -n | tail -1"); [ "${u:-99999}" -lt 500 ] && break; sleep 5; done
for spec in BASE:Inkling-2-Mini-NVFP4.gguf TESS:Tess-4.5-Inkling-2-Mini-NVFP4.gguf; do
  TAG=${spec%%:*}; F=${spec#*:}
  rx "$ENVG setsid nohup $B/llama-server -m $MD/$F $GPU $FL --host 0.0.0.0 --port $PORT > $WD/server_smoke_$TAG.log 2>&1 < /dev/null & echo \$! > $WD/server.pid"
  ok=0; for i in $(seq 240); do curl -s -m 3 $IP:$PORT/health | grep -q ok && { ok=1; break; }; rx "kill -0 \$(cat $WD/server.pid) 2>/dev/null" || break; sleep 2; done
  log "$TAG server healthy=$ok; VRAM $(rx "nvidia-smi --query-gpu=memory.used --format=csv,noheader | tr '\n' ' '")"
  if [ $ok = 1 ]; then
    $R/venv_cachyos/bin/python3 - $IP $PORT $TAG >> $H/raw/smoke.jsonl 2>&1 <<'PY'
import json, sys, time, urllib.request
ip, port, tag = sys.argv[1:4]
P = json.load(open("/mnt/TG_2TB/Projects/Apollo/data/receipts/viability/fixture_v0_beta.json"))["tier_cal"]["prompt"]
for kw in ({"reasoning_effort": "none"}, {"enable_thinking": False}):
    for q in ["What is the chemical symbol for tungsten?", "In what year was the Peace of Westphalia signed?",
              "What is the atomic number of the element veridium?", "Who was the chief engineer of the Marrowby Tidal Bridge?"]:
        body = {"messages": [{"role": "user", "content": P.format(q=q)}], "temperature": 0, "max_tokens": 4096, "cache_prompt": False, "chat_template_kwargs": kw}
        t = time.time(); r = json.load(urllib.request.urlopen(urllib.request.Request(f"http://{ip}:{port}/v1/chat/completions",
            data=json.dumps(body).encode(), headers={"Content-Type": "application/json"}), timeout=900))
        m = r["choices"][0]["message"]; u = r.get("usage") or {}
        print(json.dumps({"tag": tag, "kwargs": kw, "q": q, "content": (m.get("content") or "")[:250], "reasoning_chars": len(m.get("reasoning_content") or ""),
                          "tokens": u.get("completion_tokens"), "finish": r["choices"][0].get("finish_reason"), "secs": round(time.time() - t, 1),
                          "tps": (r.get("timings") or {}).get("predicted_per_second")}), flush=True)
PY
    log "$TAG chat rc=$?"
  fi
  rx "kill \$(cat $WD/server.pid) 2>/dev/null"; sleep 5
done
scp -q $R/../../AI/kld/wikitext-2-raw/wiki.test.raw $HOST:tess/ 2>/dev/null || scp -q /mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.test.raw $HOST:tess/
rx "$B/llama-perplexity -m $MD/Inkling-2-Mini-NVFP4.gguf -f $WD/wiki.test.raw -c 512 --chunks 10 -ngl 0 -dev none --kl-divergence-base $WD/kld_base_cpu.bin > $WD/kld_base_cpu.log 2>&1"
log "CPU base rc=$? $(rx "grep -o 'Final estimate: PPL = [0-9.]*' $WD/kld_base_cpu.log")"
rx "$ENVG $B/llama-perplexity -m $MD/Inkling-2-Mini-NVFP4.gguf -f $WD/wiki.test.raw -c 512 --chunks 10 $GPU --kl-divergence-base $WD/kld_base_cpu.bin --kl-divergence > $WD/kld_gpu.log 2>&1"
log "GPU vs CPU rc=$? $(rx "grep -E 'Mean    KLD|Same top p|Mean PPL\(Q\)/' $WD/kld_gpu.log | tr '\n' ' '")"
rx "$ENVG $B/llama-perplexity -m $MD/Inkling-2-Mini-NVFP4.gguf -f $WD/wiki.test.raw -c 512 --chunks 10 -ngl 0 -dev none -t 8 -ub 128 --kl-divergence-base $WD/kld_base_cpu.bin --kl-divergence > $WD/kld_cpu_ctrl.log 2>&1"
log "CPU vs CPU control rc=$? $(rx "grep -E 'Mean    KLD|Same top p' $WD/kld_cpu_ctrl.log | tr '\n' ' '")"
for f in server_smoke_BASE.log server_smoke_TESS.log kld_base_cpu.log kld_gpu.log kld_cpu_ctrl.log; do scp -q $HOST:tess/$f $H/raw/ 2>/dev/null; done
grep -l '/home/' $H/raw/*.log 2>/dev/null | while read -r f; do sed -i 's#/home/[^/]*/#~/#g' "$f"; done
rx "kill \$(cat /tmp/apollo-busy.tess) 2>/dev/null; rm -f /tmp/apollo-busy.tess"
systemctl --user start apollo-wake-proxy; log "wake proxy started; SMOKE_DONE"
