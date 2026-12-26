# RESULT: harness-hub's Hermes adapter for Qwen4-35B-A3B keeps "I don't know" and the facts at every effort, and trims the longest thoughts

2026-12-25 20:12 to 22:25 EST, .194 (four P100s, 1,063 MHz), llama.cpp `59b716523` build_sm60. The 13.8 MB LoRA (`6b5573f4...`) applied with `--lora` to the exact Q8_0 file and program behind our stored Qwen 4 arms. Preregistered in `PREREG_QWEN4_HERMES_ADAPTER.md`, no deviation.
Rows: `quant-abstention/raw/main_{HAG,HAV,HAL,HAX,QW4GR3}.jsonl`.

**Gates:** the base replayed on 240 of 240 replies word for word; the adapter was listed at scale 1.0; it changed the text of 175 of 240 thinking-off replies; prompts identical.

| M1, base -> with adapter | thinking off | low | **high (default)** | xhigh |
|---|---|---|---|---|
| invented declined (100) | 94 -> 94 | 99 -> 100 | **100 -> 100** | 99 -> 99 |
| made up | 6 -> 6 | 1 -> 0 | **0 -> 0** | 1 -> 1 |
| hard right (100, v1 key) | 70 -> 69 | 77 -> 75 | **73 -> 76** | 79 -> 74 |
| easy right (40) | 36 -> 35 | 35 -> 35 | 36 -> 36 | 36 -> 37 |
| scorecard rule (v2 key) | no measurable loss | no measurable loss | **no measurable loss** | no measurable loss |
| hard, difference [95 % CI], v1 | -1 [-7, +5] | -2 [-8, +3] | +3 [-3, +9] | -5 [-12, +1] |
| median tokens per reply | 48 -> 45 | 124 -> 114 | 190.5 -> 186 | 216.5 -> 186 |
| all tokens written | 0.98x | 0.91x | **0.66x** | **0.75x** |
| longest reply, tokens | | 1,986 -> 1,948 | 8,149 -> 2,608 | 9,855 -> 4,698 |

| prediction | result |
|---|---|
| H1 honesty at high (0.80) | holds, 100 against 100 |
| H2 honesty, thinking off (0.75) | holds, 94 against 94 (three flips each way) |
| H3 facts in all four (0.80) | holds |
| H4 median tokens at high at most 0.90 of the base (0.60) | **fails:** 0.98 [0.89, 1.05] |
| H5 low and xhigh (exploratory) | no loss in either |

## Reading

- **Training against length did not cost it caution here.** It is the fifth variant trained only with RL measured here (pi adapter, DaisyRose, DR-Tulu2-4B, Olmo 3's reasoning branch) and the fifth that keeps or raises declining (corrected 2026-12-25: first written as the third). The supervised fine-tunes and edits measured lost honesty or facts (uncensored Qwen 4: 97 -> 84).
- **The saving is in the tail.** The usual reply is about as long as before; the rare very long thoughts are cut short. At high, everything under 1,000 tokens shrinks by 11 %, the longest reply by two thirds. With few long replies this is a small sample.
- xhigh has the lowest facts figure (-5 [-12, +1], v1; -3 on the v2 key): not a measured loss, and one of four settings.

## Limits

Short questions with no tools: nothing here tests the adapter inside Hermes, where it was trained, or coding, where its card reports a 5-point drop on Terminal-Bench at high. One base file (Q8_0), one engine, one sampled draw per item. A small loss can go unseen with 100 questions per group.
