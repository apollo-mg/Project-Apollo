# Plan and acceptance criteria for the #251 fix PR (2026-12-16 ~22:00 EST, before the fix is built)

**Asked by TheTom** (#251, comment 7788691855): a focused PR against `feature/turboquant-kv-cache`; shared shape checks in
selection and launch; carry over the failing D=64 softcap cases plus the D=128 8/9-query and D=64 no-softcap controls; show
support-mode and executed test results (a shape no kernel can run must be declined by `supports_op`; a shape that stays
supported must match the CPU); cover the original WMMA instance limits; keep the existing TurboQuant FA cases green.

## Change (one branch on `88675eabe`, the branch head)

1. `fattn-common.cuh`: host+device `constexpr` predicates for "this kernel family has code for this shape":
   softcap head sizes (128/256/512, as the MMA, TILE and VEC guards hard-code today) and the AMD WMMA instance limits
   (`ncols1*ncols2 >= 16`, `ncols2 > 1`, `DKQ <= 128`).
2. The three kernel guards call those predicates instead of repeating the literals (no behaviour change).
3. The MMA launcher's `ncols2` / `ncols1` choice moves into host helpers that both the launcher and the selector call.
4. `ggml_cuda_get_best_fattn_kernel` checks its choice against the predicates (with the launcher's own `ncols` for MMA) and
   falls back MMA -> TILE -> VEC -> NONE, so `supports_op` declines what no kernel can run.
5. Tests: the 20 + 4 cases from `tq251_tests.patch` moved into the FLASH_ATTN_EXT section, plus WMMA-limit cases (odd and
   even GQA ratios at the 8/9 and 16/17-query edges, D=64 and D=128).

## Acceptance (all on the RX 9070 XT, gfx1201, `GGML_CUDA_DISABLE_GRAPHS=1`)

| # | criterion |
|---|---|
| A1 | every D=64 + softcap case: `supports_op` says NOT supported, and test mode skips it (no abort) |
| A2 | every control and WMMA-limit case: supported and passes against the CPU |
| A3 | the full existing FLASH_ATTN_EXT suite (15,793 cases, the D=64-softcap ones excluded on the baseline) has no FAIL and no abort, and no case the baseline supported becomes unsupported |
| A4 | the kernel each existing case runs on is unchanged, except where the old choice had no code (checked by comparing the baseline's and the fix's support listings: the same supported set) |

A4 is the strongest check available here for "no behaviour change elsewhere": NVIDIA paths (Turing/Volta MMA) cannot be run on
this hardware and are stated as such in the PR.
