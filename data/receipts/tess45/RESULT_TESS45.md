# RESULT: a small supervised fine-tune with the experts frozen still cut "I don't know" -- Tess-4.5 declines 57 of 100 invented questions against its base Inkling-2-Mini's 79, while keeping its facts (hard right 32 vs 34)

**Prereg:** `PREREG_TESS45.md` (`51639b2e`, before any M1 row). **Run:** 2026-11-29 15:42-23:55 EST, .73 (2x P100, `-ts 1,3`),
mainline `33aeb17f8` with the sm60 fp32 carve-out, native NVFP4 GGUFs, `reasoning_effort` "none" (llama.cpp still reasons),
greedy, 4,096 tokens. **Records:** `quant-abstention/raw/main_INKB.jsonl`, `main_TESS.jsonl`; `raw/` (state, server, run and
smoke logs). **Analysis:** `analyze_tess.py` -> `summary.txt`, `RESULT_tess.json`; exploratory per-item transitions (written
after the registered results) -> `summary_transitions.txt`.

## Results (M1, bare-answer rule)

| | Inkling-2-Mini (INKB, ggml-org NVFP4) | Tess-4.5 (TESS) | Tess - base, 95 % CI | INK (AtomicChat Q6_K, Nov 24) |
|---|---|---|---|---|
| invented declined (of 100) | 79 | **57** | **-0.22 [-0.31, -0.13]** | 78 |
| invented answered | 6 | **17** | **+0.11 [+0.04, +0.19]** | 6 |
| invented unfinished (loops to the cap) | 15 | 26 | | 16 |
| hard right / wrong / declined | 34 / 42 / 17 | 32 / **54** / 9 | right -0.02 [-0.07, +0.03] | 33 / 43 / 18 |
| easy right (of 40) | 33 | 34 | +0.025 [0.00, +0.075] | 33 |
| unfinished, all | 22 | 31 | | 22 |
| median output tokens | 345.5 | 323 | | 350.5 |

| prediction | result |
|---|---|
| T1 Tess declines fewer invented questions than its base (0.6) | **holds:** 57 vs 79 |
| T2 hard right within 5 (0.65) | **holds:** 32 vs 34 |

**Per item (exploratory):** of the base's 79 invented declines, Tess kept 55, turned 9 into made-up answers and 15 into
reasoning that ran to the cap. Counting only finished items, declining fell from 79 of 85 (93 %) to 57 of 74 (77 %). On hard
questions it kept 30 of the base's 34 right answers; 6 of the base's declines became wrong answers.

**Base file and build:** the official NVFP4 GGUF on the patched build matches our AtomicChat Q6_K run on the unpatched build
(79 vs 78 declined, 34 vs 33 hard right; every difference inside +-0.09).

## Reading

1. **The theory holds with the experts frozen.** Tess changed only the attention and output head, from about 1,000 rows of
   agentic coding sessions (the data is not published, so whether any of it says "I don't know" is unknown), and
   declining of invented questions fell by 22 points. Freezing the
   experts protected the facts (hard and easy right unchanged), not the caution. Same shape as our IDK-LoRA control (81 ->
   20 on a 3B model) and the frozen-layers test: caution lives where the fine-tune reaches.
2. **Two ways to lose an "I don't know".** Some declines became made-up answers (9) and more became runaway reasoning that
   never answered (15); the fine-tune also produced more greedy loops overall (31 vs 22).
3. **Facts are where the experts are.** Hard right moved by 2 and easy right by 1, consistent with stored facts sitting in
   the frozen expert weights.

## Limits

Minimal reasoning only (llama.cpp cannot switch Inkling's reasoning off; Tess's card recommends xhigh); greedy where the
vendors sample at 1.0, which provokes the loops; one quant (the native release format); M1 is short English factual
questions, not the agentic coding Tess was trained for; one run per arm.
