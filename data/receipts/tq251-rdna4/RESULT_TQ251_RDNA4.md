# RESULT: on a real RX 9070 XT, TheTom's simulated #251 gap is real and wider than one shape -- any logit softcap at D=64 aborts (WMMA at 9+ queries, TILE at 8 and at decode with GQA, VEC at decode without), while `supports_op` claims every one supported; the 9:1 8/9-query pair at D=128 passes

**Prereg:** `PREREG_TQ251_RDNA4.md` (`fc36b279`, before any run). **Run:** 2026-12-16 ~17:40 EST, RX 9070 XT (gfx1201), system
ROCm (hip-runtime 10.2), `TheTom/llama-cpp-turboquant` `88675eabe` in its own worktree, HIP Release build with graphs on, run
with `GGML_CUDA_DISABLE_GRAPHS=1`; `tq251_tests.patch` adds the cases (tests only, no code change). Raw: `support_mode.txt`,
`test_mode_summary.txt`, `test_mode/*.log` (one log per case, each case run alone).

## Results (all with GQA 9:1 unless noted, KV 512, mask, f16 K/V; each row = nh 1 and 4, prec f32 and default)

| case | `supports_op` | test mode | kernel that aborted |
|---|---|---|---|
| D=128, 8 queries, no softcap | supported | **pass 4/4** | - |
| D=128, 9 queries, no softcap | supported | **pass 4/4** | - |
| D=64, 9 queries, softcap 10 (Tom's case) | supported | **abort 4/4** (SIGABRT, HSA queue exception) | WMMA, `fattn-mma-f16.cuh:2431` |
| D=64, 8 queries, softcap 10 (control) | supported | **abort 4/4** | TILE, `fattn-tile.cuh:855` |
| D=64, 9 queries, no softcap (control) | supported | **pass 4/4** | - |
| D=64, 1 query (decode), softcap 10, GQA 9:1 | supported | **abort 2/2** (prec f32) | TILE, `fattn-tile.cuh:855` |
| D=64, 1 query (decode), softcap 10, no GQA | supported | **abort 2/2** (prec f32) | VEC, `fattn-vec.cuh:67` |

## Predictions

| # | prediction | p | result |
|---|---|---|---|
| T1 | D=128 nb 8 and nb 9 pass | 0.85 | **holds** (8/8) |
| T2 | `supports_op` claims the D=64 / softcap 10 / nb 9 case | 0.8 | **holds** |
| T3 | that case aborts or reports no device code | 0.65 | **holds** (4/4, both) |
| T4 | both controls pass | 0.8 | **fails**: D=64 / softcap 10 at 8 queries also aborts (TILE); the no-softcap control passes |

The decode rows were added after the first pass (a second test-only edit, same binary otherwise) once T4 showed the fault was
not tied to 9 queries.

## What this means

1. **The fault is softcap at D=64, not the 9-query routing.** WMMA, TILE and VEC each skip `use_logit_softcap` unless the head
   size is 128, 256 or 512 ("Skip unused kernel variants for faster compilation"), and `ggml_cuda_get_best_fattn_kernel` never
   reads `logit_softcap`, so the selector accepts the op at every batch size and the chosen kernel has no code for it. On
   gfx1201 that is a hard abort, not a fallback.
2. **It is not AMD-specific in the code.** The three guards sit in the shared CUDA/HIP kernels, so NVIDIA builds should reach
   the same `NO_DEVICE_CODE` (not run here). Our March mainline checkout (`7c203670f`) has the same pattern: no softcap check in
   the selector, the same VEC guard. It looks inherited from upstream, not introduced by the fork.
3. **Why no test caught it:** the FLASH_ATTN_EXT eval loop skips softcap at every head size but 128
   (`if (hsk != 128 && logit_softcap != 0.0f) continue;`), so D=64 with softcap was never tested on any backend.
4. **The fix Tom proposed fits:** one predicate per kernel family for "has code for this shape" (softcap head sizes, and the
   AMD WMMA `ncols2`/`ncols1*ncols2`/`DKQ` limits from the original #251), used both by the kernel guard and by the selector,
   so the selector falls back to a kernel that exists or declines (CPU fallback) instead of choosing one that aborts.

## Limits

One AMD card, f16 K/V, KV 512, mask on; NVIDIA and quantized-KV variants not run. The no-device-code abort is deterministic
here (every run), unlike the graph-capture abort of #249.
