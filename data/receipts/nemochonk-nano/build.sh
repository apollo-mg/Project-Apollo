#!/usr/bin/env bash
# llama.cpp b13465 (42d85ab2d) + sm60-fp32-carveout-b13465.patch, static, Pascal sm_60. Binaries -> ~/nemochonk/bin/
set -euo pipefail
cd ~/nemochonk/src
cmake -B build -DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/gcc-13 \
  -DBUILD_SHARED_LIBS=OFF -DCMAKE_BUILD_TYPE=Release -DGGML_NATIVE=ON -DGGML_CUDA_NCCL=OFF -DLLAMA_CURL=OFF \
  -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED > ~/nemochonk/cmake.log 2>&1
date; cmake --build build --target llama-server llama-bench llama-perplexity llama-cli llama-mtmd-cli -j 36 2>&1 | tail -3; date
mkdir -p ~/nemochonk/bin; cp build/bin/llama-server build/bin/llama-bench build/bin/llama-perplexity build/bin/llama-cli build/bin/llama-mtmd-cli ~/nemochonk/bin/
cd ~/nemochonk && sha256sum bin/* && git -C src log -1 --format="%h %s" && git -C src diff --stat
echo BUILD_OK
