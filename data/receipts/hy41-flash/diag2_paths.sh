#!/usr/bin/env bash
# Deviation 2, runs on .194. Round two: work really moved (--no-op-offload).
B=~/nemochonk/src/build/bin/llama-perplexity; M=/dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001-of-00002.gguf; T=~/uncloyal/wiki.test.raw; mkdir -p /tmp/hyd; export GGML_CUDA_ALLREDUCE=internal; P='per_layer_token_embd[.]weight=CPU'
r(){ local n=$1; shift; timeout 900 $B -m $M -f $T -c 512 --chunks 2 -ctk f16 -ctv f16 -sm layer -fit off --no-op-offload -t 20 --save-all-logits /tmp/hyd/$n "$@" > /tmp/hyd/$n.log 2>&1; echo "$n rc=$? $(grep -oE '\[[12]\][0-9.]+' /tmp/hyd/$n.log | tr '\n' ' ') $(grep -oE '[0-9.]+ seconds per pass' /tmp/hyd/$n.log) $(date +%T)"; }
r x_experts_cpu -ngl 99 -ot "$P,ffn_.*_exps=CPU"
r x_attn_cpu -ngl 99 -ot "$P,blk[.][0-9]+[.]attn.*=CPU"
r x_half -ngl 21 -ot "$P"
r x_experts_cpu_nofa -ngl 99 -ot "$P,ffn_.*_exps=CPU" -fa off
~/venv/bin/python ~/uncloyal/pairwise_kl.py /tmp/hyd cards cards_fa_off cards_ub32 x_experts_cpu x_experts_cpu_nofa x_attn_cpu x_half cpu cpu_fa_off; echo DIAG2_DONE
