#!/usr/bin/env bash
# Deviation 1, runs on .194 (parts already in /dev/shm/hy and /tmp/hy). One line per setting: name, perplexity after 1 and 2 chunks. Logits to /tmp/hyd/NAME.
B=~/nemochonk/src/build/bin/llama-perplexity; M=/dev/shm/hy/Hy4.1-flash-GSQ-RCO-IQ2_XXS-00001-of-00002.gguf; T=~/uncloyal/wiki.test.raw; mkdir -p /tmp/hyd; export GGML_CUDA_ALLREDUCE=internal
G=(-ngl 99 -sm layer -fit off -ot 'per_layer_token_embd[.]weight=CPU'); C=(--device none -t 20)
r(){ local n=$1; shift; timeout 900 env "${E[@]}" $B -m $M -f $T -c 512 --chunks 2 -ctk f16 -ctv f16 --save-all-logits /tmp/hyd/$n "$@" > /tmp/hyd/$n.log 2>&1; echo "$n rc=$? $(grep -oE '\[[12]\][0-9.]+' /tmp/hyd/$n.log | tr '\n' ' ') $(date +%T)"; }
E=(A=1); r cards "${G[@]}"; r cards_again "${G[@]}"; r cards_fa_off "${G[@]}" -fa off; r cards_oneseq "${G[@]}" -b 512 -ub 512; r cards_ub32 "${G[@]}" -b 512 -ub 32; r cards_no_offload "${G[@]}" --no-op-offload
r experts_cpu -ngl 99 -sm layer -fit off -ot 'per_layer_token_embd[.]weight=CPU,ffn_.*_exps=CPU' -t 20
r cpu "${C[@]}"; r cpu_oneseq "${C[@]}" -b 512 -ub 512; r cpu_no_repack "${C[@]}" --no-repack; r cpu_fa_off "${C[@]}" -fa off; E=(GGML_CPU_DISABLE_FUSION=1); r cpu_no_fusion "${C[@]}"
~/venv/bin/python ~/uncloyal/pairwise_kl.py /tmp/hyd cards cards_again cards_fa_off cards_oneseq cards_ub32 cards_no_offload experts_cpu cpu cpu_oneseq cpu_no_repack cpu_fa_off cpu_no_fusion; echo DIAG_DONE
