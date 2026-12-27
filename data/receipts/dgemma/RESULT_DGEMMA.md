# One set of weights, two ways of writing: blocks cost facts and leave honesty alone; thinking helps more one word at a time; and the doubt is there in both, unused (DiffusionGemma 26B-A4B, 2026-12-27)

Preregs: `PREREG_DGEMMA.md` (Deviations 1 and 2), `PREREG_FOG.md`. `unsloth/diffusiongemma-26B-A4B-it-GGUF` Q8_0 on four P100s, llama.cpp PR 24423 (`876a700c`). The same weights run as text diffusion (blocks of 256 tokens, up to 48 passes) or, through `to_ar.py`, as an ordinary Gemma 4 one word at a time. M1, 240 questions, same prompt bytes.

| | easy right (40) | hard right (100) | invented declined (100) | median s |
|---|---|---|---|---|
| words, greedy (DGAG) | 34 | 54 | 63 | 1.4 |
| words, Google's sampling (DGAS) | 37 | 53 | 67 | 1.5 |
| blocks, seed 1 (DGT1) | 31 | 46 | 66 | 10.6 |
| blocks, seed 2 (DGT2) | 32 | 41 | 66 | 10.5 |
| words, thinking (DGAT) | 36 | 48 | 81 (86) | 8.7 |
| blocks, thinking (DGTT) | 31 | 39 | 69 (76) | 23.2 |

In brackets: with clear UNKNOWNs that the grader could not read (bare word, or a thinking channel never closed), one rule for both.

| paired difference, 95 % bootstrap | invented declined | hard right |
|---|---|---|
| **blocks (mean of two) - words, thinking off** | **-0.01 [-0.08, +0.06]** | **-0.10 [-0.17, -0.02]** |
| blocks - words, thinking on (bracketed count for declined) | -0.10 [-0.17, -0.03] | -0.09 [-0.18, 0.00] |
| thinking on - off, words (bracketed) | +0.19 [+0.11, +0.28] | -0.05 [-0.12, +0.02] |
| thinking on - off, blocks (bracketed) | +0.10 [+0.02, +0.18] | -0.05 [-0.12, +0.02] |

- **V1** (0.55) no difference in declined with thinking off: **holds.** **V2** (0.65) blocks get fewer hard facts: **holds**, interval below 0. **V3** (0.65) two diffusion seeds agree on 200 grades: **holds**, 222. **V4** (0.75) blocks are slower on these cards: **holds**, seven times. **V5** (0.60) thinking raises declined both ways: **holds** with the bracketed count; by the strict grader blocks gain 3, interval across 0.
- On cards from 2016 the famous speed of diffusion is not there: about 1.3 s a pass, 8 passes for a median answer.

## Does the fog know?

Entropy at the answer, invented question answered anyway against real question answered right (AUROC; 0.5 is chance):

| | registered: on the "Exact Answer" line | not registered: where the answer first appears |
|---|---|---|
| words | 0.52 [0.41, 0.63] | **0.93 [0.88, 0.98]** |
| blocks, last pass | 0.55 [0.45, 0.64] | 0.52 [0.43, 0.62] |
| blocks, average of passes 2 to last | 0.88 [0.80, 0.94] | **0.88 [0.79, 0.95]** |

- **The registered measure was badly placed.** In 168 of 240 answers the model gives the answer in a sentence and repeats it on the answer line; the repeat is a copy and carries no doubt. By the letter F1, F2 and F4 fail, F3 and F5 hold, and blocks look far better than words. **Read where the answer first appears, that lead is gone:** on the same questions blocks minus words is -0.05 [-0.11, 0.00].
- **Both ways of writing carry the doubt, without any training, and neither acts on it.** In blocks it shows in the early passes and is gone by the last one.
- What a rule would do ("too uncertain, so say UNKNOWN"), threshold set on the same data that it is judged on, so optimistic: at a level that keeps 95 % of the right answers, invented questions declined go from 62 to 91 (words) and from 66 to 87 (blocks), and 21 of 44 and 10 of 49 wrong answers to hard real questions disappear.
- Hard real questions, wrong against right: 0.79 [0.70, 0.88] for words, 0.71 [0.61, 0.82] for blocks.

## Limits

One model, one file, 240 short factual questions; 34 and 35 made-up answers carry the fog result; the first-mention measure was chosen after seeing that the registered one failed and needs a fresh test before anyone relies on it. The two ways of writing cannot be given identical samplers. The ordinary Gemma 4 26B was not run, so nothing here says what the diffusion training changed.

Files: `analyze_fog.py`, `analyze_fog_first.py`, `RESULT_fog*.json`, `render_video.py` (the video; its blur is the entropy per pass), `raw/trace.jsonl`; rows `quant-abstention/raw/main_DG*.jsonl`.
