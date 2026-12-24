#!/bin/bash
# llama.cpp for Dory 2.0 at the commit NVIDIA's model page pins, for the RX 9070 XT (HIP). One build tree, two sets of programs:
# bin_stock = as published; build_rocm/bin = plus tools/patches/dory2-gdn-rocm.patch (one back-end name added, see PREREG_DORY2.md).
# Only ggml-base differs. Run bin_stock with LD_LIBRARY_PATH=bin_stock (its built-in search path still points at build_rocm/bin).
set -u
R=/mnt/TG_2TB/Projects/Apollo; C=c7a2009584dce855eb7dece379010e89f1ceb521; SRC=$R/engines/llama_cpp_c7a20095
if [ ! -d $SRC/.git ]; then
  mkdir -p $SRC && cd $SRC && git init -q && git fetch -q --depth 1 https://github.com/shan18/llama.cpp.git $C && git checkout -q --detach FETCH_HEAD || { echo ABORT_FETCH; exit 1; }
fi
cd $SRC && [ "$(git rev-parse HEAD)" = $C ] && git diff --quiet || { echo ABORT_SOURCE; exit 1; }
echo "SOURCE_OK $(date '+%F %T')"
T="llama-server llama-bench llama-perplexity llama-quantize test-backend-ops"
b() { nice cmake --build build_rocm -j 8 --target $T; }
cmake -S . -B build_rocm -G Ninja -DCMAKE_BUILD_TYPE=Release -DGGML_HIP=ON -DAMDGPU_TARGETS=gfx1201 -DGPU_TARGETS=gfx1201 -DCMAKE_HIP_COMPILER=/opt/rocm/lib/llvm/bin/clang \
  -DLLAMA_BUILD_TESTS=ON -DLLAMA_BUILD_EXAMPLES=OFF -DLLAMA_BUILD_UI=OFF -DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_MTMD=OFF -DLLAMA_BUILD_APP=OFF || { echo ABORT_CONFIGURE; exit 1; }
b || { echo ABORT_STOCK; exit 1; }
cp -a build_rocm/bin bin_stock && echo "STOCK_OK $(date '+%F %T')"
git apply $R/tools/patches/dory2-gdn-rocm.patch && b || { echo ABORT_PATCHED; exit 1; }
echo "BUILD_OK $(date '+%F %T')"
