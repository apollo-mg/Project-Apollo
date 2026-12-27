# Taking the rounding away from a model trained with rounding does nothing we can see: Gemma 4 12B QAT, 2026-12-27

Prereg: `PREREG_GEMMA_QAT.md` (Mark's question: could a model come to depend on the rounding it was trained with?). M1, 240 questions, thinking off, greedy, llama.cpp `42d85ab2d` on four P100s, where a dense model's products run on unrounded inputs. D equals Google's own Q4_0 GGUF in all 667 tensors.

| | easy right (40) | hard right (100) | invented declined (100) |
|---|---|---|---|
| A ordinary, BF16 | 34 | 31 | 69 |
| B ordinary, Q4_0 | 28 | 21 | 60 |
| C QAT weights, BF16 | 31 | 26 | 69 |
| D QAT weights, Q4_0 (Google's file) | 31 | 26 | 68 |

Paired differences, 95 % bootstrap:

| | hard right | invented declined |
|---|---|---|
| **D - C** (rounding the QAT weights) | **0.00 [-0.06, +0.06]** | -0.01 [-0.06, +0.04] |
| **B - A** (rounding the ordinary weights) | **-0.10 [-0.17, -0.03]** | -0.09 [-0.16, -0.02] |
| C - A (the QAT training itself) | -0.05 [-0.13, +0.02] | 0.00 [-0.05, +0.05] |
| D - B (Google's file against plain rounding, same size) | +0.05 [-0.03, +0.13] | +0.08 [+0.01, +0.15] |

- **No dependence on the rounding.** C and D score the same: rounded or not, the QAT weights are equally good here. More precision neither hurt nor helped. A true difference under about 6 points would not show.
- **The training did its job against ordinary rounding.** Rounding the ordinary weights to the same format costs 10 hard facts, 6 easy ones and 9 declined; rounding the QAT weights costs nothing.
- **Not free, but not shown either:** the QAT weights are 5 hard facts below the ordinary BF16 model, inside the noise.
- B is a plain `llama-quantize` Q4_0 with no importance matrix, the weakest usual way to make a 4-bit file. The comparison says nothing about better 4-bit files.

## Predictions

| | | outcome |
|---|---|---|
| Q1 (0.55) KL(A, D) below KL(A, C) | +0.023 [-0.035, +0.075] | undecided, and see below |
| Q2 (0.85) KL(A, D) below KL(A, B) | D is farther, +0.245 [+0.049, +0.447] | **fails**, on text that turned out unfit |
| Q3 (0.85) perplexity of B above A | 1216 against 401 | holds |
| Q4 (0.80) hard facts D within 5 of C | 0 | holds |
| Q5 (0.60) declined, D within 5 of A | -1 | holds |
| Q6 (0.30) B loses hard facts against A | -10, interval below 0 | holds, against my odds |

## Part 1 was the wrong instrument

I planned the word-by-word comparison on raw wikitext. This chat model reads raw text very badly: perplexity 401 for the ordinary BF16 model (C 284, D 302, B 1216), and the four versions share the top word on only 43 to 45 % of positions. At that level the distances say how each one is lost, not how close it is to the original. A likely reason
is that the text comes without the chat format; that was not tested. The same comparison on the model's own chats is the right one, and is planned as an addendum. The M1 result does not lean on Part 1.

Answers cut off at 1,024 tokens: four in B (all loops or arguing with itself), one in C, none in A and D. Files: `RESULT_part1.json`, `RESULT_GQ*_vs_GQ*.json`, `state.log`; rows `quant-abstention/raw/main_GQ{A,B,C,D}.jsonl`.
