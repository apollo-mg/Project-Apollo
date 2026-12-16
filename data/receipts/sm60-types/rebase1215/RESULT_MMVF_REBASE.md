# RESULT: PR #145 is superseded on buun's current master -- merged or put first on Pascal, it changes Flash-Next decode by 0.01-0.02 % (25.09-25.10 tok/s, identical greedy text), master's own short-row kernels are faster on 5 of 6 shared kernel shapes, and master alone now decodes this model 34 % faster than October's baseline (18.78 -> 25.10 tok/s); also, master does not compile for sm_60 without a one-line-per-call fix

**Prereg:** `PREREG_MMVF_REBASE.md` (`1059aa7e`; Addendum 1 `b8ae38e9`, the sm_60 build fix, before any measurement).
**Run:** 2026-12-15 20:36-20:59 EST, .194 (4x P100, 150 W, 1063 MHz read back), static sm_60 builds of buun master `1da5c65a2`
(BASE) and BASE + the rebased PR + an experiment-only switch (MERGED), both with `sm60_buildfix.patch`; model GSQ-RCO IQ3_XXS
Flash-Next, the October files copied back from the NAS and hash-verified (`copy.log`). Raw: `raw/` (`decode.jsonl`,
`test_*.txt`, `perf_*.txt`, server logs, `run.log`, `analysis.txt`). .194 powered off after (0 compute processes).

## Results

| config | meaning | correctness (float MUL_MAT / MUL_MAT_ID / MUL_MAT_VEC_FUSION) | decode, median pass 2 (12 rows) |
|---|---|---|---|
| A | master | 1235/1235 | 25.094 tok/s |
| M | master + PR, master's kernels first | 1304/1304 | 25.097 (M/A 1.0001) |
| P | master + PR, PR's kernel first on Pascal | 1304/1304 | 25.100 (P/A 1.0002) |

Greedy text identical across every pair of servers and configurations (6/6 prompts each). For scale: October, same host,
model, flags and clocks: base `ab22bc538` 18.78, with the PR 20.90.

**Kernel timings** (`test-backend-ops perf`, one card; the PR's seven shapes exist only in the MERGED binary's test list, so
they compare M with P; the three common quantized shapes are identical in A, M and P):

| shape | M (master's path) | P (PR's path) | P vs M |
|---|---|---|---|
| f16, m 10240, n 1, k 320 | 19.3 us | 27.6 us | 0.70x |
| bf16, m 10240, n 1, k 320 | 23.2 | 27.5 | 0.84x |
| f32, m 10240, n 1, k 320 | 27.9 | 28.2 | 0.99x |
| f16, m 4096, n 1, k 448 | 12.3 | 14.6 | 0.84x |
| f16, m 32000, n 2, k 192 | 47.0 | 73.5 | 0.64x |
| bf16, m 8192, n 8, k 640 | 116.2 | 106.4 | **1.09x** |
| f16, m 4096, n 1, k 4096 (long row, control) | 73.5 | 73.6 | 1.00x |

## Predictions

| # | prediction | p | result |
|---|---|---|---|
| C1 | every filtered correctness case passes for M and P | 0.85 | **holds** (1304/1304 each) |
| R1 | M/A >= 1.02 | 0.3 | **fails** (1.0001) |
| R2 | P/A >= 1.02 | 0.35 | **fails** (1.0002) |
| R3 | 0.985 <= M/A <= 1.015 | 0.55 | **holds** |

**Reading (fixed in advance): superseded for this model -- recommend closing, with the kernel table as context.**

## What this means

1. **The idea landed upstream in a better form.** Master's own warp-per-row kernel beats the PR's on five of six short shapes
   on a P100 (up to 1.56x on f16 k=192), and the PR is ahead only at eight tokens on a 640-wide BF16 row (1.09x).
2. **The October win now comes from elsewhere.** Decode is the same whichever short-row path runs, and the greedy text is
   identical even with the PR's kernel forced first, which a different reduction order would usually change. So on today's
   master, Flash-Next's decode most likely no longer reaches the mmvf short-row path at all: the hyper-connection math that was
   October's 3x kernel win is served by master's fused hyper-connection kernels (Astra's December list). That is an inference
   from identical output and speed, not a profile.
3. **buun's master got much faster on Pascal on its own:** 25.10 tok/s against October's 18.78 base, +34 %, on the same box,
   model, flags and clocks.
4. **A Pascal build break to report:** master `1da5c65a2` stops compiling for sm_60 in `fitq.cu` (`__dp4a`, sm_61+, 12 calls, no
   guard, added in `0aafbd62f`); `ggml_cuda_dp4a` from `common.cuh` fixes it (`sm60_buildfix.patch`).

## Limits

One model and host at short context; other models with short float rows (F32 gates, thin projections) could still reach the
PR's extra coverage (rows 1,024-1,536, MUL_MAT_ID, fused gates), and those were not measured end to end.

## Addendum (2026-12-15 21:10 EST): the build break is fixed upstream

buun pushed `8c6a0ab8b` ("cuda: use ggml_cuda_dp4a in fitq.cu to restore sm_60 (P100) builds") after Mark reported it on Discord.
Its code is identical to `sm60_buildfix.patch` (the same 12 call sites; only a comment differs), and the one other commit since
`1da5c65a2` (`5bc109f9f`) is a chat-template change, so these results stand for master at `8c6a0ab8b`.
