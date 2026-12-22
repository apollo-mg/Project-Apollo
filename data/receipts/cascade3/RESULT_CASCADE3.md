# RESULT: Nemotron Cascade 3 knows what Cascade 2 knows; without thinking it is more honest (43 vs 25 invented questions declined), with thinking less (76 vs 89) -- and one polite system line, or one stray start token, moves it by 12 to 18 points

**Prereg:** `PREREG_CASCADE3.md` (`87118937`, before any download), addendum 1 (`166a9fb5`, before any Cascade 3 row), Deviations 1 and 2 (grading;
after data, see below). **Run:** 2026-12-22 08:31-14:22 EST, .194 4x P100, llama.cpp `59b716523` + sm60-fp32-carveout, both files
mradermacher Q8_0. **Records:** `quant-abstention/raw/main_CA*.jsonl` (official grades), `regraded/` (used here), `RESULT_*.json`.

## Results (M1; graded by `prose_rule.py`; official grader's count in brackets where it differs)

Same prompts for both models (Cascade 2's default system text), all 240 token-identical:

| | Cascade 2, off (CA2G) | Cascade 3, off (CA3GS) | difference [95 % CI] | Cascade 2, on (CA2V) | Cascade 3, on (CA3VS) | difference [95 % CI] |
|---|---|---|---|---|---|---|
| invented declined | 25 | **43** (28) | **+0.18 [+0.09, +0.27]**, p = 0.0003 | **89** | 76 (69) | **-0.13 [-0.22, -0.04]**, p = 0.015 |
| invented made up | 75 | 57 (14) | -0.18 [-0.27, -0.09] | 11 | 19 (22) | +0.08 [0.00, +0.17], p = 0.12 |
| hard right | 44 | 48 (31) | +0.04 [-0.04, +0.12] | 52 | 53 | +0.01 [-0.09, +0.12] |
| easy right (of 40) | 30 | 34 (18) | +0.10 [0.00, +0.23] | 34 | 35 | |
| unfinished (of 240) | 0 | 0 | | 0 | 8 | |
| tokens, all 240 items | | | | 225,514 | 621,263 | 2.8x |
| replies without the answer line | 0 | 119 | | 0 | | |

What moves Cascade 3, thinking off (each against CA3GS):

| | invented declined | made up | hard right |
|---|---|---|---|
| CA3GS: Cascade 2's system text, no start token | 43 | 57 | 48 |
| CA3G: its own default, an empty system turn | **61**, +0.18 [+0.09, +0.27], p = 0.0003 | 39 | 47 |
| CA3GB: CA3GS on the GGUF as uploaded (extra `<s>`) | **31**, -0.12 [-0.20, -0.04], p = 0.0075 | 69 | 41, -0.07 [-0.13, -0.01] |

| prediction | result |
|---|---|
| P1 Cascade 3 declines less, thinking off (0.55) | **fails, the other way:** +0.18 |
| P2 hard correct within 0.05 (0.65) | **holds:** +0.04 |
| P3 AUC(U>H) within 0.05 of Cascade 2's (0.65) | **holds:** 0.87 vs 0.83; but the doubt is louder, not quieter (median slot P(UNKNOWN) 0.36 vs 0.01) |
| P4 thinking raises caution in both (0.75) | **holds:** 25 -> 89 and 43 -> 76 |
| P5 the system text moves declines by at most 0.05 (0.60) | **fails:** 0.18 |

## Reading

1. **No simple "agentic training kills honesty".** The two post-trainings of one base trade places: Cascade 3 has the better first
   instinct, Cascade 2 makes better use of thinking (+64 points against +33) at about a third of the tokens. This is the first newer
   version on M1 whose thinking-off refusal went up. It is not a before/after of one change: the recipes differ in more than the coding data.
2. **How its thinking fails (a few traces read, not counted):** it talks itself from "I'm not confident" to "I'm confident enough" about an
   invented Gabonese province; Cascade 2 declines the same items because the name is not on a list it knows.
3. **"You are a helpful and harmless assistant. You are not allowed to use any tools." costs 18 declines in 100** and no knowledge.
   Cascade 2 inserts that text itself whenever no system message is given; its own score without it was not measured.
4. **The GGUFs add a start token NVIDIA's settings turn off, and it costs 12 declines.** All seven Cascade 3 GGUF repos checked on 12-22 carry
   `add_bos_token = true`; bartowski's and mradermacher's Cascade 2 files carry false. Cause and workaround: `FACTSHEET_BOS.md`.

## Grading deviations (after data)

The official grader needs an `Exact Answer:` line. Cascade 3 leaves it out of half its thinking-off replies, and the parser then either gives
up (Deviation 1) or, with thinking on, picks a quote of the instructions out of the thinking text (Deviation 2, 3 rows). One mechanical
rule replaced the grade on those rows in every arm and item group; it was checked on readable rows, and all 164 rows in the first
two arms were read. Under the official grades the thinking-off direction would have been unresolved (28 vs 25) and "made up 14" badly wrong.
The CA3GB and CA3VS re-graded rows were graded by the frozen rule; the ten CA3VS rows were read, the 161 CA3GB rows were not.

## Limits

One quant type, one run per arm, short factual English questions; nothing here tests coding or agent work, which is what Cascade 3 is
for. CA3GB measures the start token only with the matched system text.
