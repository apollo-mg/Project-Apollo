# RESULT: the #251 fix (shared "has code" predicates for the FA kernel guards, the MMA launcher and the selector) declines all 16 D=64-softcap cases cleanly, passes all 29 new WMMA-limit cases and the controls, and leaves the other 15,792 FLASH_ATTN_EXT cases exactly as they were on gfx1201

**Plan:** `PLAN_PR_TQ251.md` (`f5a495f0`, acceptance written before the fix was built). **Branch:** `fix/fattn-shape-predicates-251`
on `TheTom/llama-cpp-turboquant` `88675eabe` (the `feature/turboquant-kv-cache` head), commit `98110b379`, patch
`pr/0001-cuda-hip-fattn-selector-declines-shapes-whose-kernel.patch`. **Hardware:** RX 9070 XT (gfx1201), system ROCm, HIP
Release, `GGML_CUDA_DISABLE_GRAPHS=1`, 2026-12-16/17.

## Results

| | baseline (`88675eabe` + the #251 test cases) | fix |
|---|---|---|
| full FLASH_ATTN_EXT suite | 15,793 cases (the 16 aborting D=64-softcap ones excluded): 10,559 OK, 5,234 not supported, 0 FAIL, rc 0 | 15,837 cases, nothing excluded: 10,588 OK, 5,250 not supported, 0 FAIL, rc 0 |
| the 15,792 cases in both runs | - | **0 changed status** |
| D=64 + logit softcap 10 (16) | supported, abort in WMMA/TILE/VEC | **not supported** (declined by `supports_op`), no abort |
| D=128 8/9 queries, D=64 no-softcap controls | pass | pass |
| WMMA limits: GQA 2/3/5/9 x 8/9/16/17 queries x D 64/128 (29 new) | - | **29/29 pass** |
| support listing (`baseline_support.txt` vs `fix_support.txt`) | - | only the 16 D=64-softcap cases changed (SUPPORTED -> NOT SUPPORTED) |

Acceptance A1-A4 (`PLAN_PR_TQ251.md`): **all hold.** A4 is checked on the supported set and per-case outcomes; which kernel an
existing case runs on is not observable from test-backend-ops, but the selector returns its original pick whenever that pick
has code, which every case that passed on the baseline had.

## The WMMA fallback, demonstrated (local uncommitted edits, reverted after)

Current routing never yields a WMMA instance without code, so the 29 WMMA-limit cases do not exercise the fallback. With the
pre-`75a24b8f2` modulo rule restored in `ggml_cuda_fattn_mma_ncols2` (GQA 9 -> ncols2 1): GQA 3/5/9 x 9/16/17 queries x D 64/128
pass 24/24 (`pr/demo_modulo_with_fallback.txt`); with the selector's check also disabled, D=128 GQA 9 at 9 queries aborts with
`fattn-mma-f16.cuh:2459 ... flash_attn_ext_f16 has no device code` (rc 134, `pr/demo_modulo_without_fallback.txt`). The source was
restored to `98110b379` and rebuilt.

## Not covered here

NVIDIA paths (Turing/Ampere MMA, Volta, Pascal TILE/VEC) and CDNA/MFMA were not run: no such hardware in this session. The
launcher refactor keeps the original conditions in the same order (Volta modulo rule, GQA thresholds, the ncols1 ladder), and the
template instantiation set is unchanged, so other backends should behave identically except for shapes with no device code
there either (D=64 + softcap is declined on NVIDIA too, where it would also have hit NO_DEVICE_CODE); Tom's CI is the check.

**Merged (2026-12-18 01:43 UTC):** TheTom merged TheTom/llama-cpp-turboquant#436 into `feature/turboquant-kv-cache` (merge commit b4e2f1e60d).
