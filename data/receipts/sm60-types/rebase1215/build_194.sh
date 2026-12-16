#!/usr/bin/env bash
# PR #145 rerun, ON .194: static llama-server, llama-perplexity and test-backend-ops from buun master 1da5c65a2 (BASE),
# then + pr145_rebased.patch + experiment_switch.patch, incremental (MERGED). Binaries -> ~/mmvf2/{base,merged}/.
set -euo pipefail
W=~/mmvf2; S=$W/src
rm -rf "$S"; mkdir -p $W/base $W/merged; tar -xzf $W/buun-1da5c65a2.tar.gz -C $W; cd "$S"
cmake -B build -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/gcc-13 \
  -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=ON -DGGML_CUDA_NCCL=OFF -DLLAMA_CURL=OFF \
  -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED -DLLAMA_BUILD_TESTS=ON \
  > $W/cmake.log 2>&1
date; cmake --build build --target llama-server llama-perplexity test-backend-ops -j 36 2>&1 | tail -2; date
cp build/bin/llama-server build/bin/llama-perplexity build/bin/test-backend-ops $W/base/
patch -p1 < $W/pr145_rebased.patch; patch -p1 < $W/experiment_switch.patch
date; cmake --build build --target llama-server llama-perplexity test-backend-ops -j 36 2>&1 | tail -2; date
cp build/bin/llama-server build/bin/llama-perplexity build/bin/test-backend-ops $W/merged/
cd $W && sha256sum base/* merged/*
echo BUILD_OK
