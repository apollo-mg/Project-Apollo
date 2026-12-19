# llama.cpp crashes on Pascal (sm_60) for models wider than 4,096: fused RMS_NORM -> q8_1 kernel lacks __launch_bounds__ (2026-12-19)

Found loading Muse Glimmer 1.5 (meta-models `Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf`, sha256 `ded20b3b...`) on .194
(4x Tesla P100, sm_60, CUDA 12.4.131, driver 580.178.04) with llama.cpp b13465 (42d85ab2d) + the sm60 fp32 carve-out. Upstream master has the same code
as of 2026-12-19 (`ggml/src/ggml-cuda/norm.cu` last changed 34100709e); no issue found.

**Symptom** (`raw/failed_launch/server_base.log`): llama-server aborts at warm-up with
`CUDA error: too many resources requested for launch` in `ggml_cuda_kernel_launch`, called from
`rms_norm_mul_f32_cuda<float>` <- `ggml_cuda_op_rms_norm_fused` <- `ggml_cuda_try_fuse`.

**Cause.** #34122 (2026-12-14, "write the q8_1 rows of RMS_NORM*w for the matmuls that read it") added a dispatch that,
for rows with ncols/4 > 1024 (ncols > 4096), launches `rms_norm_f32<..., block_size 1024, vpt 4, ..., block_q8_1>`.
The kernel template has no `__launch_bounds__`, so nvcc does not cap registers for 1024-thread instantiations; on sm_60
that instantiation needs more than 64 registers per thread, and a 1024-thread block exceeds the 65,536-register block
limit. Glimmer's hidden size is 6,656 (ncols/4 = 1,664). NemoChonk-Nano (hidden 3,072, MXFP4) did not hit it on the
same build: it stays at vpt 1 and, being MXFP4, may not take the q8_1 path at all.

**Fix** (`tools/patches/rmsnorm-launch-bounds-sm60.patch`, one line):
`static __global__ void __launch_bounds__(block_size) rms_norm_f32(...)`.

**Verified** (patched build, `kld_check.sh`, `raw/kld/`):
- `test-backend-ops -b CUDA0` on a P100: RMS_NORM 121/121, RMS_NORM_MUL_ADD 152/152, ADD_RMS_NORM_MUL 28/28,
  RMS_NORM_MUL_ROPE 512/512 (all block sizes of the patched kernel; these unit tests do not build the fused q8_1 path).
- End to end on the crashing path: Glimmer on 4x P100 (`-ngl 99 -sm layer -fa on`, 4 x 512 wikitext chunks) scored
  against a CPU reference of the same file: mean KLD 0.001680 +/- 0.000119, same top token 98.137 +/- 0.424 %,
  PPL ratio 1.003 +/- 0.004 (GPU 6.2127, CPU 6.1941).

Not tested: other architectures (sm_70+ compile their own register allocation and may not exceed the limit; the
model card's own tests ran on RTX 3090s), speed impact of the bound on other GPUs.
