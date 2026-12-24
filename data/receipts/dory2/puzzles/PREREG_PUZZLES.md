# PREREG: does Dory's loop do work it would otherwise have to write down? Multi-step puzzles with the written thinking taken away (2026-12-23, before any scored puzzle)

**Why (Mark, 12-23):** after METR's report on models that reason well without writing it out, and GLM-5.4's weights: a loop could make written thinking unnecessary. "Sounds like a fun anecdotal test." Small on purpose.
**Prior art checked:** `ledger_precheck.py "multi-step arithmetic puzzles thinking off answer only no-CoT"` -> nothing of this kind; our thinking-off tests ask for facts, which need no steps. Related: Part 2 of
`../PREREG_DORY2.md` (hard facts 17 / 19 / 18 / 19 at 1 to 4 loops). Outside: Z.ai says its looped 30B wrote 10 to 14 % less and that part of the reasoning moves into the loop; NVIDIA's card says 34 to 44 % less for Dory. Both
measure shorter text, not whether the work is done inside. **What this adds:** text removed entirely, one set of weights, only the loop count changes.

**Items:** `items.jsonl` (seed 20261224, sha256 `905016a5c134f2c9...`), 600: two kinds x 1, 2, 3, 4, 6, 8 steps x 50. CHAIN: that many small sums in a row (1 to 99 throughout). ARROWS: ten names, each points to one other, listed in random
order; follow the pointers that many times. Answers checked by a second solver written against the text. Guessing: 1 in 9 for ARROWS, about 1 in 50 for CHAIN.
**No written work:** thinking off, greedy, and a grammar allows only a bare number or a bare name. Runner smoke-tested on the processor with 12 throwaway puzzles (seed 999, 1 loop, Q8_0): format only, not scored.

**Arms** (RX 9070 XT, build and file as Part 2, BF16, per_loop): PZ1 to PZ4 = 1 to 4 loops, all 600. PZ1T = 1 loop with thinking on (NVIDIA's sampling, 8,192 tokens), the first 12 of each cell, 144: what writing it down is worth.
Context only: PZQ = Qwen3.5-4B Q8_0, an ordinary 4B, no thinking, all 600. Starts only if Dory's Part 3 finished; if it was stopped, this does not run.

**Predictions** (paired over items, 95 % bootstrap, `puzzles.py score`)
- **Z1 (primary):** on puzzles of 3 or more steps (400), 4 loops minus 1 loop is at least +10 points with the interval above 0. Confidence 0.65.
- **Z2:** that gain is larger than the gain on 1-step puzzles. Confidence 0.65. Without it, a gain may only mean "better model", not "more steps". A 1-step cell near 100 % or an 8-step cell near guessing cannot show a gain: read both first.
- **Z3:** at least half of the 1-to-4 gain is there at 2 loops. Confidence 0.6.
- **Z4:** on the shared 144, 1 loop with thinking beats 4 loops without on 3 or more steps. Confidence 0.85: the loop replaces some writing, not all.

**What it can say:** Z1 and Z2 together: in this model extra loops do some step-by-step work that leaves nothing on the page. **What it cannot:** anything about large models, about Model 7 or GLM-5.4, or about hiding anything; these are toy puzzles.
If Z1 fails with cells off the floor and ceiling, the answer for Dory is no, and that is reported the same way.
