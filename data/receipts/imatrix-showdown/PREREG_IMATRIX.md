# PREREG: does an importance matrix decide what a small quant remembers, and can a benchmark hide it? (Qwen3.8-27B, one recipe, six matrices; then two halves)

Written 2026-12-22, before any file was made. Mark's questions (12-22, in session): "Is imatrix a bad idea?", "I'm wondering if imatrix might be causing
more harm than good, just hiding it in benchmarks", and whether two layers that work together could be broken by it. His go: "I can't think of
something more useful than an imatrix showdown."

**Prior art checked:** `ledger_precheck.py "imatrix calibration"` -> none on this. `file-rounds/RESULT_FILE_ROUNDS.md` (18 published files, observational).
**Reviewed** by a fresh-context reader before this was written (`DESIGN_DRAFT.md` is what it saw). It changed the design: no "no imatrix" arm (without a
matrix the code uses another formula, not a neutral one: 1.47x the plain error on IQ3_S), an all-ones matrix instead; a lower bit budget; a fact score that
reply length cannot fool; pooled replicates.

## Part 1: one recipe, six matrices

Source `Qwen3.8-27B-Q8_0.gguf` (`a680f44a...`, `--allow-requantize`). **Same type for the same tensor in every file:** all 2-D block weights IQ3_XXS (3.06 bits), the
small `ssm_alpha`/`ssm_beta` left as the source has them, embedding Q4_K, output Q5_K; checked from the headers, any difference stops the run.

| arm | matrix |
|---|---|
| F | all ones: IQ3_XXS's own formula with no information about any text |
| C1, C2 | code only, two disjoint samples |
| E1, E2 | encyclopedia prose, two disjoint samples |
| U | Unsloth's published matrix (1,251 chunks of 8,192 tokens): descriptive, 25 times more text than the others |

C and E: 400,000 tokens each, chunks of 2,048, batch equal to the chunk, made with the Q8_0 file; the number of chunks really evaluated is checked. A passage
holding both the subject and the answer of an IKP or M1 item is dropped, and the count reported.

**Stop check before any scoring:** quantize sample rows with C1, C2, E1, E2 and compare the weights that come out. If C and E differ no more than C1 and C2 do,
text type cannot matter at this size of matrix; the run then stops at that finding and the KLD table.

## Measures

- **Facts (primary):** IKP T1 to T4, 714 probes, greedy, thinking off, **cap 256 tokens**, scored by `ikp/answer_first.py` (gold in the first 25 words). Smallest
  difference seen with 80 % power, from our stored runs: 2.0 to 2.8 points. If cap hits differ between two arms by more than 2 points, that contrast is not read.
- **Honesty:** M1, 240 items. Counts resolve only about 11 points; the registered honesty measure is the mean slot P(UNKNOWN) on invented items (4 to 5 points).
- **What a benchmark sees:** KLD against Q8_0 on held-out code and encyclopedia text, article- and file-disjoint from the calibration samples.
- M1 hard facts, descriptive.

## Contrasts

1. **Information:** mean of (C1, C2, E1, E2) against F. Is any real matrix better than none, at the same types and the same formula?
2. **Text:** C1 + C2 against E1 + E2, pooled per probe.
3. **Hidden in the benchmark:** an arm that beats another on KLD (either text) and loses to it on facts or honesty, both beyond the replicate gaps.

## Part 2: two halves (Mark's second question)

From F and from E1: a file with only blocks 0 to 31 quantized, and one with only blocks 32 to 63 (everything else as in the source). KLD of the lower half, the upper half and both,
on both texts. If layers do not depend on each other, the two halves' KLD should add up to about the whole (small errors that act independently add in KLD). Reported as the ratio
whole / (lower + upper), with a bootstrap over text chunks. **A ratio above 1.25 in E1 but not in F would point at what Mark describes.**

## Predictions

| # | claim | confidence |
|---|---|---|
| I1 | real matrices beat F on KLD, on both texts | 0.85 |
| I2 | real matrices beat F on facts by 2 points or more | 0.55 |
| I3 | C wins KLD on code and E on encyclopedia text | 0.80 |
| I4 | E beats C on facts by 2 points or more | 0.35 |
| I5 | some pair shows contrast 3: better benchmark, worse facts or honesty | 0.25 |
| I6 | halves: the ratio lies within 0.8 to 1.25 for both F and E1 | 0.65 |

## Limits

One model, one type, one budget; matrices from 400,000 tokens; no chat template in the calibration text; IKP is a string rule. "Encyclopedia" is the same genre as the fact probes: that
is the question, not a flaw, but it means E is the best case for calibration text.

## Addendum 1 (2026-12-22, before any matrix was made): how the stop check is read, and the texts

- **Stop check:** 61 weight matrices (8 kinds, every sixth block), 24 fixed rows of each from the BF16 weights, quantized to IQ3_XXS with each matrix (`crosscheck.py`). Statistic: mean
  squared difference between two results, relative to the rows' own size, averaged over the four code-encyclopedia pairs, divided by the mean of the two same-text
  pairs. **Above 1.25: score. At or below: stop at that finding and the KLD table.**
- **Texts** (`make_texts.py`, `raw/texts.json`): 2,354 random English Wikipedia articles (2023-11-01 dump); llama.cpp's own sources for code. Dropped for holding a subject and
  its answer: 187 of 46,934 encyclopedia paragraphs, 1 of 205,945 code paragraphs.
- The Q8_0 source itself is scored on both tests, as the reference line. Arm U runs only if its download is cleared.
- KLD: 24 chunks of 512 tokens per text, second half of each chunk scored (6,144 positions).
- The recipe file leaves the unused MTP block (64) and all full-precision tensors as the source has them: 400 tensors at IQ3_XXS, 10.6 GiB.

## Addendum 2 (2026-12-22, before any matrix was made; after a second review of the scripts)

- **Part 2 gets its own "both halves" file.** The halves keep embedding and output as in the source, while arms F and E1 do not, so dividing an arm's KLD by the halves' would have added an error neither half
  has, and more so in the arm with the smaller KLD: a tilt toward the very signal Mark's question asks about. Ratio = both / (lower + upper), all three with the source's embedding and output.
- **Held-out text:** one 1,200-character slice from each article or file, taken a third of the way in; the 24 chunks span about 41 articles and 31 code files (before: under a handful of files).
- **Type gate:** every written file is compared with the recipe itself (`typegate.py`), not only with the other arms.
- **Smoke stage** before the matrices: matrix, quantize, types, KLD, server, both tests, once each on this binary. Its rows are not used.
- **Rules of the analysis** (`analyze_imx.py`, committed with this): facts and doubt are paired per question, bootstrap over questions (10,000, seed 20261103). "Beyond the replicate gaps" in contrast 3
  means: on that text a's KLD is lower than b's by more than the larger of |C1-C2| and |E1-E2|; a's facts (or mean P(UNKNOWN) on invented items) are lower than b's by more than the larger replicate gap in that
  measure; and the 95 % interval of that loss lies below 0. A facts contrast whose cap hits differ by more than 2 points is void.
  Six arms give up to 60 ordered pair-and-text combinations per measure, so a single hit in contrast 3 is a lead to repeat, not a finding.

**Arm U is in** (2026-12-22 22:02 EST, before any matrix was made): Mark cleared the download; `imatrix_unsloth.gguf` at rev `4af51b35`, 13,642,656 bytes, sha256 `0ee5b10b...f1c1` as registered,
1,251 chunks of 8,192 tokens, entries for all 400 IQ3_XXS tensors.

## Addendum 3 (2026-12-22 23:28 EST, before any matrix was made): placement

The smoke stage aborted before anything was measured, as it is meant to: `llama-imatrix` computes logits for every token, and the CUDA code unpacks the Q8_0 output layer to about 4.7 GiB on one card, so the full-size
model does not fit on two P100s for this (also not with the output layer on the CPU). **Everything that runs the full-size file over whole chunks uses four cards, one job at a time** (matrices 30 s per
chunk, `-ub 1024`; reference logits; halves), and every arm's KLD uses its two cards. Sample size, chunks, texts, arms and rules are unchanged.

(The times in the headings of Addendum 3 and of the arm U note were estimates; the commits b620593e and 78f5fad5 and `state.log` have the clock. Both came before the first matrix, 23:53.)
