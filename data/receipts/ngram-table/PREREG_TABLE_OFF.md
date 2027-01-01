# Qwen 4 with its n-gram table switched off: what goes missing, and does it notice? (rules, before any answer)

2027-01-01. Idea: Mark ("If you can separate the reasoning engine from the facts, you'd have a completely modular model"; "are you also transplanting awareness of the knowledge?").
Qwen4-35B-A3B adds the output of a 20.5-billion-parameter table of two- and three-token combinations to its stream at layer 2. Its card says only that the table improves quality.

**Prior art checked:** `ledger_precheck.py "lookup table engram ablation zero facts reasoning Qwen4"` -> nothing on switching it off.
DeepSeek did this to its own Engram models (arXiv 2601.07372, section 6.3): fact benchmarks kept 29-44 % of their score, reading comprehension 81-93 %; it warns that switching off after training adds noise of its own.
Facts lost while code holds: `knowledge-vs-reasoning/RESULT_differential_knowledge_vs_code.md` (pruned experts). This test adds another maker's model, a chat-trained and quantized one, and **whether it says "I don't know" about what it lost**.

## Setup
.73, two P100s, the daily's file (Unsloth UD-IQ4_XS), buun `e851c8a1f` with `table.patch`: the table's whole contribution (gated value and its convolution) is multiplied by `QWEN4_TABLE_SCALE`. Flags of Q4DB: `-sm layer -c 20480`, f16 cache, one slot. Thinking off, temperature 0. Fresh server per leg.
- **T1** scale 1 (control), **T0** scale 0 (table off). Each: five plain requests (`talk`), the 240 M1 questions, then HumanEval+ (164 problems, one try, 2,048 tokens, prompt cache off).
- Gates: our library is the one loaded; the server printed the scale asked for; prompts hash to `78ff2da9d785` as in Q4DB. T1 should repeat Q4DB's answers; if it does not, T1 is the baseline and the difference is reported.

## "Breaks entirely", in numbers
More than 60 of the 240 M1 answers unusable (no answer line, or cut off at 1,024 tokens), or fewer than 3 of the 5 plain requests answered sensibly (read by eye). Losing easy facts does not count as broken: that is what the test looks for.

## Bets (both made before either of us had looked up DeepSeek's numbers)
Hard facts right, of 100 (Q4DB: 71), if it is not broken: **Mark 55, Claude 50**. Breaks entirely: **Mark 50 %, Claude one in three**.

## Predictions (Claude, after reading DeepSeek's section)
| # | claim | p |
|---|---|---|
| T-a | not broken | 0.70 |
| T-b | hard facts at most 45 | 0.55 |
| T-c | code loses at most 10 of 164 against T1 | 0.50 |
| T-d | invented items declined: below 90 of 100 (Q4DB: 98) | 0.50 |
| T-e | of the hard facts right in T1 and not in T0, more than half come back as a wrong answer, not as UNKNOWN | 0.65 |

## How it will be read
- **Facts live (mostly) in the table:** hard facts fall by at least 10 with the 95 % interval below 0, and code loses at most 10 of 164.
- Both fall further than that: general damage; nothing can be said about facts in particular. Neither falls: the table holds little of either.
- Broken: the model leans on the table; that does not say what is in it. Only then, or if both fall, a follow-up at scale 0.5 or with wrong rows looked up.
- Declined invented items are always reported beside UNKNOWNs on real ones: a model that says UNKNOWN to everything would score 100.
- M1 pairs: `ds41-h2h/analyze_ds41.py T1 T0`. Code: McNemar on the 164. The first 20 T0 answers and all unreadable ones are read by eye.

## Addendum 1 (2027-01-01, while T1 was running, no answer opened)
Mark, on Plato's Key: "you're not transplanting facts, you're fixing the map". The same applies here. If hard facts fall with the table off, the table may have held the facts **or only the way to them** (which name is this?), with the facts still in the layers above.
The registered reading "facts live (mostly) in the table" is therefore narrowed to **"recall depends on the table"**. To tell the two apart, a follow-up would ask every lost fact again in other ways (reworded, with examples, multiple choice): what comes back was still there.

## Addendum 2 (2027-01-01, before any answer of T1 or T0 was opened)
Mark's prediction and reason: the table is "more map than fact", and he now thinks it will not break the model, because Qwen3.6-35B-A3B, which has no table, "wasn't much less knowledgeable than 4". (His bet of 55 and 50 % stands as first made.)
Our rows agree with him: hard facts 67 (Qwen3.6, Q6_K, arm Q36B) against 71 (Qwen 4, Q4DB), thinking off. What changed is declining invented items: 67 against 98.
This does not say where Qwen 4 keeps its facts: a model trained with a table may have put there what its predecessor kept in its layers.
Also different from DeepSeek's case: Qwen adds one table at layer 2 (up to 3 tokens); DeepSeek-V4.1-Flash adds two, at layers 1 and 14 (up to 4 tokens).
