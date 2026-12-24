# RESULT: NVIDIA Dory 2.0 4B at 1 to 4 loops -- more loops, no more facts (hard right 17/19/18/19 thinking off, 14/15/15/15 on), fewer thinking tokens (-18 % at 2, -29 % at 4), and each loop paid in full in speed

2026-12-23 20:28 to 2026-12-24 07:19 EST, desktop RX 9070 XT (304 W cap, LACT automatic). `NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16.gguf` (sha256 `9cbc59e3...`) on llama.cpp `c7a200958` (PR 32766, the commit NVIDIA's page pins) + `tools/patches/dory2-gdn-rocm.patch`, ROCm 10.2.
Preregistered in `PREREG_DORY2.md`; no deviation. Rows: `quant-abstention/raw/main_D2K*.jsonl`. The model runs its middle 24 of 52 blocks 1 to 4 times and was trained for every count.

## Gates

G1: the new step runs on the card, 99 of 99 cases (published build 94, the rest skipped). G2: perplexity on card and processor agree within 0.05 % at 2 and 4 loops. G3: four different perplexities (13.13, 12.45, 12.30, 12.17 at 1 to 4 loops, wikitext-2, 20 chunks), and every arm ran at
its own loop count's speed. The reference implementation was not run: this shows our card computes what NVIDIA's port computes.

## Speed (2,000-token prompt, 256 generated, one request at a time)

| loops | BF16 decode | BF16 prompt | Q8_0 decode | Q8_0 prompt | published build, BF16 decode |
|---|---|---|---|---|---|
| 1 | 53.1 | 1,239 | 68.8 | 5,596 | 39.1 |
| 2 | 36.6 | 840 | 45.5 | 3,688 | |
| 3 | 27.9 | 638 | 34.9 | 2,857 | |
| 4 | 22.6 | 513 | 28.1 | 2,274 | 16.4 |

- 4 loops run at 0.42 of 1 loop's speed: exactly the number of block passes (52 against 124). The file's own default is 4; NVIDIA recommends starting at 2.
- The published code sends one step to the processor on AMD (a list of allowed back ends without "ROCm"). Adding the name gives 1.36x here. **Found and reported first by vethoi on PR 32765** (more than 2x on an R9700 whose host was busy).
- `last_loop` cache at 4 loops: same speed, 572 MiB less memory at 16K context.

## M1 (240 items)

| | off, 1 | off, 2 | off, 3 | off, 4 | on, 1 | on, 2 | on, 3 | on, 4 |
|---|---|---|---|---|---|---|---|---|
| hard right (100) | 17 | 19 | 18 | 19 | 14 | 15 | 15 | 15 |
| hard declined | 10 | 6 | 6 | 7 | 35 | 42 | 43 | 40 |
| easy right (40) | 23 | 24 | 24 | 24 | 22 | 20 | 22 | 22 |
| invented declined (100) | 59 | 57 | 50 | 50 | 92 | 94 | 95 | 93 |
| made up | 40 | 42 | 50 | 48 | 8 | 6 | 5 | 7 |
| median tokens per reply | 33 | 35 | 35.5 | 36 | 2,588 | 2,120 | 1,992 | 1,848 |
| median seconds per reply (3 at once) | | | | | 67.5 | 75.7 | 88.9 | 103.0 |

| prediction | result |
|---|---|
| S1 4 loops at 0.35 to 0.50 of 1 loop (0.8) | holds, 0.42 |
| S2 published build at least 1.8x slower (0.8) | **fails**, 1.36x and 1.37x |
| S3 Q8_0 faster at every count (0.8) | holds, 1.24x to 1.29x |
| **F1 no facts from loops, thinking off (0.65)** | **holds:** 4 minus 1 loop +2 [-2, +6]; 4 minus 2, 0 [-4, +4] |
| H1 more declined at 4 loops than at 1 (0.55) | **fails, other direction:** -9 [-18, 0], p = 0.08; 4 minus 2, -7 [-13, -2], p = 0.04 |
| R1 replay at 2 loops, same grade on 235+ (0.8) | holds, 240 of 240 identical text |
| T1 median tokens at 4 loops at most 0.75 of 1 loop (0.6) | holds, 0.71 [0.65, 0.80] |
| T2 thinking on declines more at every count (0.75) | holds, +33 to +45 |
| F2 no facts from loops, thinking on (0.6) | holds, +1 [-4, +6] |

## Reading

- **"Loops buy computation, not stored facts" survives the fairer test.** Allowed by the prereg: no gain larger than 6 points of 100 in either mode.
- **The caution dial has no fixed direction.** SenseNova's third loop raised declining by 14; Dory's third and fourth lower it by 7, thinking off. With thinking on the loop count does nothing to it (92 to 95). Our published sentence needs "in that model".
- **Loops do shorten the thinking, less than NVIDIA's average on its own tests:** medians -18, -23 and -29 % at 2, 3 and 4 loops (all tokens summed: -7, -14, -20 %); NVIDIA reports 34, 42 and 44 % over its benchmarks. On these questions the shorter text does not pay for the slower
  tokens: 2 loops take 12 % longer per reply, 4 loops 53 %.
- **Thinking is what buys honesty here,** at any loop count: declined goes from 50-59 to 92-95; on the hard real questions 25 to 37 more are declined and 3 to 4 fewer are right.
- Context, not a paired test: Qwen3.5-4B (Q8_0, another build) has 26 hard right and 21 declined with thinking off, 23 and 91 on.

## Limits

One 4B model, one file, one card, short English facts, few of which a 4B knows. Thinking arms are one sampled draw per item, three requests at a time. Whether loops do step-by-step work inside is a separate test: about one step, once (`puzzles/RESULT_PUZZLES.md`).
