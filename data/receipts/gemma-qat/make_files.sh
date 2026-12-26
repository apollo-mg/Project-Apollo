#!/usr/bin/env bash
# A = ordinary BF16, C = QAT weights before rounding, BF16; B and D = llama-quantize Q4_0 of A and C with the embedding at Q6_K, the layout of Google's own GGUF. Desktop, processor only.
set -u; R=/mnt/TG_2TB/Projects/Apollo; E=$R/engines/llama_cpp_c7a20095; W=$HOME/models/gemma4-12b; PY=$R/venv_cachyos/bin/python3; Q=$E/build_rocm/bin/llama-quantize; export LD_LIBRARY_PATH=$E/build_rocm/bin
for p in it:A-it-BF16 qat-unq:C-qat-unq-BF16; do o=$W/${p##*:}.gguf; [ -s $o ] || (cd $E && nice $PY convert_hf_to_gguf.py $W/${p%%:*} --outtype bf16 --outfile $o.part 2>&1 | tail -3 && mv $o.part $o) || { echo MAKE_FAIL convert $p; exit 1; }; done
for p in A-it-BF16:B-it-Q4_0 C-qat-unq-BF16:D-qat-Q4_0; do o=$W/${p##*:}.gguf; [ -s $o ] || nice $Q --token-embedding-type q6_K $W/${p%%:*}.gguf $o q4_0 8 2>&1 | tail -2 || { echo MAKE_FAIL quantize $p; exit 1; }; done
cd $W && sha256sum *.gguf qat-gguf/*.gguf; ls -l *.gguf | awk '{print $5,$9}'; echo MAKE_OK
