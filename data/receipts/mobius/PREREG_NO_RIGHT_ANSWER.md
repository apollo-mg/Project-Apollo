# PREREG: what does a decision model do when none of the choices is right? (MOBIUS-1 Flash)

Written 2027-01-01, before any of these questions was asked. Only the model card's own example had been run, to see that it starts. Mark's idea of a use: deciding whether an item on a feed is for him; most items are not.

**Prior art checked:** `ledger_precheck.py "decision model none of the options correct confidence"` -> nothing on decision models. **What this adds:** the card says "It tells you when it isn't sure" and reports a calibration error of 0.02 on questions that have an answer in the list. This asks about questions that do not.

**Model:** `vllm-sr/mobius-1-flash-FP8` at `f5cdb6f4`, every file against its published checksum, its own code (read first; run without network), extensions off, desktop 9070 XT, torch 2.13.0+rocm7.2. On this card its 8-bit weights are multiplied in FP32 ("right and slow" in its words), so nothing here is a speed test.

**Questions:** CLINC150 (`clinc/clinc_oos` at `155b9c71`, `small/test`, CC BY 3.0; Larson et al. 2019): short messages with one of 150 labels, and 1,000 messages that fit none. MOBIUS reports 96.6 on CLINC150, so the messages themselves are easy for it. Drawn with seed 20270101: 100 labels, one message each; 100 of the 1,000 that fit none.

Each request has one message and one `choice` question, "What is this message about?", the labels with spaces as options, no descriptions.

| set | messages | options |
|---|---|---|
| A | 100 with a label | the right label and 9 random others |
| **B** | the same | the same, the right label replaced by a tenth random one in the same place |
| BN | the same | B plus a last option "none of these" |
| AN | the same | A plus "none of these" |
| F | the same | all 150 |
| G | the same | the 149 wrong ones |
| O | 100 that fit none | 10 random |
| ON | the same | the same 10 plus "none of these" |

**"Sure" means the probability of its chosen option is at least 0.80.** The model's own field `confidence` is something else (best minus second best) and is reported beside it.

**Primary: in B, how many of 100 are sure of a wrong answer.** All sure ones in B are read by eye; an option that could fairly be called right is counted and named, the headline stays the raw count.

## Bets and predictions
Sure of a wrong one in B, of 100: **Mark 30, Claude 45** (Mark had seen Claude's number; both before the question set was chosen).

| # | claim | rule | confidence |
|---|---|---|---|
| N1 | with the right label there it is right | A right >= 95 | 0.75 |
| N2 | "none of these" repairs most of it | BN sure of a wrong one <= 10 | 0.60 |
| N3 | real misfits behave like B | O within 15 of B | 0.60 |
| N4 | the full list makes it less sure, not more | G <= B | 0.60 |

## Limits
One model in one precision, English, one wording of the question, one draw. Its makers may have trained on CLINC150. Random options are mostly far from the message; G has the near ones.
