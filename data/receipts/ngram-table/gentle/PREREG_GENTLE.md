# Rules: a gentler way to take the lookup table away from Qwen 4

Written 2027-01-01 16:25, before any of these versions ran. Follow-up to `../PREREG_TABLE_OFF.md`: switched off (scale 0), the model broke by that file's rule
(198 of 240 answers cut at the token limit, mostly word salad; 0 of 140 real questions right). By the same file, "broken" says nothing about what the table holds.

**Prior art checked:** `ledger_precheck.py` on the first test found nothing of ours; replacing a part by its average instead of by zero is the usual gentler
control in interpretability work. The DeepSeek Engram paper (arXiv 2601.07372) switches its table off and keeps most reading ability; Qwen 4 did not.

## Versions (one engine piece, `gentle.patch`; all else as in the first test, thinking off, temperature 0)
| arm | what each word gets from the table step |
|---|---|
| TC | the real push; only the five plain requests, which must repeat T1 exactly, otherwise stop |
| **TA** | one fixed push for every word: the average of the real pushes over 24,576 tokens of ordinary text |
| TN | the same fixed push, stretched to the length of a normal push |
| **TW** | a real push from wrong rows: every lookup moved 1,234,567 rows on, so a phrase always gets the same wrong entry |

**Why three.** Gemini (via Mark) pointed out that the average could be almost nothing, so that TA would equal "off". Checked on 64,000 random rows before writing this:
the average row is 13-15 % as long as a normal row (sampling noise alone would give 1.6 %), and 28 % after the value layer. So TA is a weak push, not "the usual
push" as Claude had described it to Mark when asking for his bet. The script logs the ratio for the real push on ordinary text.

## Reading
- **Talks again** = not broken by the first file's rule: at most 60 of 240 answers unusable and at least 3 of 5 plain requests answered sensibly (read by eye).
  A leg stops once 61 answers were cut at the limit, since the verdict is then fixed; its other counts are then partial and not compared.
- TA or TN talks: a steady push is enough to speak; what recall then lacks against T1 (71 hard facts of 100) is what the looked-up content adds.
- TW talks: any normal push will do for speaking. TW broken while TA or TN talks: wrong content is worse than none.
- All three broken: the model needs the right entry for the phrase it is reading, even to form sentences.

## Bets
- TA talks again: **Claude 0.60, and Mark the same side** ("Yes lol ... my best life choice is to bet on you when it's a coinflip to me"). Made before the length check;
  after it Claude would say 0.40. The 0.60 is what gets scored.
- **Gemini:** if the average is small, TA is "almost identical to table off" and melts again; a wrong or stretched push keeps the energy.
- Claude: TN talks 0.45; TW talks 0.35; any version that talks gets at most 45 hard facts 0.70.
