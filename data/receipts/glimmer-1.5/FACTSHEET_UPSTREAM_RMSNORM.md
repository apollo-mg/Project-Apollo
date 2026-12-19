# Fact sheet for an upstream llama.cpp issue (facts only; Mark writes the issue in his own words)

- Hardware: 4x Tesla P100-PCIE-16GB (sm_60), CUDA 12.4.131, driver 580.178.04, Ubuntu (.194).
- Build: llama.cpp b13465 (42d85ab2d), CMAKE_CUDA_ARCHITECTURES=60. Upstream master norm.cu is unchanged since
  34100709e (2026-12-17), so master should behave the same.
- Model: meta-models/Muse-Glimmer-1.5-30B-GGUF, Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf (hidden size 6656).
- Command: llama-server -m <model> -ngl 99 -sm layer -fa on -c 8192 -np 1
- Error at warm-up: "CUDA error: too many resources requested for launch", in ggml_cuda_kernel_launch
  (common-launch.cuh:76), called from rms_norm_mul_f32_cuda<float> <- ggml_cuda_op_rms_norm_fused <- ggml_cuda_try_fuse.
- Trigger: the fused RMS_NORM * w -> q8_1 path added in #34122 (2026-12-14). For ncols/4 > 1024 (ncols > 4096) the
  dispatcher launches rms_norm_f32 with block_size 1024 and 4 values per thread. The kernel template has no
  __launch_bounds__, so on sm_60 that instantiation uses more registers per thread than a 1024-thread block allows.
- A model with hidden size 3072 (NemoChonk-Nano MXFP4) runs fine on the same build.
- One-line fix: add __launch_bounds__(block_size) to the rms_norm_f32 kernel declaration in ggml/src/ggml-cuda/norm.cu.
- Checks with the fix on a P100: test-backend-ops RMS_NORM 121/121, RMS_NORM_MUL_ADD 152/152, ADD_RMS_NORM_MUL 28/28,
  RMS_NORM_MUL_ROPE 512/512. Glimmer runs; scored against a CPU run of the same file on 4 x 512 wikitext chunks:
  mean KLD 0.00168, same top token 98.1 %, PPL 6.2127 vs 6.1941.
- Not tested: other GPU architectures, and speed impact of the bound elsewhere.
- Our receipt: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/glimmer-1.5/NOTE_RMSNORM_SM60.md
