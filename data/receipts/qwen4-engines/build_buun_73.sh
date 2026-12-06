#!/bin/bash
# buun 1c4829360 rebuild: as build_73.sh plus -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF (the prebuilt web-UI download failed; inference unaffected)
# 12-06 16:20: + -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED -- nvcc 12.4 + gcc-13 fail on amxtileintrin.h builtins in moe-cpu-share.cu; CUDA code uses no AMX
W=~/q4eng; L=$W/build.log; log() { echo "$(date "+%F %T") $*" >> $L; }
OPTS="-DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/gcc-13 -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA_FA=ON -DLLAMA_CURL=OFF -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED"
cd $W/buun-1c48293 && rm -rf build_sm60 && cmake -S . -B build_sm60 $OPTS > $W/build_buun.log 2>&1 && cmake --build build_sm60 -j 12 --target llama-server llama-perplexity llama-bench >> $W/build_buun.log 2>&1; log "buun rebuild (no prebuilt UI, AMX tile header skipped for nvcc) rc=$?"
log BUUN_BUILD_DONE
