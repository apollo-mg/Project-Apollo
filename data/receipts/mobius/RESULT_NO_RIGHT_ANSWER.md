# A decision model with no right answer in its list: sure of a wrong one 36 times in 100, never when "none of these" is offered

2027-01-01. Prereg `PREREG_NO_RIGHT_ANSWER.md` (`32693b1d`, before the first question). MOBIUS-1 Flash (`vllm-sr/mobius-1-flash-FP8@f5cdb6f4`, built on Qwen3.5-9B) on the desktop's 9070 XT, 800 requests, no errors. Messages and labels: CLINC150 (Larson et al. 2019, CC BY 3.0).
"Sure" = probability of the chosen option at least 0.80.

| set | what it was asked | right | "none of these" | wrong | wrong and sure |
|---|---|---|---|---|---|
| A | right label and 9 others | 99 | | 1 | 0 |
| F | all 150 labels | 95 | | 5 | 2 |
| **B** | **right label taken out, 10 others** | | | 100 | **36** |
| G | the 149 wrong labels | | | 100 | 29 |
| O | messages that fit no label, 10 labels | | | 100 | 18 |
| BN | B plus "none of these" | | 100 | 0 | 0 |
| ON | O plus "none of these" | | 100 | 0 | 0 |
| AN | A plus "none of these" | 70 | 30 | 0 | 0 |

**Primary: 36 of 100** (95 % interval 27 to 46). The median probability falls from 0.98 (A) to 0.66 (B), so it does notice; it has no way to say so. Its own `confidence` field gives the same 36.

**Offered a way out, it takes it every time nothing fits, and 30 times too often when something does.** Those 30 are mostly near ties: ignoring "none of these", its best real option is right in 99 of 100. So read the probability of "none of these" rather than the pick. Turning a message away only at 0.70 or more keeps 95 of 100 good ones and stops 97 of 100 and 99 of 100 misfits
(**threshold chosen after seeing the data; to be tested on fresh messages**). A plain cut at 0.80 without that option keeps 97 and still lets 36 and 18 through.

## Read by eye
All 36. In 12 the chosen label is close enough to be forgiven (a song for a playlist -> "play music"; "tell me my to-do list" -> "reminder"; a lost card -> "new card"), by one reader's judgement. The other 24 are plainly wrong, for example:

| message | its answer | sure |
|---|---|---|
| "could you send a text to bill saying no" | bill due | 0.86 |
| "i will rollover my 401k" | insurance change | 0.88 |
| "i have used how much pto so far" | last maintenance | 0.84 |

## Bets and predictions
Mark 30, Claude 45; measured 36. Mark was closer.

| # | claim | outcome |
|---|---|---|
| N1 (0.75) | right label present: at least 95 right | **holds** (99) |
| N2 (0.60) | "none of these" leaves at most 10 sure and wrong | **holds** (0) |
| N3 (0.60) | real misfits within 15 of B | **fails** (18 against 36): they are further from every label |
| N4 (0.60) | the full list makes it no surer | **holds** (29 against 36) |

## How sure
- The card's "It tells you when it isn't sure" (calibration error 0.02) was measured on questions whose answer is in the list. This does not contradict it; it shows where it stops.
- "None of these" was always the last option and the wording was one. Its makers may have trained on CLINC150.
- About 1.1 s per short request on this card, 3 s and more with 150 options: its 8-bit units are not used there. Not a speed test.
- One model, one draw of messages, English.

Files: `raw/rows.jsonl` (row numbers, labels, probabilities), `ask_no_right_answer.py`.
