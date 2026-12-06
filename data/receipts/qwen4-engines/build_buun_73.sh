#!/bin/bash
# buun 1c4829360 rebuild: as build_73.sh plus -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF (the prebuilt web-UI download failed; inference unaffected)
W=~/q4eng; L=$W/build.log; log() { echo "$(date "+%F %T") $*" >> $L; }
OPTS="-DGGML_CUDA=ON -DCMAKE_CUDA_ARCHITECTURES=60 -DCMAKE_CUDA_HOST_COMPILER=/usr/bin/gcc-13 -DCMAKE_BUILD_TYPE=Release -DGGML_CUDA_FA=ON -DLLAMA_CURL=OFF -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF"
cd $W/buun-1c48293 && rm -rf build_sm60 && cmake -S . -B build_sm60 $OPTS > $W/build_buun.log 2>&1 && cmake --build build_sm60 -j 12 --target llama-server llama-perplexity llama-bench >> $W/build_buun.log 2>&1; log "buun rebuild (no prebuilt UI) rc=$?"
log BUUN_BUILD_DONE
