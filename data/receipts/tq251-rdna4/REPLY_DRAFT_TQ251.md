Ran your cases on a real RX 9070 XT (gfx1201) at `88675eabe`, HIP Release build, `GGML_CUDA_DISABLE_GRAPHS=1`, each case run alone. GQA 9:1, KV 512, mask, f16 K/V; every row is nh 1 and 4 x prec f32 and default:

| case | supports_op | test mode | aborts in |
|---|---|---|---|
| D=128, 8 queries | supported | pass 4/4 | - |
| D=128, 9 queries | supported | pass 4/4 | - |
| D=64, 9 queries, softcap 10 | supported | abort 4/4 | WMMA, fattn-mma-f16.cuh:2431 |
| D=64, 8 queries, softcap 10 | supported | abort 4/4 | TILE, fattn-tile.cuh:855 |
| D=64, 9 queries, no softcap | supported | pass 4/4 | - |
| D=64, 1 query, softcap 10, GQA 9:1 | supported | abort 2/2 | TILE, fattn-tile.cuh:855 |
| D=64, 1 query, softcap 10, no GQA | supported | abort 2/2 | VEC, fattn-vec.cuh:67 |

So your 8/9 pair holds on hardware, and the softcap gap is wider than 9 queries: any softcap at D=64 lands in a kernel with no code for it, at every batch size, and the HSA queue aborts. All three guards skip softcap unless D is 128/256/512, and `ggml_cuda_get_best_fattn_kernel` never reads `logit_softcap`. The guards are in the shared CUDA/HIP kernels, so NVIDIA should hit the same `NO_DEVICE_CODE` (not run here), and an older mainline checkout of ours (`7c203670f`, March) has the same pattern, so it may be inherited. It also explains why no test caught it: the FLASH_ATTN_EXT eval loop skips softcap for every head size except 128.

Agreed on the fix shape: one "has code for this shape" predicate per kernel family (softcap head sizes, plus the WMMA ncols2 / ncols1*ncols2 / DKQ limits from the original #251), used by both the kernel guard and the selector, so it falls back or declines instead of picking a kernel that aborts. Happy to put that up as a PR with these cases as regression tests, and verify it here.

Cases and logs: https://github.com/apollo-mg/Project-Apollo/tree/main/data/receipts/tq251-rdna4

*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
