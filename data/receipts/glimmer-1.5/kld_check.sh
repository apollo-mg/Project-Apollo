#!/usr/bin/env bash
# Correctness of the rms_norm launch-bounds fix on the path that crashed: Glimmer (6656-wide rows, Q4_K -> fused q8_1).
# CPU reference logits on 4 chunks x 512, then the patched CUDA build scored against them (KLD, same-top-token).
set -uo pipefail
cd ~/glimmer; mkdir -p kld; M=~/AI/Models/abstend/Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf; P=~/glimmer/bin/llama-perplexity
export CUDA_VISIBLE_DEVICES=0,1,2,3 GGML_CUDA_ALLREDUCE=internal
date -u +%FT%TZ; $P -m $M -dev none -ngl 0 -t 40 -c 512 --chunks 4 -f wiki.test.raw --kl-divergence-base kld/cpu_base.bin > kld/cpu.log 2>&1; echo "cpu rc=$? $(grep -o "Final estimate: PPL = [0-9.]*" kld/cpu.log)"
date -u +%FT%TZ; $P -m $M -ngl 99 -sm layer -fa on -c 512 --chunks 4 -f wiki.test.raw --kl-divergence-base kld/cpu_base.bin --kl-divergence > kld/gpu.log 2>&1; echo "gpu rc=$?"
grep -E "Mean PPL|Mean KLD|Same top|RMS|Maximum KLD|99.0%" kld/gpu.log | head -8
date -u +%FT%TZ; echo KLD_DONE
