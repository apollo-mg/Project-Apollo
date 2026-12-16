#!/usr/bin/env bash
# Addendum 1: master 1da5c65a2 does not compile for sm_60 (fitq.cu calls __dp4a, sm_61+, unguarded). Resume the build in the
# existing ~/mmvf2/src tree with sm60_buildfix.patch (ggml_cuda_dp4a, common.cuh's fallback) applied to BOTH builds.
set -euo pipefail
W=~/mmvf2; S=$W/src; cd "$S"
patch -p1 < $W/sm60_buildfix.patch
date; cmake --build build --target llama-server llama-perplexity test-backend-ops -j 36 2>&1 | tail -2; date
cp build/bin/llama-server build/bin/llama-perplexity build/bin/test-backend-ops $W/base/
patch -p1 < $W/pr145_rebased.patch; patch -p1 < $W/experiment_switch.patch
date; cmake --build build --target llama-server llama-perplexity test-backend-ops -j 36 2>&1 | tail -2; date
cp build/bin/llama-server build/bin/llama-perplexity build/bin/test-backend-ops $W/merged/
cd $W && sha256sum base/* merged/*
echo BUILD_OK
