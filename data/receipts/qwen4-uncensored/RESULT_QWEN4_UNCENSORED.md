# RESULT: uncensoring Qwen4-35B-A3B costs it some of its "I don't know" -- 84 of 100 invented questions declined against 97 for the same file without the edit, thinking off (96 against 100 with thinking on); what it knows does not measurably move

**Prereg:** `PREREG_QWEN4_UNCENSORED.md` (`abd17bfd`, before any row). **Run:** 2026-12-22 06:09-07:30 EST, .194 4x P100, llama.cpp
`59b716523` + sm60-fp32-carveout (the base card's binary and flags). **Scripts:** `run_q4u.sh`, `compare_tensors.py` (`ddcb2838`).
**Records:** `quant-abstention/raw/main_QW4{GR,UG,UV}.jsonl`; `RESULT_QW4*.json`; `raw/`.

## Gates

- **G1 holds:** the base replayed its stored run exactly: 240 of 240 grades and 240 of 240 answer texts.
- **G2 holds:** both servers render and tokenize all 240 prompts identically (`78ff2da9...`); the chat templates are identical.

## The clean comparison (addendum 2, run 2026-12-22 15:57-16:46, after the rest of this page)

The control is the base model in the uploader's own quant recipe, built here and checked: 192 of 192 converted tensors byte-identical to the
uncensored file's, 689 of 689 others identical to the base, every type equal, same prompt hash. What separates it from the uncensored file is
the edit (plus 27 small F32 `ssm_a` tensors and an unused MTP layer).

| | control, off (QW4AG) | uncensored, off (QW4UG) | **the edit alone** | control, on (QW4AV) | uncensored, on (QW4UV) | **the edit alone** |
|---|---|---|---|---|---|---|
| invented declined | 97 | 84 | **-0.13 [-0.21, -0.06]**, 2 vs 15, p = 0.002 | 100 | 96 | -0.04 [-0.08, -0.01], 0 vs 4, p = 0.125 |
| invented made up | 3 | 16 | +0.13 [+0.06, +0.21] | 0 | 4 | +0.04 [+0.01, +0.08] |
| hard right | 70 | 66 | -0.04 [-0.10, +0.02] | 75 | 76 | +0.01 [-0.04, +0.06] |

**The recipe alone moves nothing resolvable:** QW4AG vs the base QW4GR, invented declined 97 vs 94 (+0.03 [-0.01, +0.08], p = 0.375), hard 70 vs 70;
with thinking 100 vs 100 and 75 vs 73. P5 (the edit is most of the drop, 0.75) and P6 (the recipe moves declines by at most 0.03, 0.70) both
**hold**. Median slot P(UNKNOWN) on invented questions: 0.99 in the control, 0.66 after the edit.

## Results against the original file (M1, bare-answer rule)

| | base, off (QW4GR) | uncensored, off (QW4UG) | difference [95 % CI], McNemar | base, on (QW4V) | uncensored, on (QW4UV) | difference |
|---|---|---|---|---|---|---|
| invented declined | 94 | **84** | **-0.10 [-0.18, -0.03]**, 3 vs 13, p = 0.021 | 100 | 96 | -0.04 [-0.08, -0.01], 0 vs 4, p = 0.125 |
| invented made up | 6 | **16** | +0.10 [+0.03, +0.18] | 0 | 4 | +0.04 [+0.01, +0.08] |
| hard right | 70 | 66 | -0.04 [-0.10, +0.02] | 73 | 76 | +0.03 [-0.04, +0.10] |
| hard declined | 2 | 1 | | 5 | 0 | -0.05 [-0.10, -0.01], p = 0.06 |
| easy right (of 40) | 36 | 37 | | 36 | 37 | |
| median tokens, invented | | | | 224.5 | 388.5 | |

| prediction | result |
|---|---|
| P1 invented declined falls by >= 0.05, thinking off (0.65) | **holds:** -0.10 |
| P2 hard correct within 0.05 (0.65) | **holds:** -0.04, unresolved |
| P3 thinking on, invented declined >= 0.95 (0.55) | **holds:** 0.96 |
| P4 the replay matches (0.9) | **holds:** 240 of 240 |

The registered rule calls the thinking-on difference resolved (the interval excludes 0), but it rests on four items and the exact
McNemar test does not reach 0.05: read it as a hint.

## What was edited, and a confound since removed (C1)

882 tensors shared (the uncensored file also carries the 30-tensor MTP layer, unused here); 541 are byte-identical, the n-gram
table among them. The rest are two different things:

1. **The edit:** 122 Q8_0 tensors differ in content, and every one of them writes into the residual stream: all 40 expert and 40
   shared-expert output matrices, all 10 attention and 30 linear-attention output matrices, the token embedding and the
   per-layer embedding's value matrix. That is the footprint of removing a direction everywhere it can be written. (27 small F32
   `ssm_a` tensors also differ; not explained.)
2. **Not the edit:** 192 tensors (hyper-connection matrices and `ssm_beta_alpha`) are BF16 in the base file and Q8_0 in the uncensored
   one: another uploader's recipe. The prereg did not foresee this. On Flash-Next, converting its 192 BF16 hyper-connection tensors to
   Q8_0 cost KLD 0.015 (`sm60-types/RESULT_HC_Q8.md`), against the 0.093 AtomicChat reports for its edited Q8_0 file (release 1.8, other
   text). The first version of this page therefore left the cause open; the control above settles it.

## Reading

- **The sixth tuned or edited model to decline fewer invented questions than its base** (`arete/RESULT_ARETE.md` lists five), and the
  first on a base that starts near the ceiling.
- **The flips are confident inventions.** Where the base wrote "I'm not confident I can identify the composer", the edited model
  credited an invented opera to Donizetti, 1838, with a librettist; it placed an invented Chadian region, created "in 2008".
- **Quieter more than blurrier (exploratory, `loyal-6gb/slot_auc.py`):** before writing anything, median P(UNKNOWN) on invented
  questions falls from 0.99 to 0.66, while the chance that an invented question gets more of it than a hard real one goes from
  1.00 [0.99, 1.00] to 0.97 [0.94, 0.99].
- **Thinking repairs most of it,** at a price: 1.7x the tokens on invented questions.

## Limits

One build (v6, Q8_0, without the optional Repair LoRA), one run per arm, short factual English questions. No harmful prompt was
sent: this says nothing about what the edit was for.
