# Pre-registration: is PR #145 (one warp per row for short float mat-vec on pre-Volta) still worth merging on buun's current master? (2026-12-15, before any measurement)

**Why:** buun (Discord, 12-14) asked whether `spiritbuun/buun-llama-cpp#145` still applies to master. His reviewer Astra
found it "largely superseded, but not entirely": master gained its own warp-per-row short-row kernel (`26f82c0a5`, 10-04;
extended `755cba8e7`, 10-16) with 4 rows per block, F16/BF16 rows up to 1,024 wide and F32 up to 512, no expert-indexed or
gate-fused cases, on all hardware; the PR uses 2 rows per block, rows up to 1,536 for all three types, covers MUL_MAT_ID and
gate/bias fusion, pre-Volta only. Astra: "Ask Apollo to rerun his benchmarks against current master on his P100s." Mark
agreed (12-14) and asked for it tonight (12-15).

**Prior art checked:** `ledger_precheck.py "mmvf short row warp per row P100 rebase master"` -> `sm60-types/RESULT_MMVF_SHORTROW.md`
(10-02: hc_up 3.0x BF16 at kernel level; Flash-Next GSQ-RCO IQ3_XXS decode 18.78 -> 20.90 tok/s, 1.113x, on .194, against buun
`ab22bc538`). **What this adds:** the same end-to-end measurement against today's master, which already contains its own version.

## Builds (on .194, `build_194.sh`, static, sm_60, CUDA 12.4, gcc-13)

- **BASE:** buun master `1da5c65a2` (12-15), clean archive.
- **MERGED:** BASE + `pr145_rebased.patch` (the PR rebased onto `1da5c65a2`: two conflicts resolved by keeping master's new
  short-row kernel and its fast paths ahead of the PR's path, and keeping both test blocks) + `experiment_switch.patch` (an
  env switch for this experiment only, never part of the PR: `GGML_MMVF_PASCAL_FIRST=1` sends pre-Volta rows up to 1,536
  wide past every master fast path to the PR's warp-per-row path). Built incrementally in the same tree.

## Configurations

| | binary | env | meaning |
|---|---|---|---|
| A | BASE | - | master today |
| M | MERGED | - | the PR as it would merge: master's kernels first, the PR covers what they decline on Pascal (rows 1,024-1,536, MUL_MAT_ID, fused gates, few rows) |
| P | MERGED | `GGML_MMVF_PASCAL_FIRST=1` | the PR's kernel instead of master's for every pre-Volta row up to 1,536 |

## Measurements (`run_rebase.sh`)

1. **Correctness:** `test-backend-ops test -b CUDA0 -o MUL_MAT,MUL_MAT_ID,MUL_MAT_VEC_FUSION -p 'type(_a)?=(f16|bf16|f32),'` for A, M
   and P (the October filter, unchanged); every case must pass for M and P.
2. **Kernel timings (context, no prediction):** `test-backend-ops perf -o MUL_MAT` with the October PR filter, for A, M and P.
3. **End to end (as October's B5):** the same model files (sha256 `219ea929...`, `316b46f3...`, verified after the copy back from
   the NAS), the same flags (`-ngl 99 -sm layer -ts 1,1,1,0.6 -c 16384 -ctk f16 -ctv f16 -np 1 -fit off`), 4x P100 at 150 W /
   1063 MHz (read back), shard 2 pre-read, G0 coherence gate, warm-up, then `hc_probe.py` (6 fixed prompts x 2 passes, 384
   tokens, temp 0, thinking off). Six fresh servers in the order A M P P M A. Statistic: median pass-2 decode tok/s pooled per
   configuration (12 rows each); ratios M/A and P/A. Greedy text agreement reported.

## Predictions (mine)

| # | prediction | p |
|---|---|---|
| C1 | every filtered correctness case passes for M and for P | 0.85 |
| R1 | M/A >= 1.02 (the PR still adds speed on top of master) | 0.3 |
| R2 | P/A >= 1.02 (the PR's kernel beats master's on Pascal) | 0.35 |
| R3 | 0.985 <= M/A <= 1.015 | 0.55 |

**Readings, fixed now:** C1 failing in M or P -> the rebased PR is not mergeable as is, whatever the speed. Otherwise: M/A >=
1.02 -> the PR is still applicable: merge it on top of master. P/A >= 1.02 with M/A < 1.02 -> the PR's kernel is faster on Pascal
for shapes master now owns; offer buun a Pascal-precedence variant. Both within +/-1.5 % -> superseded for this model: recommend
closing, with the kernel table as context. Anything else -> report as measured.

## Limits

One model (Flash-Next GSQ-RCO IQ3_XXS, whose BF16 hyper-connections were the October win), one host, decode at short context.
Other models with short float rows (thin projections, F32 gates) are not measured.

## Addendum 1 (2026-12-15 ~20:30 EST, before any measurement): master does not build for sm_60

`build_194.sh` failed on master `1da5c65a2` itself: `ggml/src/ggml-cuda/fitq.cu` (added in `0aafbd62f`, "native FITQ 1.0
loader and Blackwell CUDA backend for Qwen4-35B-A3B") calls `__dp4a` 12 times with no architecture guard, and `__dp4a` needs
sm_61+, so nvcc for sm_60 stops with `identifier "__dp4a" is undefined`. Fix applied to **both** BASE and MERGED
(`sm60_buildfix.patch`): `__dp4a(` -> `ggml_cuda_dp4a(`, the helper in `common.cuh` (already included through `fitq.cuh`) that
has a fallback below sm_61. FITQ kernels serve FITQ-format Qwen 4 weights only; this run's model is a GGUF Flash-Next, so no
measured path changes. The build resumed in the same tree with `build_194_resume.sh`. To report to buun alongside the result.
