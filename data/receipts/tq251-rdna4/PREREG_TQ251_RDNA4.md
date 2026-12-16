# Pre-registration: do TheTom's simulated #251 cases hold on real RDNA4? (2026-12-16, before any run)

**Why:** TheTom on `TheTom/llama-cpp-turboquant#251` (12-16, comment 7772678010) ran the host kernel selector at `88675eabe`
with simulated RDNA3/4 devices (no AMD hardware): with masked f16, D=128, 512 KV and no bias, a 9:1 GQA ratio goes from TILE
at 8 queries to WMMA `(8,8)` at 9; and with D=64 and `logit_softcap=10` at 9 queries the selector still reports support while
WMMA, TILE and VEC all rule the case out. He asks for the selector to decline that case and share the WMMA shape check with
the launcher. Mark (12-16): "Let's see what we can figure out for Tom here on the 9070."

**Prior art checked:** `ledger_precheck.py "turboquant fattn selector wmma rdna4 softcap"` -> `hip_rdna4/GQA_NCOLS2_RDNA4.md`
(08-02: the 9:1 modulo route to a missing WMMA `ncols2=1` instance, 47 `no device code` cases, fixed by revert), and
`rdna4-i280/RESULT_I280_RDNA4.md` (`supports_op` over-claiming on an aborting head size). **What this adds:** the two cases Tom
derived by simulation, run on gfx1201 at the commit he simulated.

## Setup

RX 9070 XT (gfx1201), system ROCm (hip-runtime 10.2), `88675eabe` in its own worktree, `-DGGML_HIP=ON -DGPU_TARGETS=gfx1201
-DGGML_HIP_GRAPHS=ON` Release; `tq251_tests.patch` adds 20 FLASH_ATTN_EXT cases at the top of the eval list (no code change):
GQA {9,1}, KV 512, mask, f16 K/V, nh {1,4} x prec {F32, DEFAULT} x five shapes -- D=128 nb 8 and nb 9 (softcap 0), D=64 nb 9
softcap 10 (the suspect), and two one-change controls (D=64 nb 8 softcap 10; D=64 nb 9 softcap 0). Run with
`GGML_CUDA_DISABLE_GRAPHS=1` (the separate graph-capture abort), first `support` mode (what `supports_op` claims), then `test`
mode one case group at a time so an abort names its case.

## Predictions

| # | prediction | p |
|---|---|---|
| T1 | the D=128 nb 8 and nb 9 cases pass (the 9:1 route is fixed at this commit) | 0.85 |
| T2 | `supports_op` claims the D=64 / softcap 10 / nb 9 case is supported | 0.8 |
| T3 | in test mode that case aborts or reports `no device code`, not a numeric FAIL | 0.65 |
| T4 | both controls pass | 0.8 |

If T3 holds, the next step is a selector fix (decline what no AMD kernel can run, sharing the WMMA shape check with the
launcher) with these cases as its regression tests, offered to Tom as a PR only with Mark's OK.
