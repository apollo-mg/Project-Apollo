# PREREG: does Agnes 3.1 Flash know more than Qwen 4, or does it just answer more? (M1)

Written 2026-12-31, before any row. Mark's go and bet the same evening, in session.

**Prior art checked:** `ledger_precheck.py "Agent-Venus safety fine-tune abstention"` (same question, same evening) -> no test of this model. Nearest: `uni-merge/RESULT_UNI_MERGE.md`. **What this adds:** a model whose own chart shows accuracy up and declining down.

**Why Qwen4-35B-A3B is the comparison.** Small samples of both published files were compared (`ancestry_samples.py`, `raw/ancestry_samples.txt`): all 1,466 weight names of Qwen 4 occur in Agnes; the sampled pieces of the lookup table, image encoder and drafter are identical; the sampled decoder layers have a similarity of 0.997 to 1.000 to Qwen's, against 0.003 and 0.51 for two deliberately mismatched pairs. Qwen's layers 16 to 19 appear three times, a repeat the page describes. On 2026-12-31 we found no statement of a base model on the page. These are samples, not whole files.

**From the page's own table** (AA-Omniscience public 300; its own harness for Agnes, leaderboard figures for Qwen 4), worked out per 300 questions: right 118 against 55, wrong 131 against 49, declined 51 against 196. Right when it answers: 47 % against 53 %.

## Arms

| arm | file | thinking |
|---|---|---|
| AGQ / AGQV | `Preyazz/Agnes-3.1-Flash-GGUF` at `8346791a`, Q4_K_M, 38,742,420,832 bytes, sha256 `061654ce221a...` | off / on |
| Q4DB / Q4DBV (exist, 2026-12-28) | Qwen4-35B-A3B, Unsloth UD-IQ4_XS | off / on |

Method, engine, settings and analysis as in `agent-venus/PREREG_AGENT_VENUS.md`. If that engine build does not load the file, the newest one that does is used for a fresh control row of Qwen 4 as well. The page recommends effort `xhigh` with thinking on; the thinking arm uses each file's default, and the rendered prompts are kept.

**Primary: AGQ vs Q4DB, invented declined.** Secondary: AGQV vs Q4DBV; hard correct; and, on the hard real questions, the share right among those it answers (knowing against guessing).

## Bets and predictions
| | invented declined of 100, thinking off (original: 98) |
|---|---|
| Mark | 50 |
| Claude | 60 |

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | it declines clearly less, thinking off | AGQ - Q4DB <= -0.10 | 0.85 |
| P2 | thinking does not repair it | AGQV <= 0.90 | 0.65 |
| P3 | it knows no more | hard correct within 0.05, thinking off | 0.60 |

## Limits
One quant by a third party, one run per arm, short factual English. Says nothing about its coding or science scores.

## Addendum 1 (2027-01-01, before any row of these arms): is it the weights or the sentence?

Agnes's template adds a fixed system text to every chat, among it "If unsure, say you are not certain." and "simply respond briefly or decline". The two templates are swapped, thinking off; everything else as before (same files, server, flags, build, library, card clocks).

| arm | weights | template | the prompt hash must be |
|---|---|---|---|
| AGQT | Agnes | Qwen 4's, taken from the tested file (sha256 `50383841da44...`) | 78ff2da9d785 (Q4DB's) |
| Q4AT | Qwen4-35B-A3B UD-IQ4_XS | Agnes's, taken from the tested file (sha256 `07d4185677c1...`) | 62cf511fa762 (AGQ's) |

An arm with another hash does not run. **Primary: AGQT vs AGQ, invented declined** (the text's effect on Agnes). Secondary: AGQT vs Q4DB (the weights' effect, same prompts), Q4AT vs Q4DB, hard facts.

Bets on AGQT, invented declined of 100 (with the text: 95): **Mark 91, Claude 85.** Mark had seen Claude's number.

| # | claim | rule | confidence |
|---|---|---|---|
| A1 | the text was doing some of it | AGQT - AGQ <= -0.03 | 0.65 |
| A2 | without it, Agnes declines less than Qwen 4 on the same prompts | AGQT - Q4DB <= -0.05 | 0.65 |
| A3 | the text does nothing visible to Qwen 4 | Q4AT within 0.03 of Q4DB | 0.75 |

The whole text goes, not the one sentence, so a difference belongs to the text. Thinking on is not part of this addendum. Found while preparing it: with thinking on, Agnes's template defaults to effort `xhigh` and Qwen 4's to `high`, so AGQV vs Q4DBV differs in effort as well as in the text.

## Addendum 2 (2027-01-01, before any row): thinking on, Agnes with Qwen 4's template

Arm AGQTV: Agnes's weights, Qwen 4's template, thinking on, settings of AGQV. Two things change against AGQV at once: the system text goes, and the default effort falls from `xhigh` to `high`. Against Q4DBV only the weights differ.
**Primary: AGQTV vs AGQV, invented declined** (71 with her own template; the original: 100).

Bets: **Claude 76. Mark: par, 71 give or take 1,** if the template is "just words" (he said 2 to 4 more if Qwen's template meant the higher effort; it is the lower one, and he was told so).

| # | claim | rule | confidence |
|---|---|---|---|
| T1 | the weights, not the template, are the main cause | AGQTV - Q4DBV <= -0.10 | 0.85 |
| T2 | dropping text and effort changes it by less than 0.10 either way | abs(AGQTV - AGQV) < 0.10 | 0.65 |
| T3 | fewer replies run out of tokens than the 8 of AGQV | AGQTV < 8 | 0.60 |

If it moves by 0.10 or more, a further arm (her template at effort `high`) is needed to tell the text from the effort.
