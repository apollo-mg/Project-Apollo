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
