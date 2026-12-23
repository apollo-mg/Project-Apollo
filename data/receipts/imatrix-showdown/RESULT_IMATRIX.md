# RESULT: an importance matrix helps a 3-bit Qwen3.8-27B, far less on facts than on KLD; what text it was made from changes the file and not what the file knows; the two halves do not depend on each other

2026-12-22 23:53 to 2026-12-23 13:41 EST, .194, llama.cpp `42d85ab2d` with our sm_60 patches. Preregistered in `PREREG_IMATRIX.md` (three addenda, all before the first matrix). Analysis: `analyze_imx.py`, committed before any score; `RESULT_IMX.json`.
Every file has the same tensor types (400 tensors IQ3_XXS, embedding Q4_K, output Q5_K, 11.39 GB); only the matrix differs.

| file | matrix | facts, % of 714 (IKP) | hard, of 100 | declined, of 100 | mean P(UNKNOWN), invented | KLD encyclopedia | KLD code |
|---|---|---|---|---|---|---|---|
| Q8_0 (source) | | **74.4** | 50 | 60 | 69.9 | 0 | 0 |
| F | all ones: no information | 66.1 | 30 | 73 | 83.6 | 0.168 | 0.140 |
| C1, C2 | code | 68.1, 68.2 | 38, 38 | 75, 76 | 88.8, 93.3 | 0.113, 0.111 | **0.080, 0.080** |
| E1, E2 | encyclopedia | 67.8, 68.5 | 38, 40 | 72, 72 | 91.8, 92.1 | **0.101, 0.099** | 0.099, 0.102 |
| U | Unsloth's, 1,251 chunks | 67.4 | 36 | 68 | 93.3 | 0.108 | 0.093 |

**Stop check:** two matrices of different text give files that differ 3.9 times [3.7, 4.1] as much as two of the same text: GO.

## Contrasts (paired per question, bootstrap)

| contrast | facts, points | mean P(UNKNOWN), points |
|---|---|---|
| 1. information: mean(C1 C2 E1 E2) - F | **+2.0 [-0.04, +4.1]** | **+7.9 [+5.7, +10.3]** |
| 2. text: E - C | **0.0 [-1.9, +1.9]** | +0.9 [-0.5, +2.4] |
| replicates: C2 - C1; E2 - E1 | +0.1; +0.7 | **+4.5**; +0.3 |
| U - mean(E1 E2) (descriptive) | -0.8 [-2.7, +1.1] | +1.4 [+0.4, +2.5] |

3. **Hidden in the benchmark: one pair of the 60 or so meets the rule and it is not evidence.** C1 has a lower code KLD than U and a mean doubt 4.53 points lower, against a replicate gap of 4.52, and that gap is C1 against its own twin C2, which equals U.

## Part 2: do the halves depend on each other? Both / (lower + upper), KLD

| | encyclopedia | code |
|---|---|---|
| F | 0.98 [0.96, 1.00] | 0.96 [0.91, 1.01] |
| E1 | 0.99 [0.97, 1.01] | 0.93 [0.90, 0.97] |

| prediction | result |
|---|---|
| I1 real matrices beat F on KLD on both texts (0.85) | **holds:** -33 to -41 % on encyclopedia, -27 to -43 % on code |
| I2 real matrices beat F on facts by 2 points or more (0.55) | **borderline:** +2.0, the interval touches 0 |
| I3 C wins KLD on code, E on encyclopedia (0.80) | **holds** |
| I4 E beats C on facts by 2 points or more (0.35) | **fails:** 0.0 |
| I5 some pair shows contrast 3 (0.25) | one pair by 0.01 points; not counted as a finding |
| I6 the halves' ratio within 0.8 to 1.25 for both (0.65) | **holds** |

## Reading

- **Mark's question, "is imatrix doing more harm than good, hidden in the benchmarks?": no sign of harm.** A matrix probably helps facts a little (exploratory, M1 hard: +8.5 [+1.5, +15.8]). What the benchmark hides is the size of it: KLD improves by a
  third or more while the facts gain is about a quarter of the loss.
- **The loss itself is the large effect.** The four files with a matrix know 6.2 points less than Q8_0 [-8.6, -4.0], F 8.3 less. Nearly all of it is in the hard tiers (T3 69 to 52-56 %, T4 30 to 16-23 %); T1 is untouched.
- **KLD rewards the text it is measured on.** Code matrices win on code, encyclopedia matrices on encyclopedia, and neither knows more. A KLD table made on text like its own calibration text flatters the file.
- **Mark's second question, two layers that work together:** a break would make both halves together worse than their sum. They are equal or slightly better, with and without a matrix. This tests halves, not pairs of layers.
- **Every 3-bit file declines more invented questions than Q8_0** (68 to 76 against 60). The matrix raises the inner lean towards UNKNOWN further, without moving the count (exploratory: +0.8 [-5.0, +6.8]).
- **For the Unsloth note:** their current matrix does about as well as any here in the same recipe, so the drop between their two UD-IQ3_XXS files is not explained by the matrix. Those differ in size (11.91 to 10.93 GB) and in where the bits go (layers 8 to 19 at 2.3).

## Limits

One model, one type, one budget, one engine; matrices from 400,000 tokens (U: 10 million); thinking off. Facts resolve about 2 points, M1 counts about 11. Made from Q8_0, not from full precision.
