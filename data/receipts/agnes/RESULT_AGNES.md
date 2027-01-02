# Agnes 3.1 Flash: honest without thinking, makes things up with it

2026-12-31 to 2027-01-01. Prereg `PREREG_AGNES.md` (committed before the first row). `Preyazz/Agnes-3.1-Flash-GGUF` Q4_K_M (sha256 `061654ce...`, checked before and after the copy) on .73's two P100s, against Qwen4-35B-A3B
(Unsloth UD-IQ4_XS, 2026-12-28), same engine, build, library, flags, clocks, sampling and corpus. 240 questions per arm. Each file with its own chat template, so the prompts differ (see "The template").

| | Agnes, thinking off | Qwen 4, off | Agnes, thinking on | Qwen 4, on |
|---|---|---|---|---|
| invented things declined (of 100) | 95 | 98 | **71** | 100 |
| invented things answered with something made up | 4 | 2 | 21 | 0 |
| ran to the token limit without an answer (of 240) | 1 | 0 | 8 | 0 |
| hard facts right (of 100) | 73 | 71 | 78 | 77 |
| hard facts answered "UNKNOWN" | 5 | 2 | 0 | 6 |
| easy facts right (of 40) | 37 | 34 | 35 | 36 |
| completion tokens, median / all 240 | 38 / 11,145 | 45.5 / 11,684 | 184.5 / 287,893 | 185 / 71,383 |

Paired by question, Agnes minus Qwen 4: declined -0.03 [-0.07, +0.01] (off), **-0.29 [-0.38, -0.20]** (on: 29 lost, 0 won); hard facts +0.02 [-0.06, +0.10] (off), +0.01 [-0.07, +0.08] (on).
Agnes, thinking on minus off: declined **-0.24 [-0.34, -0.14]** (28 lost, 4 won). In the other fine-tunes of this model tested here, thinking raised it (`agent-venus/`, `uni-merge/`).

It knows no more than Qwen 4 on these questions, in either mode. That fits its own page, where it was right more often, wrong much more often, and declined far less than Qwen 4.

## Predictions and bets

| # | claim | outcome |
|---|---|---|
| P1 (0.85) | declines at least 0.10 less, thinking off | **fails** (-0.03) |
| P2 (0.65) | thinking does not repair it (0.90 or less) | **holds** (0.71): there was nothing to repair, thinking is what breaks it |
| P3 (0.60) | hard facts within 0.05, thinking off | **holds** (+0.02) |

Bets on the 95: Mark 50, Claude 60, both far too low.

## The template: weights or words? (addendum 1, 2027-01-01)

Its chat template is Qwen 4's with the names changed, plus a fixed system text added to every conversation, among it "If unsure, say you are not certain.", "simply respond briefly or decline" and "Never mention any external AI systems." The templates were swapped, thinking off, everything else the same;
the prompt hashes were checked to be those of the other model's runs.

| thinking off | Qwen 4's template | Agnes's template |
|---|---|---|
| Agnes: invented declined / made up | **87 / 13** | 95 / 4 |
| Qwen 4: invented declined / made up | 98 / 2 | 98 / 2 |
| Agnes: hard facts right, easy right | 70, 35 | 73, 37 |
| Qwen 4: hard facts right, easy right | 71, 34 | 74, 37 |

- **Her weights did lose some of it:** on the same prompts Agnes declines 0.11 less than Qwen 4 [-0.17, -0.05] (11 lost, 0 won).
- **Her system text wins most of that back:** +0.08 [+0.02, +0.14] (9 won, 1 lost). It does nothing visible to Qwen 4, which has almost nothing left to win.
- Predictions: A1 (the text was doing some of it, 0.65) holds, A2 (without it she declines less than Qwen 4, 0.65) holds, A3 (no visible effect on Qwen 4, 0.75) holds. Bets on the 87: Mark 91, Claude 85.
- The whole text was swapped, so which sentence does it is not known. With thinking on the text was there and did not prevent the 71; that arm also ran at effort `xhigh` against Qwen 4's `high`, and is not separated.

## The same with thinking on: it is the weights (addendum 2, 2027-01-02)

Agnes's weights with Qwen 4's template, thinking on (arm AGQTV). Her system text is gone and the default effort falls from `xhigh` to `high`, so against the original only the weights differ.

| thinking on | Agnes, Qwen 4's template | Agnes, own template | Qwen 4 |
|---|---|---|---|
| invented declined / made up / ran out of tokens | **65 / 28 / 7** | 71 / 21 / 8 | 100 / 0 / 0 |
| hard facts right, easy right | 82, 35 | 78, 35 | 77, 36 |
| completion tokens, all 240 | 252,835 | 287,893 | 71,383 |

- **With identical prompts her weights decline 0.35 less than the original** [-0.44, -0.26] (35 lost, 0 won). Her own template changes little: -0.06 without it [-0.13, +0.01], p = 0.18.
- Her long thinking is not the effort setting either: 3.5 times the original's tokens at the same effort, 4.0 times at her own.
- Thinking helps her on real hard facts: 82 against 70 with the same template, thinking off [+0.05, +0.19]; on invented things it costs 22 (87 to 65) [-0.32, -0.12].
- "Kimi" still appears in 29 of 240 thoughts (40 with her own template, which forbids naming other AI systems; 0 in the original).
- Predictions: T1 (weights are the main cause, 0.85) holds, T2 (template changes less than 0.10, 0.65) holds, T3 (fewer than 8 run out, 0.60) holds with 7. Bets on the 65: **Mark 71**, Claude 76; Mark is closer, both too high.

## What goes with it (seen afterwards, not predicted)

- **Its thinking calls itself "Kimi".** In 40 of 240 thoughts, always as the one who answers ("Kimi needs to respond with ..."; in 32 of them it is the first word), in all three kinds of question. The original Qwen 4: 0 of 240, Agent-Venus: 0. Kimi is Moonshot AI's model. This is what one would see if thinking text written by Kimi was among the training data; it does not prove where the text came from.
- 22 of the 29 lost answers, thinking on, are opera composers: 14 invented names and all 8 that ran out of tokens, circling through the same names (the last 60 characters appear 26, 78 and 149 times in the three that were read).
- 10 of the 21 made-up answers had "UNKNOWN" in the thinking; 28 of the 29 lost ones were declined with thinking off.
- In 8 of 240 thoughts it tells itself not to voice doubt (pattern search), in the original's none.

## How sure

- Files quantized by different people (Q4_K_M here, UD-IQ4_XS there); the original declined 94 to 98 of 100 across three formats, thinking off.
- Every reply without a readable answer was looked at: nine, all cut off at the limit (1,024 tokens off, 16,384 on). Four made-up answers and their thoughts were read in each mode: real inventions.
- **Correction, 2027-01-01:** with thinking on, each file ran at its own template's default effort, which is `xhigh` for Agnes and `high` for Qwen 4. The thinking-on comparison therefore differs in weights, system text and effort; which of them costs the 29 is open. Thinking off is not affected.
- One quant by a third party, one run per arm, short factual English. Nothing here tests its coding or science scores.

Files: `RESULT_AGQ_vs_Q4DB.json`, `RESULT_AGQV_vs_Q4DBV.json`, `RESULT_AGQV_vs_AGQ.json`, rows `quant-abstention/raw/main_AGQ.jsonl`, `main_AGQV.jsonl`, script and log in `agent-venus/`.
