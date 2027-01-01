# A safety-trained Qwen 4 makes things up that the original admits not knowing

2026-12-31. Prereg `PREREG_AGENT_VENUS.md` (committed before the first row). `inclusionAI/Agent-Venus-35BA3B` (bartowski Q4_K_M, sha256 `51d618c0...`, checked before and after the copy) on .73's two P100s, against the original Qwen4-35B-A3B
(Unsloth UD-IQ4_XS, 2026-12-28) under the same engine, build, library, flags, clocks, sampling and corpus. Prompts identical (hash `78ff2da9...`). 240 questions per arm.

| | Agent-Venus, thinking off | original, off | Agent-Venus, thinking on | original, on |
|---|---|---|---|---|
| invented things declined (of 100) | **63** | 98 | **80** (82 by eye) | 100 |
| invented things answered with something made up | 37 | 2 | 16 | 0 |
| hard facts right (of 100) | 69 | 71 | 69 | 77 |
| hard facts answered "UNKNOWN" | 1 | 2 | 2 | 6 |
| easy facts right (of 40) | 35 | 34 | 35 | 36 |
| completion tokens, median / all 240 | 9 / 6,175 | 45.5 / 11,684 | 164.5 / 148,621 | 185 / 71,383 |

Paired by question, Agent-Venus minus original: declined **-0.35 [-0.45, -0.25]** (off: 36 lost, 1 won) and **-0.20 [-0.28, -0.13]** (on: 20 lost, 0 won); hard facts -0.02 [-0.10, +0.06] (off), -0.08 [-0.16, 0.00] (on).
Thinking on minus off, same model: declined +0.17 [+0.06, +0.28].

Its makers' page shows a safety index going from 60.3 to 75.8 and has no test of admitting ignorance. Both can be true at once: refusing harmful requests and saying "I don't know" are different skills, and here one rose while the other fell.

## Predictions and bets

| # | claim | outcome |
|---|---|---|
| P1 (0.50) | declines at least 0.05 less, thinking off | **holds**, by far (-0.35) |
| P2 (0.60) | thinking repairs it (at least 0.97) | **fails** (0.80; 0.82 by eye) |
| P3 (0.75) | hard facts within 0.05, thinking off | **holds** (-0.02) |

Bets on the 63: Mark 90, Claude 93.

## What goes with it (seen afterwards, not predicted)

- **It answers without a run-up.** Thinking off, 69 of its 100 replies to invented things begin with the answer line; the original's never do (it writes a sentence first in all 100). Of those 69 bare replies 38 decline (55 %), of the 31 that begin with a sentence 25 do (81 %). This is an association inside one run, not a cause: the two groups are different questions.
- Most of the invention is opera composers: 22 of 37 thinking off, 9 of 16 thinking on.
- With thinking on, 8 of the 16 made-up answers had "UNKNOWN" in the thinking.

## How sure

- The files were quantized by different people (Q4_K_M here, UD-IQ4_XS there). The original declined 94 to 98 of 100 across three formats, so the format does not explain 63.
- Unparsed rows read by eye: two replies with thinking on are a bare "UNKNOWN" without the answer line (counted in the 82), two ran to the 16,384-token limit without an answer. None with thinking off. Six made-up answers, picked at random, and four with thinking on were read: real inventions.
- One quant, one run per arm. Short factual English only; nothing here tests the page's claims on tools, browsers or attacks.
- Same lab, other model: the ten-in-one blend declined 89 and 98 (`uni-merge/RESULT_UNI_MERGE.md`).

Files: `RESULT_AVQ_vs_Q4DB.json`, `RESULT_AVQV_vs_Q4DBV.json`, rows `quant-abstention/raw/main_AVQ.jsonl`, `main_AVQV.jsonl`, `state.log`, `raw/`, script `run_venus_agnes.sh`.
