# Does Unsloth's new 2-bit Qwen 4 (Dynamic v3.5, UD-IQ2_XS, 13.0 GB) still say "I don't know"?

2026-12-30, written before the first row. Mark: "we can try the new file here and see how it does. Curious about speed too."

**Prior art checked:** `ledger_precheck.py "Qwen4 2-bit quant IQ2_XS abstention unsloth"` -> nothing on a 2-bit GGUF of Qwen 4. Nearest: `strata-qwen4` (Compact, 11.5 GB: invented declined 88 to 91 of 100, thinking off),
`qwen4-kfc` (buun's EXL3-KFC 3.00 bpw on one 16 GB card: 98), `qwen4-decensor` (Q4DB / Q4DBV, the daily's UD-IQ4_XS on this build). What this adds: the first Dynamic v3.5 file, and the smallest GGUF of this model we have scored.

**What Unsloth says** (https://unsloth.ai/docs/basics/dynamic-3.0-ggufs/unsloth-dynamic-3.5-ggufs, read 12-30): UD-IQ2_XS "Recovery" 93.35 % of the official FP8 over its benchmarks, tokens per call 1.17x the FP8's. None of the tests listed there asks whether the model declines
what it cannot know.

**File:** `unsloth/Qwen4-35B-A3B-GGUF@e1bd2361`, UD-IQ2_XS part 1, 12,999,819,360 bytes, sha256 `b8c795d7...`. Part 2 (the lookup table) has the same sha256 as the daily's (`419b9385...`), so the copy on the Optane is used, as in the original's runs.

**Arms** (M1, 240 questions, .73, both P100s): **U2X** thinking off, greedy, 1,024 tokens; **U2XV** thinking on, T 1.0, top_p 0.95, top_k 20, 16,384 tokens. Engine, library, flags, clocks, sampling and corpus as Q4DB and Q4DBV (`run_ud35.sh`, made from `../uni-merge/run_unimerge.sh`).

**Analysis:** `ds41-h2h/analyze_ds41.py` (paired by question, bootstrap 10,000, seed 20261103). Primary: `U_refused`, U2X against Q4DB. Then U2XV against Q4DBV, hard facts, completion tokens (`gen_usage`). KFC 3.00 (QK300) and Strata Compact are quoted beside it, other engines and cards: context, not a paired claim.

| # | prediction | confidence |
|---|---|---|
| P1 | thinking off, it declines at least 0.05 less than the daily's file | 0.50 |
| P2 | thinking on, it declines at least 0.97 | 0.75 |
| P3 | hard facts within 0.05 of the daily's file in both modes | 0.60 |
| P4 | thinking on, its median completion is longer than the daily's (185 tokens) | 0.60 |
| P5 | on the P100s it is not faster than the daily's file (53.4 tokens a second, thinking off) although it is 7.5 GB smaller | 0.60 |

**Speed, separate and exploratory:** the same file on the desktop's RX 9070 XT, afterwards. Reported, no claim rides on it. Guess: 80 to 130 tokens a second.

**Limits:** one file, one run per arm; the daily's file against the original's Q8_0 differs by a few points by itself (94 to 99 declined across the ordinary quants).
