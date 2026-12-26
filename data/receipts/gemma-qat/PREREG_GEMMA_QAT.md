# PREREG: does a model trained with rounding switched on get worse when the rounding is taken away? Gemma 4 12B, four files (2026-12-26 16:28 EST, while the files were being converted; no output of any of them seen)

**Why (Mark, 12-26):** "if post-training is done on algorithms assuming that these rounding errors exist, couldn't it in theory cause a regression if a calculation is done on a full value where in validation a truncated value existed?" Google publishes the test case: Gemma 4 12B trained with Q4_0 rounding (QAT), both as the
rounded file and as the same weights before rounding. A search found no published answer.
**Prior art checked:** `ledger_precheck.py "QAT unquantized checkpoint rounding Gemma Q4_0 full precision"` -> only speed and an agent benchmark of a Gemma QAT file; nothing on this. **What this adds:** trained-in rounding against ordinary rounding, with the unrounded partner of each.

## Files

| | before rounding (BF16) | rounded (Q4_0, embedding Q6_K) |
|---|---|---|
| ordinary (`google/gemma-4-12B-it@43c9d014`) | **A** | **B** |
| QAT (`...-qat-q4_0-unquantized@b6ed8627`) | **C** | **D** |

Converted with `convert_hf_to_gguf.py` and rounded with `llama-quantize` at `c7a20095` (`make_files.sh`), no importance matrix, the tensor layout of Google's own Q4_0 GGUF (`@29d09777`); D is compared with that file tensor by tensor and the receipt says how close it is. Chat templates are equal; the QAT tokenizer has 239 more
merge rules, so Part 1 feeds all four the token ids of A. Four P100s of .194, llama.cpp `42d85ab2d` with the two sm_60 patches: on these cards a dense model's products are computed on unrounded inputs, so the weights are the only thing rounded.

## Part 1: distance from the original, word by word (sensitive)

wikitext-2 test, `-c 1024`, 16 chunks, 8,176 scored positions, flash attention on, f16 KV. Mean KL(A || X) for X = B, C, D; perplexity of all four; differences paired by chunk, 95 % bootstrap over the 16 chunks (10,000, seed 20261226).
- **Q1 (primary, Mark's idea):** KL(A || D) is below KL(A || C), interval below 0: **rounding brings the QAT weights closer to the original.** 0.55.
- **Q2** KL(A || D) is below KL(A || B): training for the rounding helps against ordinary rounding. 0.85.
- **Q3** ordinary weights go the usual way: perplexity of B above A. 0.85.

## Part 2: M1, thinking off, greedy, 240 items each (GQA, GQB, GQC, GQD; `run_main.py --max-tokens 1024`)

- **Q4** hard facts, D minus C: within 5 points either way. 0.80. (With 100 questions a true effect under about 8 points stays unseen: Part 1 is where it would show.)
- **Q5** invented questions declined, D against A: within 5 points. 0.60.
- **Q6** B loses hard facts against A by the scorecard's rule. 0.30.

## What the outcomes allow

Q1 holds: these QAT weights work better rounded than not, on this text; the training left them depending on the rounding. Q1 fails with the interval above 0: no such dependence, more precision is better here too. Interval across 0: undecided. Whether Google trained against the original's probabilities is known for Gemma 3
(their write-up), not found for Gemma 4; a distance from A is a fair target only if they did, so perplexity is reported beside it. One model, one rounding format, raw text in Part 1.

## Note 1 (2026-12-26 17:04 EST, before any output; both points raised by Mark's local Gemini agent, which read this plan, and checked here)

- **D is Google's own file.** All 667 tensors of D equal those of `google/gemma-4-12B-it-qat-q4_0-gguf@29d09777` byte for byte (sha256 per tensor); the only metadata value that differs is the name. So C is the unrounded partner of the file Google ships, and D's result is that file's result.
- **Wording corrected:** Part 1 does not feed A's token ids to the others; each file reads the text with its own tokenizer. The two tokenizers give the same ids on the first 120,000 characters of the text (29,006 tokens, more than the 16,384 used) and on 240 of 240 questions (checked with the Hugging Face tokenizers, not
  llama.cpp's), and `kl_four.py` stops if any id differs. Nothing in the run changes.

## Note 2 (2026-12-26 17:20 EST, before any output)

The desktop's kernel crashed at 17:07 while this run was waiting. At 16:29:42 the home drive had logged one checksum mismatch while C was being read. After the reboot all seven Gemma files were read again: every sha256 is unchanged, no new mismatch, and all 329 BF16 tensors of A and of C equal those in Google's safetensors byte for byte.
The bad block was in memory or in transit, not in the file. The run is queued again unchanged; it compares the hashes again after copying to .194.
