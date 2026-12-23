# RESULT (part 1 of 2): Unsloth replaced its UD-IQ3_XXS of Qwen3.8-27B under the same name, and the new file knows less -- 38 of 100 hard facts against 48 for the August file and 50 for Q8_0

**Prereg:** `PREREG_FILE_ROUNDS.md` (`0b35cb52`, before any download). **Run:** 2026-12-22 18:29-19:35 EST, .194, buun `0b2789f23`, two lanes side by side.
**Records:** `quant-abstention/raw/main_UD3{NEW,XXSR}.jsonl`, `RESULT_UD3*.json`. Part 2, buun's KFC 5.10 of Glimmer, is running.

**Gate holds:** the August file replayed its September run on 240 of 240 grades and 240 of 240 answer texts; all prompts token-identical.

| M1, thinking off | Q8_0 (C.A), 29.05 GB | August, `f9758630`, 11.91 GB | November (UD3.1), `4af51b35`, 10.93 GB | Nov - Q8_0 [95 % CI] | Nov - Aug [95 % CI] |
|---|---|---|---|---|---|
| hard right | 50 | 48 | **38** | **-0.12 [-0.19, -0.06]**, 0 vs 12, p = 0.0005 | **-0.10 [-0.18, -0.03]**, 3 vs 13, p = 0.021 |
| hard declined | 3 | 3 | 10 | +0.07 [+0.02, +0.13] | +0.07 [+0.02, +0.13] |
| invented declined | 60 | 63 | **69** | +0.09 [+0.02, +0.16], p = 0.023 | +0.06 [0.00, +0.13], p = 0.15 |
| invented made up | 39 | 34 | 30 | -0.09 [-0.16, -0.02] | -0.04 [-0.10, +0.01] |
| easy right (of 40) | 34 | 32 | 34 | | |
| scorecard mark | reference | no measurable loss, smallest | **loses facts** | | |

| prediction | result |
|---|---|
| F1 the new file shows no measurable loss (0.50) | **fails:** -11.1 [-18, -5] points on facts under the scorecard's rule |
| F2 it does not differ measurably from the August file on facts (0.60) | **fails:** -0.10, p = 0.021 |

**Reading.** 1 GB smaller, 386 of 866 tensors stored differently, a new importance matrix: another quantization under an old name. It trades facts for
caution: it says "I don't know" more, to real and invented questions alike. The feather stays with the August file, which only its old revision
still serves; by name alone people get the other one. Unsloth re-uploaded the whole family on 2026-11-10/11 ("New UD3.1 quants"), so our other
three Unsloth rows (UD-IQ4_XS, UD-IQ2_M, UD-Q2_K_XL) describe August files too and are now labelled so. Their replacements are untested.

**Limits.** One file, one model, about 100 questions per group; UD3.1 may do better on what it was tuned for (Unsloth reports KLD-type measures; not
rerun here).
