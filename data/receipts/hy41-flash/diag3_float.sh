#!/usr/bin/env bash
# Deviation 2 continued, runs on .194: the referee. A build with GGML_CUDA_FORCE_CUBLAS=ON multiplies with unrounded activations (weights expanded to float), so neither side's 8-bit rounding is in it.
until grep -q -E '^FLOAT_(OK|FAIL)' ~/uncloyal/build_float.log; do sleep 10; done; tail -1 ~/uncloyal/build_float.log; grep -q FLOAT_OK ~/uncloyal/build_float.log || { tail -5 ~/uncloyal/build_float.log | cut -c1-200; echo DIAG3_DONE; exit; }
B=~/nemochonk/src/build_float/bin/llama-perplexity; M=/dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001-of-00002.gguf; T=~/uncloyal/wiki.test.raw; export GGML_CUDA_ALLREDUCE=internal
r(){ local n=$1; shift; timeout 1500 $B -m $M -f $T -c 512 --chunks 2 -ctk f16 -ctv f16 -ngl 99 -sm layer -fit off -ot 'per_layer_token_embd[.]weight=CPU' --save-all-logits /tmp/hyd/$n "$@" > /tmp/hyd/$n.log 2>&1; echo "$n rc=$? $(grep -oE '\[[12]\][0-9.]+' /tmp/hyd/$n.log | tr '\n' ' ') $(grep -oE '[0-9.]+ seconds per pass' /tmp/hyd/$n.log) $(date +%T)"; [ -s /tmp/hyd/$n ] || tail -3 /tmp/hyd/$n.log | cut -c1-200; }
r float; r float_ub32 -b 512 -ub 32; r float_fa_off -fa off
~/venv/bin/python ~/uncloyal/pairwise_kl.py /tmp/hyd float float_ub32 float_fa_off cards cards_fa_off cards_ub32 x_experts_cpu cpu cpu_fa_off; echo DIAG3_DONE
