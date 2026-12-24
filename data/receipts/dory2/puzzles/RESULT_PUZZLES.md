# RESULT: with its writing taken away, Dory's second loop buys about one more step in its head, and the third and fourth buy no further one; written thinking at one loop solves everything up to eight steps

2026-12-24 07:19 to 07:50 EST, desktop RX 9070 XT, build and file as `../RESULT_DORY2.md`. Preregistered in `PREREG_PUZZLES.md`, no deviation. 600 puzzles; without thinking a grammar allows only a bare number or name. Rows: `raw/PZ*.jsonl`, scores `RESULT_puzzles.json`.

| right of 50 | sums: 1 step | 2 | 3 | 4 | 6 | 8 | pointers: 1 step | 2 | 3 | 4 | 6 | 8 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 1 loop | 50 | 18 | 10 | 1 | 0 | 0 | **17** | 3 | 0 | 0 | 1 | 3 |
| 2 loops | 50 | **43** | 18 | 4 | 1 | 0 | **46** | 4 | 1 | 0 | 1 | 2 |
| 3 loops | 50 | 48 | 19 | 4 | 1 | 0 | 50 | 4 | 2 | 1 | 3 | 2 |
| 4 loops | 50 | 48 | 21 | 6 | 2 | 0 | 49 | 2 | 2 | 0 | 3 | 2 |
| **1 loop, thinking on** (of 12) | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 12 | 12 |
| Qwen3.5-4B, not looped | 50 | 46 | 20 | 7 | 3 | 2 | 15 | 1 | 1 | 1 | 1 | 0 |

| prediction | result |
|---|---|
| Z1 3 or more steps: 4 loops at least +10 over 1 (0.65) | **fails:** +5 [+3, +8]; 15 -> 36 of 400, most cells near guessing |
| Z2 that gain is larger than on 1 step (0.65) | **fails:** 1 step gains +32 [+23, +41], 2 steps +29 [+19, +39] |
| Z3 half of the gain is there at 2 loops (0.6) | holds: 57 % on 3 or more steps, 90 % on 1 and 2 |
| Z4 1 loop thinking beats 4 loops without (0.85) | holds: 96 of 96 against 10 of 96 on the shared puzzles of 3 or more steps |

## Where the wrong answers land (looked at after the scores; not registered)

Asked to follow **one** pointer, 1 loop names the person it started from in 30 of 50; from 2 loops on it follows it (46, 50, 49). Asked to follow **two or three**, 4 loops still stops after the first in 30 of 50 each time. So the second loop adds one look-up, and further loops do not add a second.

## Reading

- **Mark's idea holds in a small way:** an extra loop does do work that leaves nothing on the page. In this model it is worth about one step, once.
- **It does not replace writing.** The same weights at the lowest loop count, allowed to write, get all 144 right, with about 400 tokens each.
- The prereg expected loops to stretch the length of the chain. They do not here, although Dory was trained at every count.
- An ordinary 4B matches Dory at 2 to 4 loops on sums, and is no better than Dory's 1 loop on pointers.

## Limits

One 4B model, two toy puzzles, greedy, a forced bare answer. Cells from 4 steps up are at guessing for every arm without thinking, so they cannot show a small gain. Nothing here says what a large looped model does (GLM-5.4), or what a model trained to work silently could do.
