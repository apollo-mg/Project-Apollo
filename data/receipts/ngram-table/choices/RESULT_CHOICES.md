# Without the right lookup entries Qwen 4 keeps 90 to 97 % of its coding and 8 to 20 % of its hard facts; whether those facts are gone or out of reach stays open

**2027-01-01.** Rules and bets: `PREREG_CHOICES.md` (`52d7b3e6`). Follow-up of `../RESULT_TABLE_OFF.md`. Qwen4-35B-A3B UD-IQ4_XS, thinking off. T1 real table entries,
TA every word gets the same average push, TW every word gets another word's entry.

| | T1 real | TA average | TW wrong rows | table switched off |
|---|---|---|---|---|
| HumanEval+, raw pass of 164 | 150 | **135** | **145** | 24 |
| hard facts, free answer, of 100 (earlier run) | 71 | 6 | 14 | 0 |
| its lost facts, four choices, % right | | 32.8 | 34.0 | |
| the same questions' options without the question, % | | 24.4 | 28.1 | |
| T1 on those same facts, % | | 87.5 | 86.5 | |
| **check:** facts it still recalled freely, four choices, % (needs 80) | | **46.7** | **52.1** | |

- **Code barely needs the right entries; facts do.** The same arm that loses nine of ten hard facts solves nine of ten of the problems T1 solves. The table carries mostly knowledge about
  particular words and names, not the skill. Two arms agree. Code scores are raw harness passes for all arms, not read by hand.
- **Gone or only out of reach: cannot tell, by our own rule.** The arms fail the format itself: shown four options, they miss half of the facts they can still say freely. TA did not start
  with a letter in 156 of 560 questions. So the low score on lost facts (share kept 0.14 and 0.10) proves nothing.
- **A look back at stored rows leans towards gone** (exploratory, `look_first_words.py`). For the 45 names TA lost, the right answer is among its 50 likeliest first pieces 56 % of the time; a wrong
  option of the same question 41 % (p = 0.046). TN 60 against 53 (p = 0.23), TW 61 against 46 (p = 0.07). With the real table: 100 against about 40. A trace, no more.

## Bets
| | Mark | Claude | result |
|---|---|---|---|
| TA, lost facts with four choices, % | **35** | 45 | 32.8 (number stands, verdict void) |
| TA, code of 164 | 50 | **100** | 135 |

Claude further: blind below 35 everywhere (0.80) yes; T1 at least 90 on TA's lost facts (0.80) no, 87.5; share kept 1/3 to 2/3 (0.50) no; TW above TA with choices (0.60) yes, by 1.2 points; in code (0.60) yes.

## Limits
One model, one quantization, thinking off. The wrong push may block the way to a fact stored elsewhere; nothing here separates that from the fact being in the table.
**Next, if wanted:** the same four options, but the model writes the name instead of a letter; and both tests with thinking on.
