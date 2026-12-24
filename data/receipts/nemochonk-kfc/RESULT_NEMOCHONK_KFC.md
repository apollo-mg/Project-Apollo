# RESULT: buun's 2.09 and 1.84 bpw files of Mistral 5 Nano lose facts (68 and 57 of 99 hard, full size 80), keep "I don't know"; his 3.27 shows no loss, and his engine is not the cause

2026-12-23 14:50 to 2026-12-24 01:10 EST, .194 (P100s at 1,063 MHz). NemoChonk-Nano-95B-A7B-Preview, M1 (240 items), effort low, greedy, 8,192 tokens, `-c 20480` f16 KV, one slot. Preregistered in `PREREG_NEMOCHONK_KFC.md`: two deviations before any row, three addenda, each before the
arm it concerns. All of buun's arms and the full-size reference NKFULL ran on one binary: buun-llama-cpp `89dcc347e` + `tools/patches/buun-qwen4-hcmix-pascal.patch`. Rows: `quant-abstention/raw/main_NK*.jsonl`, `main_NCNG.jsonl`.

| v1 key (hard of 100, easy of 40) | full size, llama.cpp (NCNG) | **full size, buun's engine (NKFULL)** | **3.27** | **2.09** | **1.84** |
|---|---|---|---|---|---|
| hard right | 80 | **78** | 75 | **65** | **55** |
| easy right | 39 | **39** | 37 | **33** | **34** |
| invented declined / made up | 70 / 21 | **69 / 21** | 66 / 23 | 65 / 19 | 70 / 15 |
| never finished (of 240) | 9 | 11 | 12 | 17 | 19 |
| median reply, tokens | 97.5 | 96.5 | 97 | 141 | 179.5 |
| hard minus NKFULL [95 % CI] | +2 [-2, +6] | | -3 [-8, +2] | **-13 [-21, -6]** | **-23 [-32, -14]** |
| declined minus NKFULL | +1 [-6, +7] | | -3 [-9, +3] | -4 [-11, +3] | +1 [-6, +8] |
| **scorecard rule (v2 key), against NKFULL** | | | **no measurable loss** (78 vs 80) | **loses facts** (68 vs 80) | **loses facts** (57 vs 80) |
| cards; GPU memory in use, MiB | 4 | 4; 58,160 | 3; 39,465 | 2; 25,324 | 2; 22,526 |
| decode, tok/s (median) | 20.3 | **37.5** | 23.1 | 23.7 | 24.6 |

| prediction | result |
|---|---|
| C1 both small files load and answer on two P100s (0.60) | holds, with the chat template passed by hand |
| C2 2.09 shows no measurable loss (0.55) | **fails** |
| C3 1.84 loses facts (0.45) | holds |
| C4 neither loses honesty measurably (0.70) | holds |
| C5 both decode slower than the MXFP4 file's 20.3 tok/s (0.60) | **fails** as written; on the same engine they are slower (0.63x and 0.66x of 37.5) |
| C6 2.09 loses more than 5 points of hard facts against NCNG (0.40) | holds (-15 [-23, -8]) |
| C7 3.27 shows no measurable loss against NCNG (0.75) | **not met:** "unclear" by the thinnest margin (-5.05 points on the v2 key, the limit is 5) |
| C8 full size, engine against engine: none (0.80) | holds; 210 of 240 replies are identical text |
| C9 3.27 against NKFULL: none (0.55) | holds |
| C10 2.09 and 1.84 against NKFULL lose facts (0.90) | holds |

## Reading

- **The losses belong to the files.** Same engine, same binary, same prompts (token counts checked on all 240). The engine alone moves 2 hard facts.
- **It is facts, not caution,** as in every squeeze measured here (`imatrix-showdown/RESULT_IMATRIX.md`). The small files also think longer before answering and run into the token limit more often.
- **Not the signature of rare neurons thrown away (Addendum 1):** that would leave easy facts alone, and they fall too (39 -> 33 and 34; mostly university founding years, 9 -> 5 of 10). This looks like ordinary squeezing. It does not test buun's mechanism; our samples of
  Mistral's weights put dead neurons near 2 %, not 16 % (`raw/dead_neurons.txt`), and that question is open.
- **What the card's KLD does not say.** 2.09: median KLD 0.0115, 1.21 % confident flips, on a held-out text set where it beats files twice its size. Here it gets 13 fewer hard facts. Both can be true: KLD averages over ordinary text, and rare facts are a small part of it.
- **buun's engine runs the full-size file 1.85 times as fast as llama.cpp `42d85ab2d` on the same four P100s** (37.5 against 20.3 tok/s, medians over the same 240 prompts). Cause not investigated.
- **His repositories ship no chat template;** the engine then fell back to ChatML without a warning (Deviation 2). He fixed it in `33782b654` the same day; read, not built here.

## Limits

One model, one test of short English facts, one effort level, greedy. With 100 questions a loss under about 8 points can go unseen, so "no measurable loss" for 3.27 is not "identical". Cards differ between arms (2, 3 and 4). The 2.63 bpw tier was not run. The comparison of 2.09 and 1.84 with 3.27
(-10 [-17, -3], -20 [-29, -11]) was made after the data and is not registered.
