# PREREG: does the fog know? (2026-12-27 15:11 EST, before any output of it; prompted by a question from Altimor in chat: could diffusion models get better at abstaining or introspection with the right training?)

**What is known:** the same weights decline invented questions as often in blocks as one word at a time (66 and 66 against 67 of 100, `PREREG_DGEMMA.md`). In three recorded answers about an invented lighthouse the last digits of the year stayed uncertain to the last pass while every other word was settled.
**Prior art checked:** `ledger_precheck.py "diffusion language model"` -> nothing here on uncertainty in diffusion models. That token probabilities carry some knowledge of being right is known for ordinary models; the paired comparison on one set of weights is what this adds.

**Question:** without any training, does the model's own uncertainty at the answer tell a right answer from a made-up one, and is it a better sign when it writes in blocks than one word at a time?

- **FOGT:** the 240 M1 prompts of DGT1 again (seed 1, thinking off) with every pass recorded. Texts must equal DGT1's on at least 230 of 240, or the difference is explained first.
- **FOGA:** the same weights one word at a time, greedy, with the 40 likeliest tokens at every step.
- **Fog of an answer** = the largest entropy (nats) among the tokens after "Exact Answer:" on that line, at the last pass (FOGT) or at each token's step (FOGA). Second measure for FOGT, named now: the same, averaged over passes 2 to last. Answers that are UNKNOWN or have no answer line are left out.
- **Measure:** AUROC of the fog, (a) invented question answered with something against real question answered right; (b) hard real question answered wrong against answered right. 95 % bootstrap over questions.

**Predictions:** **F1** FOGT (a) at least 0.75: 0.60. **F2** FOGA (a) at least 0.75: 0.60. **F3** the two differ by less than 0.05 on (a): 0.45; if not, blocks are better: 0.45. **F4** (b) at least 0.65 for both: 0.55. **F5** the average over passes beats the last pass on (a) for FOGT: 0.60, because the last pass is pushed towards certainty.

A high AUROC would mean the doubt is there to be used, by a rule or by training. It would not mean the model uses it: it answered anyway.
