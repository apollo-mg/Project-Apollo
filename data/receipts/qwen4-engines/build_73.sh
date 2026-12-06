#!/bin/bash
# Runs ON .73 (PREREG_BUUN_QWEN4.md): mainline 59b716523 + sm60 fp32 carve-out, and buun 1c4829360, each in its own worktree,
# built like the daily buun (sm_60, gcc-13 CUDA host compiler, Release, FA on). Logs to ~/q4eng/build_*.log.
set -u
W=~/q4eng; mkdir -p $W; L=$W/build.log; log() { echo "$(date '+%F %T') $*" >> $L; }
OPTS="-DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/gcc-13 -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA_FA=ON -DLLAMA_CURL=OFF"
# mainline
cd ~/llama.cpp-33aeb17f || exit 1
git fetch -q https://github.com/ggml-org/llama.cpp 59b716523 2>> $L || git fetch -q https://github.com/ggml-org/llama.cpp master 2>> $L
[ -d $W/llama.cpp-59b71652 ] || git worktree add -q $W/llama.cpp-59b71652 59b716523 2>> $L
cd $W/llama.cpp-59b71652 && git apply --check ~/sm60-fp32-carveout.patch 2>> $L && git apply ~/sm60-fp32-carveout.patch && log "mainline $(git rev-parse --short=9 HEAD) + carve-out applied"
cmake -S . -B build_sm60 $OPTS > $W/build_mainline.log 2>&1 && cmake --build build_sm60 -j 12 --target llama-server llama-perplexity llama-bench >> $W/build_mainline.log 2>&1; log "mainline build rc=$?"
# buun
cd ~/buun-llama-cpp || exit 1
git fetch -q origin master 2>> $L
[ -d $W/buun-1c48293 ] || git worktree add -q $W/buun-1c48293 1c4829360 2>> $L
cd $W/buun-1c48293 && log "buun $(git rev-parse --short=9 HEAD)"
cmake -S . -B build_sm60 $OPTS > $W/build_buun.log 2>&1 && cmake --build build_sm60 -j 12 --target llama-server llama-perplexity llama-bench >> $W/build_buun.log 2>&1; log "buun build rc=$?"
log BUILD_DONE
