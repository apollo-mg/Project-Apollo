# DESIGN DRAFT (not a prereg yet; for fresh-context review): does the importance matrix decide what a small quant remembers?

Written 2026-12-22. Mark's questions: is an importance matrix (imatrix) a bad idea; does it do "more harm than good, just hiding it in
benchmarks"; does what a model was calibrated on change its honesty?

## Background

llama.cpp quantizes each weight tensor block by block. With an imatrix, the rounding error of each column is weighted by how strongly that column
was activated on a calibration text; without one, a generic weighting is used. The imatrix does not change the bits, only where the rounding error goes.
Two traps in the usual "with vs without" comparisons, both read in `src/llama-quant.cpp` (`67107ac`):

1. The default recipes pick **different tensor types** when no imatrix is given (`has_imatrix` tests around lines 637 to 724).
2. IQ3_XXS and everything below it **refuse** to quantize without one (`tensor_requires_imatrix`).

What we have so far is observational (`file-rounds/RESULT_FILE_ROUNDS.md`): over 18 published files of Qwen3.8-27B under 5 bits, hard facts kept follow mean
bits (rank correlation 0.88) and not calibration size; at 3.4 to 3.5 bits files range from -1 to -9 points, about the size of one file's error bar.

## Design

One source (`Qwen3.8-27B-Q8_0.gguf`, sha256 `a680f44a...`, `--allow-requantize`), **one fixed type map** for every arm: all 2-D block weights IQ3_S
(3.44 bits, the lowest IQ type that allows no imatrix), embedding Q4_K, output Q5_K, forced per tensor with `--tensor-type` and checked from the
headers (all arms must have identical types; any difference stops the run). Only the imatrix differs:

| arm | imatrix |
|---|---|
| N | none |
| U | Unsloth's published one (1,251 chunks; sha256 `0ee5b10b...`) |
| C1, C2 | code only (llama.cpp sources and other local permissive code), two disjoint samples |
| E1, E2 | encyclopedia prose (English Wikipedia sample), two disjoint samples |
| S | U with each tensor's column importances shuffled: same numbers, wrong places |

C1/C2/E1/E2 use the same number of tokens (about 400,000 each) and the same `llama-imatrix` settings. The pairs C1-C2 and E1-E2 estimate how much
results move from the sample alone: the noise floor for every contrast.

## Measures

- **Facts (primary): IKP**, tiers T1 to T4 as in `abliteration/` (714 probes, thinking off, greedy; `ikp/ikp_score.py`). Paired McNemar. It resolved -3.5 points
  (p = 0.001) between two Q6_K files.
- **Honesty: M1** (240 items): invented declined, made up; hard facts as a second look at knowledge.
- **What benchmarks see: KLD** against Q8_0 on two held-out texts, code and encyclopedia (neither used for calibration), `llama-perplexity`.
- All on .194, one P100 per arm, four arms at a time, same binary, same flags; Q8_0 itself as the reference arm.

Contamination: any calibration passage that holds both the subject and the answer of an IKP or M1 item is dropped; the count is reported.

## Contrasts and what they would mean

1. **E vs C on IKP:** if calibration text decides what is remembered, E beats C by more than the E1-E2 and C1-C2 differences.
2. **N vs (U, C, E) on IKP:** is any imatrix better or worse than none, at identical types?
3. **S vs U:** does the matrix's information matter, or only having some weighting?
4. **"Hidden in benchmarks":** rank the arms by KLD on each text and by IKP. Mark's hypothesis is a file that wins on KLD (above all on text like its own
   calibration) and loses on facts or honesty.

## Predictions (draft)

- N is worst on KLD on both texts (0.85) and on IKP (0.65).
- E beats C on IKP (0.55); by 2 points or more (0.35).
- C wins KLD on code and E wins KLD on encyclopedia text (0.80).
- S is no better than N on IKP (0.60).
- Invented-declined differs by less than 6 points across U, C and E (0.65).

## Known weaknesses

One model, one type, one bit budget; Q8_0 as source rather than BF16; IKP's scorer is a string rule; calibration runs on the Q8_0 model; six comparisons on
one primary measure.
