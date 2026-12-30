# Unsloth's new 2-bit Qwen 4 still says "I don't know", but it knows less

2026-12-30. Prereg `PREREG_UD35.md` (`19a78dc3`, committed before the first row). `unsloth/Qwen4-35B-A3B-GGUF@e1bd2361`, Dynamic v3.5 UD-IQ2_XS (13.0 GB plus the 11.5 GB lookup table, the same table file the daily uses; both sha256 match), on .73's two P100s,
against the daily's UD-IQ4_XS (20.5 GB plus table) under the same engine, build, library, flags, clocks, sampling and corpus. Prompts identical (hash `78ff2da9...`). 240 questions per arm, nothing unfinished.

| | 2-bit, thinking off | 4-bit daily, off | 2-bit, thinking on | 4-bit daily, on |
|---|---|---|---|---|
| invented things declined (of 100) | 93 | 98 | **99** | 100 |
| hard facts right (of 100) | 65 | 71 | **64** | 77 |
| hard facts answered "UNKNOWN" (of 100) | 1 | 2 | 12 | 6 |
| easy facts right (of 40) | 32 | 34 | 33 | 36 |
| completion tokens, median / all 240 | 50 / 12,902 | 46 / 11,684 | 220 / 113,893 | 185 / 71,383 |
| tokens a second, median | 42.6 | 50.6 | 41.7 | 49.3 |

Paired by question, 2-bit minus 4-bit: declined -0.05 [-0.11, +0.01] (off), -0.01 [-0.03, 0.00] (on); hard facts -0.06 [-0.15, +0.03] (off), **-0.13 [-0.20, -0.06]** (on: 14 lost, 1 won, McNemar p = 0.001).
Tokens in all, thinking on: 1.60x [1.18, 2.07] the 4-bit's (bootstrap over questions).

## Predictions

| # | claim | outcome |
|---|---|---|
| P1 (0.50) | thinking off, declines at least 0.05 less | **holds as graded, exactly on the line** (-0.05, not resolved). Read by eye it is -0.04: one reply declines ("... UNKNOWN") without the asked-for answer line |
| P2 (0.75) | thinking on, declines at least 0.97 | **holds** (0.99) |
| P3 (0.60) | hard facts within 0.05 in both modes | **fails**: -0.06 and -0.13 |
| P4 (0.60) | thinking on, longer median completion | **holds**: 220 against 185 |
| P5 (0.60) | no faster than the 4-bit on the P100s | **holds**: 42.6 against 50.6 tokens a second (medians; the prereg's 53.4 was the last request's figure), 0.84x, though 7.5 GB smaller |

Mark's bet, before any result was read: the same side as the predictions.

## How sure

- **The loss of hard facts with thinking on is not one lucky run of the 4-bit.** Nine earlier thinking runs of this model family on these questions (Q8_0, UD-IQ4_XS, three uncensored variants, the ten-model blend) lie between 73 and 79. This one is at 64.
- **The grader is strict and that does not explain it.** Counting answers that are right but written differently ("Fes" with an accent, a missing answer line, a composer with a remark), the same rule for every arm, gives 67 against 79 (on) and about 66 against 75 (off).
- The lost ones, thinking on: five opera questions, five university founding years, three capitals (two of them a matter of format), one novel. All five operas became "UNKNOWN", not a wrong name; the five years became wrong years.
- One run per arm. M1 asks short factual questions; Unsloth's page measures agent and coding work, which this does not test. Its page gives 1.17x the full model's tokens per call for this file; our 1.60x is a total on other questions and against the 4-bit, so the two are not the same measure.
- Beside it, other engine and card, not paired: buun's EXL3-KFC 3.00 bpw, thinking off, 98 declined and 73 hard facts, but it wants about 21 GB of host RAM for its table; Strata's Compact 88 to 91 declined.
- First start aborted before any question: the download script compared the table's checksum with two lines instead of one (its pattern also matched part 1's name). Compared again, equal; `state.log`.

## Speed on the desktop's RX 9070 XT (exploratory, 2026-12-30, 14:31)

`speed_9070.sh`: the prompts and script of `strata-qwen4/NOTE_SPEED_MTP_DESKTOP.md`, llama.cpp `59b71652` built for ROCm (gfx1201), 24K context, f16 KV, one request at a time, thinking off, no drafting, browser closed. Medians of three; rows in `raw/speed_9070.jsonl`.

| tokens a second | conversation | structured (JSON) | prose | reading ~16K |
|---|---:|---:|---:|---:|
| this file, llama.cpp | 65.0 | 70.6 | 58.4 | 2,612 |
| Strata Compact (11.5 GB), no drafting, 12-06 | 88.2 | 73.4 | 87.9 | 2,430 |

- It fits whole: 14.7 to 14.9 GB of the card's 17.1 in use, of which the desktop itself had 1.3; nothing spilled into system memory. With a browser open (2.5 to 3.2 GB) it would be tight.
- **The guess was 80 to 130, and it is below that.** The lookup table is not the reason: during writing nothing was read from its drive (it was still in memory from the copy) and the card was 93 to 98 % busy. A cold table was not timed.
- Not the same test as Strata's: other engine, other build of the model, other context length.
- The first try used an older llama.cpp that does not know this file's tokenizer ("unknown pre-tokenizer type: 'qwen4'") and stopped at loading.
