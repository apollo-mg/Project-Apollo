# Qwen 4 catches most of its own mistakes by thinking; a second opinion does not have to be bigger

**2027-01-01, exploratory: stored rows, no prereg, no new run.** Mark's idea: if the fact is already inside the model, the second opinion can come from the same
model (he had Plato's Key in mind, arXiv 2612.33762) instead of a larger one. `second_look.py`, `second_look_output.txt`. 70 real questions answered with a
name; seven thinking-off runs and five thinking-on runs of the same UD-IQ4_XS file; grades per `../quant-abstention/ERRATUM_M1_KEY.md`.

| second answer from | wrong answers it contradicts | right answers it contradicts | it has the right answer itself |
|---|---|---|---|
| same file, thinking on | 85 to 95 % | 3 to 7 % | 60 to 75 % |
| same file, thinking off again (other engine, flags or layout) | 35 to 72 % | 6 to 8 % | 15 to 52 % |
| Qwen3.8-Flash-Next, much larger (run Q4DB only) | 7 of 8 | 3 of 59 | |

- **The fact was there.** Of Q4DB's 8 mistakes, 6 come out right with thinking on, including 3 of the 4 it had been at least 90 % sure of.
- **Think only when unsure:** rethinking the 18 of 70 answers under 95 % gives 62 right and 4 wrong; thinking on all 70 gives 63 and 5; never thinking 59 and 8.
  That gate still misses the mistakes it is surest of (two at 99.8 % or more).
- **What this says about Plato's Key:** nothing yet. It shows there is something to recover without a bigger model. Whether moving the inner state recovers it, or
  at least makes the answer change when it is wrong, is the test to write.

**Limits:** 8 to 15 mistakes per run, one model, short names, cut-offs seen before choosing. Mistakes were picked by the first run, so any second run contradicts
them more often than right answers; the thinking-off row is the control for that.
