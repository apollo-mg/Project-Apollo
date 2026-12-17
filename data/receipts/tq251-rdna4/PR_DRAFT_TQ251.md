Fixes #251. Shared "has code for this shape" predicates for the FA kernels, used by the kernel guards, the MMA launcher and `ggml_cuda_get_best_fattn_kernel`, so `supports_op` no longer accepts a shape whose chosen kernel has no device code.

**Problem.** MMA, TILE and VEC skip a logit softcap unless D is 128/256/512, and the AMD WMMA MMA instances need `ncols1*ncols2 >= 16`, `ncols2 > 1` and `DKQ <= 128`, but the selector checked neither. On gfx1201, D=64 + softcap aborted with `NO_DEVICE_CODE` at every batch size (WMMA at 9 queries, TILE at 8 and at decode with GQA, VEC at decode without), while `supports_op` reported it supported.

**Change.**
- `fattn-common.cuh`: `ggml_cuda_fattn_softcap_has_code(D)` and `ggml_cuda_fattn_amd_wmma_has_code(DKQ, ncols1, ncols2)` (host + device constexpr); the MMA, TILE and VEC guards use them instead of repeating the literals.
- `fattn.cu`: the generic MMA launch path's `ncols2` choice (Volta modulo rule, otherwise the GQA thresholds) and its `ncols1` ladder move into host helpers (`ggml_cuda_fattn_mma_ncols2`, `ggml_cuda_fattn_mma_ncols`) that `switch_ncols2` / `switch_ncols1` and the selector both call. Same conditions in the same order, same set of template instances.
- `ggml_cuda_get_best_fattn_kernel` checks its pick with the same predicates (for WMMA, on the instance the launcher will pick). If only the WMMA instance is missing it falls back to TILE; otherwise it returns NONE, so `supports_op` declines and the op goes elsewhere.
- Tests: the D=64 softcap cases (D=64, GQA 9:1 at 1/8/9 queries and no-GQA decode; nh 1/4; prec f32/default), the D=128 8/9-query and D=64 no-softcap controls, and WMMA-limit cases (GQA 2/3/5/9 at 8/9/16/17 queries, D 64/128).

**Results on an RX 9070 XT (gfx1201), HIP Release, `GGML_CUDA_DISABLE_GRAPHS=1`:**

| | before (`88675eabe`) | after |
|---|---|---|
| D=64 + softcap, 16 cases | supported, abort (WMMA / TILE / VEC) | not supported, declined, no abort |
| D=128 8/9-query and D=64 no-softcap controls | pass | pass |
| new WMMA-limit cases | - | 29/29 pass vs CPU |
| full FLASH_ATTN_EXT suite | 10,559 OK / 5,234 not supported / 0 FAIL (16 aborting cases excluded) | 10,588 OK / 5,250 not supported / 0 FAIL, nothing excluded |
| the 15,792 pre-existing cases | - | 0 changed outcome; support listing differs only in the 16 softcap cases |

**The WMMA fallback, demonstrated.** Today's routing never produces a WMMA instance without code (the selector only takes WMMA with GQA >= 2 and D <= 128, and the AMD ncols ladder only yields 16/32/64), so the WMMA-limit cases above pass with or without the fallback. To show it working, I put the pre-`75a24b8f2` modulo rule back into `ggml_cuda_fattn_mma_ncols2` in a local, uncommitted edit (it sends GQA 9 to ncols2 = 1):
- with the fallback: GQA 3/5/9 at 9/16/17 queries, D 64/128, 24/24 pass (the selector falls back to TILE)
- with the fallback check disabled too: D=128, GQA 9, 9 queries aborts with `fattn-mma-f16.cuh:2459: ERROR: HIP kernel flash_attn_ext_f16 has no device code`, the original #251 failure

So the fallback is a guard against a future routing change rather than something current shapes reach.

Not run here: NVIDIA (Turing/Ampere/Volta MMA, Pascal TILE/VEC) and CDNA/MFMA. The launcher change keeps the original conditions in the same order and the same template instances, and the selector returns its original pick whenever that pick has code, so other backends should be unchanged except for shapes that had no device code there either: D=64 + softcap goes from a `NO_DEVICE_CODE` abort to declined on NVIDIA too, since the guards are shared. CI on NVIDIA is the real check.

Plan, logs and support listings: https://github.com/apollo-mg/Project-Apollo/tree/main/data/receipts/tq251-rdna4

*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
