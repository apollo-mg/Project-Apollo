# RESULT: Unsloth replaced its UD-IQ3_XXS of Qwen3.8-27B under the same name, and the new file knows less -- 38 of 100 hard facts against 48 for the file it replaced and 50 for Q8_0

**Prereg:** `PREREG_FILE_ROUNDS.md` (`0b35cb52`, before any download). **Run:** 2026-12-22 18:29-19:35 EST, .194, buun `0b2789f23`, two lanes side by side.
**Records:** `quant-abstention/raw/main_UD3{NEW,XXSR}.jsonl`, `RESULT_UD3*.json`. Part 2, buun's KFC 5.10 of Glimmer, is at the end.

**Gate holds:** the first version replayed its September run on 240 of 240 grades and 240 of 240 answer texts; all prompts token-identical.

| M1, thinking off | Q8_0 (C.A), 29.05 GB | first version, `f9758630`, 11.91 GB | current, since 2026-08-19, `4af51b35`, 10.93 GB | current - Q8_0 [95 % CI] | current - first [95 % CI] |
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
| F2 it does not differ measurably from the first version on facts (0.60) | **fails:** -0.10, p = 0.021 |

**Reading.** 1 GB smaller, 386 of 866 tensors stored differently, a new importance matrix: another quantization under an old name. It trades facts for
caution: it says "I don't know" more, to real and invented questions alike. The feather stays with the first version, which only its old revision
still serves; by name alone people get the other one.

**What changed (headers only; `bits_by_layer.py`, `.txt`).** The first version spends about 3.4 bits on every layer and used a 45-chunk importance matrix. The
current one averages 3.1 bits and is uneven: layers 8 to 19 average 2.3, the worst layer 1.9, the last layers 4 or more; its matrix has 1,251 chunks.
Across the 18 files of this model under 5 bits that we have scored, facts kept follow the **mean** bits most closely (rank correlation 0.88; the worst layer
0.65, layers 8 to 19 0.71). At 3.1 bits a loss of about 11 points is what the other files show too, so the smaller budget is enough to explain
this result. The scatter at one budget (3.4 to 3.5 bits: -1, -1, -6, -9) leaves room for the importance matrix or the allocation, but it is about the
size of one file's error bar; these files cannot separate the two. More calibration text does not track facts kept: 45 chunks -1 and -14, 10,027 chunks -6, -9 and -15.

**Correction (2026-12-22, about an hour after this page and the site went out).** The first version dated the replacement to November, inferred from the
title of a November commit ("New UD3.1 quants"). The file's own history (`unsloth_history.txt`) says 2026-08-19; the November upload replaced
UD-IQ4_XS and UD-Q2_K_XL. Our rows for those two are the 2026-08-19 files, and UD-IQ2_M is the first version. No score changed.

**Limits.** One file, one model, about 100 questions per group; UD3.1 may do better on what it was tuned for (Unsloth reports KLD-type measures; not
rerun here).

## Part 2: buun's EXL3-KFC 5.10 of Muse Glimmer 1.5 (MG15K5G, 2026-12-22 19:35-21:16 EST, buun `130974ea0`, effort low)

| of 100 (easy: of 40) | Meta INT4-Q4_K, mainline (MG15G) | same file on buun (MG15BG) | KFC 3.35 | KFC 4.35 | **KFC 5.10** | 5.10 - MG15G [95 % CI] | 5.10 - MG15BG |
|---|---|---|---|---|---|---|---|
| hard right | 70 | 71 | 72 | 75 | **74** | +0.04 [-0.03, +0.11] | +0.03 [-0.04, +0.10] |
| invented declined | 74 | 76 | 82 | 83 | **81** | +0.07 [+0.01, +0.13], p = 0.065 | +0.05 [-0.01, +0.11] |
| easy right | 37 | 37 | 36 | 37 | 36 | | |
| decode, tok/s, 4x P100 | 14.15 | 12.99 | 6.58 | 6.73 | **6.54** | | |

| prediction | result |
|---|---|
| F3 no measurable loss against Meta's file (0.90) | **holds** |
| F4 declines within 5 points of KFC 4.35 (0.65) | **holds:** 81 vs 83 |

**Reading.** More bits buy nothing measurable here: 3.35, 4.35 and 5.10 bpw answer alike, at the same half speed. 14.3 GB does what 19.8 GB does, so the smallest one
keeps the feather. All three decline 5 to 7 more invented questions than Meta's file on the same engine; taken together (exploratory, mean of the three per question,
bootstrap over questions) +6.0 points [+0.3, +12.0], hard facts +2.7 [-2.7, +8.3]. That difference could be Meta's file as much as buun's: there is no full-precision reference in this comparison.
