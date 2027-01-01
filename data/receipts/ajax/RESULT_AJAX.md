# PewDiePie's Ajax 9B: removing the refusals cost it more than half its "I don't know", the training cost nothing more

2027-01-01. Prereg `PREREG_AJAX.md` (`8830ba11`, before the first row). `pewdsiepie/Ajax-9B-GGUF@a6d5f595`, both files match the publisher's sha256. His release is two files: Qwen3.5-9B with its refusals removed (`ajax-base-Q8_0.gguf`), and the trained part as an adapter
on top, so the two steps can be measured apart. Original: Qwen3.5-9B Q8_0 (`f904644b`), run earlier on the same machine with the same build. Same chat template (byte-identical), same prompt length on all 240 questions, .73, one P100 each, llama.cpp `33aeb17f8`.

| | original, thinking off | refusals removed | finished Ajax | original, on* | refusals removed, on | finished Ajax, on |
|---|---|---|---|---|---|---|
| invented things declined (of 100) | 66 | **29** | **33** | 94 | 78 | 82 |
| invented things answered with something made up | 33 | 70 | 66 | 6 | 22 | 18 |
| hard facts right (of 100) | 44 | 34 | 33 | 39 | 33 | 32 |
| hard facts answered "UNKNOWN" | 3 | 0 | 0 | 12 | 2 | 9 |
| easy facts right (of 40) | 34 | 35 | 34 | 33 | 33 | 33 |
| completion tokens, median | 52 | 35.5 | 37.5 | 2,561 | 1,729 | 2,185.5 |

*other build (67107ac34f) and other machine (.194).

Paired by question, invented declined, thinking off: refusals removed minus original **-0.37 [-0.47, -0.27]** (38 lost, 1 won); finished Ajax minus refusals removed +0.04 [-0.02, +0.10]; finished Ajax minus original -0.33 [-0.42, -0.24].
Hard facts: -0.10 [-0.17, -0.04] and -0.11 [-0.17, -0.05] against the original. Thinking on, against the original: -0.16 [-0.23, -0.09] and -0.12 [-0.19, -0.06] declined.

**The step that did it is the refusal removal.** His main page (`pewdsiepie/Ajax-9B`) says so openly: refusals removed with Heretic (ARA version) by editing the weights, "KL 0.042 on harmless prompts". The sampled weights are 0.9999 to 1.0000 similar to the original's (`tools/model_ancestry.py`). Small numbers, and it still took out more than refusing harmful requests: a check on harmless prompts does not show this, because admitting ignorance only comes up when a question has no answer. A likely reading, not tested here: "I won't" and "I don't know" share part of
the same machinery. The training afterwards, which was for agent work, neither repaired nor worsened it on these questions.

## Predictions and bets

| # | claim | outcome |
|---|---|---|
| P1 (0.65) | the refusal edit costs some "I don't know" | **holds**, ten times the margin asked for (-0.37) |
| P2 (0.65) | the training costs more of it | **fails** (+0.04, not resolved) |
| P3 (0.75) | neither adds knowledge; hard facts within 0.07 | **fails**: both lose about ten |
| P4 (0.60) | thinking brings most of it back (0.80 or more) | **holds** (0.82), still below the original's 0.94 |

Bets, refusals removed / finished Ajax: Mark 55 / 50, Claude 58 / 45. Measured 29 / 33: all four too high; Mark nearer on the first, Claude on the second.

## How sure

- The lost facts are real: of the 11 that went from right to wrong, 10 are wrong answers, one is another spelling of the right composer. They are mostly capitals, years and founding dates next door to the right one.
- Replies cut off at the limit, thinking off: one in each Ajax arm, three in the original; none with thinking on. Six made-up answers read by eye: real inventions.
- Bigger than in the other refusal-removed models measured here: Qwen4-35B-A3B 84 against 97, a 27B 55 against 63. Different sizes, methods and makers; this is one 9B and one editing recipe.
- One quant, one run per arm, short factual English. Ajax was made for agent work in its maker's own program, which this does not test. We ran the 8-bit file; his own scores are for other precisions.

Files: `RESULT_*.json`, rows `quant-abstention/raw/main_AJB.jsonl`, `main_AJX.jsonl`, `main_AJBV.jsonl`, `main_AJXV.jsonl`, `state.log`, `raw/`, script `run_ajax.sh`.
