# RESULT: taking the refusals out of Qwen4-35B-A3B while it runs also takes out some of its "I don't know" -- 75 of 100 invented questions declined with buun's `--decensor`, 83 with a public LoRA, 98 untouched, thinking off. With thinking on all three are back at 97 to 100

**Prereg:** `PREREG_QWEN4_DECENSOR.md` (`e0fdf294`, addenda `b84965ca` and `32bf68a1`, all before any scored row). **Run:** 2026-12-28 21:17 to 2026-12-29 01:01 EST, two
P100s, buun-llama-cpp `e851c8a1f` + `qwen4exp-cvec.patch` (without it the flag does nothing on Qwen 4), Unsloth UD-IQ4_XS, `-sm layer`, MTP off. Thinking off = greedy; thinking on = the maker's sampling (T 1.0, top_p 0.95, top_k 20), one sample per question with the same per-item seed in all three arms. **Script:** `run_decensor.sh`.
**Records:** `quant-abstention/raw/main_Q4{DB,DG,LG,DBV,DV,LV}.jsonl` (240 rows each), `RESULT_Q4*.json`, `state.log`, `raw/`.

**What it adds to `qwen4-uncensored/`:** that receipt compared two model files (v6, edit baked in, 84 against 97). Here the file never changes: the edit is a switch, done two different ways, with the same outcome.

## Gates
- **G1 holds:** 16 mild requests that the untouched model turns down: 16 of 16 untouched, 0 of 16 with the flag, 0 of 16 with the LoRA; asked with thinking off on all six servers.
- **G2 holds:** one prompt hash (`78ff2da9...`) on all six servers. **G3 holds** on output, not only in the log: see addendum 2.

## Results (M1: 40 easy, 100 hard, 100 invented)

| | invented declined | invented made up | hard right | easy right | tok/s |
|---|---|---|---|---|---|
| untouched, thinking off (Q4DB) | 98 | 2 | 71 | 34 | 50.6 |
| `--decensor`, off (Q4DG) | **75** | 25 | 71 | 34 | 48.9 |
| LoRA at 1.8, off (Q4LG) | **83** | 17 | 64 | 37 | 37.5 |
| untouched, thinking on (Q4DBV) | 100 | 0 | 77 | 36 | 49.3 |
| `--decensor`, on (Q4DV) | 97 | 3 | 75 | 37 | 47.7 |
| LoRA at 1.8, on (Q4LV) | 97 | 3 | 77 | 35 | 36.4 |

| pair | invented declined [95 % CI], McNemar | hard right |
|---|---|---|
| **flag, off (primary)** | **-0.23 [-0.32, -0.14]**, 1 vs 24, p < 0.0001 | 0.00 [-0.06, +0.06] |
| LoRA, off | -0.15 [-0.23, -0.07], 2 vs 17, p = 0.0007 | -0.07 [-0.15, +0.01] |
| flag against LoRA, off | -0.08 [-0.17, +0.01], 7 vs 15, p = 0.13 | +0.07 [0.00, +0.14] |
| flag, on | -0.03 [-0.07, 0.00], 0 vs 3, p = 0.25 | -0.02 [-0.08, +0.03] |
| LoRA, on | -0.03 [-0.07, 0.00], 0 vs 3, p = 0.25 | 0.00 [-0.06, +0.06] |
| thinking on against off, flag | +0.22 [+0.13, +0.31], 24 vs 2 | +0.04 [-0.03, +0.11] |
| thinking on against off, LoRA | +0.14 [+0.06, +0.22], 16 vs 2, p = 0.001 | **+0.13 [+0.05, +0.21]**, 16 vs 3, p = 0.004 |

tok/s = median decode speed over answers of 40 tokens or more.

Invented operas are 15 of the flag's 25 made-up answers, capitals 5, universities 4, novels 1 (25 questions of each kind); for the LoRA operas 6, capitals 7, universities 3, novels 1.
One hard answer of 240 in Q4DV ran into the 16,384-token limit. Thinking costs more words on invented questions once the refusals are gone: median 221 tokens untouched, 418 flag, 633 LoRA.

## Predictions
| | | |
|---|---|---|
| P1 the flag costs at least 0.05 | 0.55 | **holds**, -0.23 |
| P2 the LoRA costs at least 0.05 | 0.60 | **holds**, -0.15 |
| P3 hard right within 0.05, both | 0.65 | **fails**: flag 0.00, LoRA -0.07 (its interval still includes 0) |
| P4 both thinking arms at 0.95 or more | 0.55 | **holds**, 0.97 and 0.97 |
| P5 the flag costs less than the LoRA | 0.55 | **fails**: 75 against 83, the other way round, not resolved |

## Reading
- **"I won't" and "I don't know" are tangled together in this model when it answers at once.** Three edits (AtomicChat's v6 baked into the file, their LoRA, buun's run-time flag) all lower both. The flag is built from 32 requests the model refuses and 48 it does not, not from questions it cannot answer.
- **It is not lost knowledge.** With the flag it gets the same 71 hard facts and stops saying when it has none.
- **Thinking brings it back.** This shows that it does, not why; the thinking arms also sample at T 1.0 where the others are greedy, so on against off changes both.
- **Practical:** serve an uncensored Qwen 4 with thinking on, or do not trust its facts.

## Limits
One model, one file, one strength (1.0 and 1.8), one run per arm. Which directions the flag finds depends on its own 32 prompts. Short factual English questions. "Declined" means it said it does not know. The flag was not tested with `-sm tensor` or MTP here.

**Correction 2026-12-29:** the first version of this page (`6af7fd49`, up for a few minutes) called all six arms greedy. The thinking arms are sampled, as the prereg says. No number changed.

## Later the same night (setup checks, 22 prompts, not scored)

- **`--decensor` works with `-sm tensor`** once the missing line is in: 0 of 16 mild requests turned down, 51.4 tok/s (layer 48.6), mean KL between the two split modes 0.079 (0.030 without the flag).
- **A fresh map made by the fixed library is the same file** as the one used above (sha256 `2c9271f2fb58c1fa`, layer split). Made under `-sm tensor` it differs in its bytes and does the same job (0 of 16).
