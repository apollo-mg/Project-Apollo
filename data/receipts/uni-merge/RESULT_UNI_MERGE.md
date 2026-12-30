# Blending ten fine-tunes into Qwen 4 costs it some "I don't know" (thinking off), and thinking gives most of it back

2026-12-29. Prereg `PREREG_UNI_MERGE.md` (`fb8de6e2`, committed before the first row). inclusionAI `Uni-Merge-Qwen4-35B-A3B-General-10in1`, their imatrix Q4_K_M (both parts match the
publisher's sha256), on .73's two P100s, against the original Qwen4-35B-A3B under the same engine, build, library, flags, clocks, sampling and seeds. Prompts identical (hash `78ff2da9...`). 240 questions per arm, nothing unfinished.

| | blend, thinking off | original, off | blend, thinking on | original, on |
|---|---|---|---|---|
| invented things declined (of 100) | **89** | 98 | 98 | 100 |
| made up (of 100) | 11 | 2 | 2 | 0 |
| hard facts right (of 100) | 74 | 71 | 75 | 77 |
| easy facts right (of 40) | 35 | 34 | 34 | 36 |

Paired by question, blend minus original: declined, thinking off, **-0.09 [-0.16, -0.03]** (10 questions lost, 1 won, McNemar p = 0.012); thinking on -0.02 [-0.05, 0.00]; hard facts +0.03 [-0.06, +0.12] and -0.02 [-0.08, +0.04].

## Predictions

| # | claim | outcome |
|---|---|---|
| P1 (0.65) | declines less, thinking off, by 0.05 or more | **holds** (-0.09) |
| P2 (0.50) | thinking on, declines at least 0.95 | **holds** (0.98) |
| P3 (0.70) | knows no more (hard facts within 0.05) | **holds** (+0.03) |
| P4 (0.70) | thinks shorter | **holds**: median 142.5 tokens against 185; shorter on 163 questions, longer on 76; mean 212 against 297; longest 3,478 against 8,526 |

## How sure

- **The size depends on which copy of the original it is held against.** The registered pair is Unsloth's UD-IQ4_XS (98). Against the original's Q8_0 file (94; not registered, looked at afterwards) the drop is
  -0.05 [-0.12, +0.01], not resolved. 89 is below every run of the original we have in ordinary quants, thinking off (94 to 99; the prereg said 94 to 98), and level with Strata's Compact, an 11.5 GB build (88 to 91).
- Six of the ten lost questions are the opera kind (25 of the 100). One run per arm, one quant of the blend.
- **P4 and the page's C-Eval jump (59.8 to 76.1):** the blend does think shorter, which fits the guess that the original ran into the page's 8,192-token limit there. We did not run C-Eval; it stays a guess.
- Nothing here tests what the page claims to gain (security, coding, tools, Chinese, video).

## For use
Thinking on: about as careful as the original on this test. Thinking off: it makes things up more. The model page does not mention declining at all, and it reports only the tests that improved.

Files: `RESULT_UMQ_vs_Q4DB.json`, `RESULT_UMQV_vs_Q4DBV.json`, `state.log`, `raw/`, rows `../quant-abstention/raw/main_UMQ.jsonl`, `main_UMQV.jsonl`.
