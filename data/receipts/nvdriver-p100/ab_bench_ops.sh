#!/bin/bash
# nvdriver A/B, second part: llama-bench (9B one card, 27B two cards) and backend op tests, per driver. Usage: ab_bench_ops.sh LABEL
# llama-bench was not built for ab_measure.sh's first STOCK pass (build_engine.sh builds only the server, cli and
# perplexity); built afterwards in the same tree, llama-server unchanged (sha256 61b95cea...). The full MUL_MAT suite of the
# PR 32891 test binary aborts on sm_60 on both drivers (GGML_ASSERT convert_func != nullptr in ggml_cuda_mul_mat_cublas, a
# llama.cpp issue), so MUL_MAT is tested per type for the types our models use.
set -u
L=${1:?label}; R=/mnt/TG_2TB/Projects/Apollo; H=$R/data/receipts/nvdriver-p100
S=$H/raw/state_ab.log; log() { echo "$L $* $(date '+%F %T')" >> $S; }
HOST=mark@10.0.0.194; BIN='~/llama.cpp-33aeb17f-fp32/build_sm60/bin'; OPS='~/llama.cpp-pr32891/build_sm60/bin'; WD='~/nvdab'
Q35='~/AI/Models/sci-distill/Qwen3.5-9B-Q8_0.gguf'; Q27='~/AI/Models/qwopus/Qwen3.8-27B-Q8_0.gguf'
ENV1="CUDA_VISIBLE_DEVICES=0 GGML_CUDA_ALLREDUCE=internal"; ENV2="CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal"; GPU1="-ngl 99 -sm layer"   # llama-bench has no -fit
rx() { ssh -o BatchMode=yes $HOST "$1"; }
rx "$ENV1 $BIN/llama-bench -m $Q35 $GPU1 -p 512 -n 128 -r 3 -o md > $WD/bench9_$L.md 2>&1"; log "bench 9B rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench9_$L.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '")"
rx "$ENV2 $BIN/llama-bench -m $Q27 $GPU1 -p 512 -n 128 -r 3 -o md > $WD/bench27_$L.md 2>&1"; log "bench 27B rc=$? $(rx "grep -E 'pp512|tg128' $WD/bench27_$L.md | awk -F'|' '{print \$(NF-1)}' | tr '\n' ' '")"
for t in f16 q8_0 q4_K q5_K q6_K; do
  rx "$OPS/test-backend-ops -b CUDA0 -o MUL_MAT -p type_a=$t, > $WD/ops_MUL_MAT_${t}_$L.log 2>&1"
  log "ops MUL_MAT $t rc=$? $(rx "grep -E 'tests passed' $WD/ops_MUL_MAT_${t}_$L.log | tail -1")"
done
for f in bench9_$L.md bench27_$L.md $(for t in f16 q8_0 q4_K q5_K q6_K; do echo ops_MUL_MAT_${t}_$L.log; done); do scp -q $HOST:nvdab/$f $H/raw/ 2>/dev/null; done
grep -l '/home/' $H/raw/*_$L.* 2>/dev/null | while read -r f; do sed -i 's#/home/[^/]*/#~/#g' "$f"; done
log BENCH_OPS_DONE
