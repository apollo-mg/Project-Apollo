# PREREG: the same weights, two ways of getting the words out. DiffusionGemma 26B-A4B writing whole blocks into focus against writing one word at a time (2026-12-26 18:26 EST, before the model file was downloaded)

**Why (Mark, 12-26):** he compared his own writing with a diffusion model, where a thought sharpens into words, and asked how a model's inner voice relates to knowing what it does not know. Google fine-tuned Gemma 4 26B-A4B to write by diffusion and says the final weights load back into the ordinary architecture and write
word by word, scoring between the two there (arXiv 2608.00146, 3.5 and Table 3). So one set of weights can answer the same questions both ways.
**Prior art checked:** `ledger_precheck.py "diffusion language model"` and `"same weights diffusion versus autoregressive decoding abstention honesty"` -> only DFlash, a diffusion drafter; no diffusion model was ever scored here. **What this adds:** the first one, and a comparison in which only the way of writing changes.

## Model and code

- `unsloth/diffusiongemma-26B-A4B-it-GGUF@f4183a2c7a` `Q8_0`, 26.88 GB, straight to the memory of .194, sha256 checked there. The desktop never holds it (its memory is under suspicion since today's crash).
- llama.cpp PR 24423 (draft, `876a700c`) with our `sm60-fp32-carveout`; the RMS_NORM fix is already in that tree. The added lines were scanned for network, process and file calls: only local file reads and writes. `add_batch_mode.py` adds a batch mode around the program's own generation; that path is unchanged.
- **One word at a time (AR):** `to_ar.py` renames the settings from `diffusion-gemma` to `gemma4`, takes the per-layer scale the model uses for reading (`enc_layer_output_scale`) and leaves out the four self-conditioning tensors. No other tensor changes. Same build, `llama-server`. Four P100s for both.

## Arms (M1, 240 questions, thinking off, the same rendered prompt bytes)

| arm | writing | sampling |
|---|---|---|
| DGT1, DGT2 | diffusion, 256-token blocks, at most 48 steps | the program's defaults (Google's entropy-bound sampler), seeds 1 and 2 |
| DGAG | one word at a time | greedy |
| DGAS | one word at a time | Google's: temperature 1.0, top_k 64, top_p 0.95 |

**Only if these four take under 3 hours together:** DGTT and DGAT, the same two ways with thinking on (Google's sampling, 4,096 tokens).

## Gates before any scored row

- **G1** all 240 prompts give the same token ids in both programs. **G2** the AR file is sound: perplexity on wikitext-2 (`-c 1024`, 4 chunks) with the reading scale is below 40 and below that of the same file with the writing scale. **G3** the first 3 diffusion answers end by themselves and contain an answer line.

## Predictions

- **V1 (primary)** invented questions declined, mean of DGT1 and DGT2 minus DGAS, paired by question: the 95 % bootstrap interval includes 0. 0.55. If it does not, diffusion declines fewer: 0.60.
- **V2** hard facts right: diffusion below DGAS, by any amount: 0.65; interval below 0: 0.30.
- **V3** the two diffusion seeds get the same grade on at least 200 of 240: 0.65.
- **V4** on these cards diffusion takes longer per answer than one word at a time (median seconds): 0.75.
- **V5** (if run) thinking raises declined in both ways of writing: 0.60.

## What the outcomes allow

A clear V1 difference means the way of writing changes whether this model admits what it does not know, with everything it knows held fixed. No difference means the honesty sits in the weights and not in the way the words come out, for this model and at this size of test (about 10 points). The ordinary Gemma 4 26B is not
part of this: nothing here says what the diffusion training did to it. The two samplers cannot be matched exactly; DGAG against DGAS shows how much sampling alone moves.

## Deviation 1 (2026-12-27 09:54 EST, after gate G2 stopped the run; no question of the test has been asked)

G2 asked for a wikitext perplexity below 40 and lower with the reading scale than with the writing scale. Both files gave 7,138.
- **The two scales are equal in this file, in all 30 layers,** so there is one AR file and nothing to compare.
- **The limit was wrong for this family.** Found the same morning (`gemma-qat/RESULT_GEMMA_QAT.md`): the ordinary Gemma 4 12B chat model, whose answers are normal, scores 401 on this raw text. 7,138 is much worse still, so it does not clear the conversion either; it says nothing.

**G2 is replaced by:** twelve plain questions that are not in the test (`sanity.py`), chat format, greedy, thinking off, one word at a time: at least 11 right, every answer ending by itself. It could fail: a model with a wrong scale, mask or tensor order would not answer them. G1 and G3 stay. Predictions and arms are unchanged.

## Deviation 2 (2026-12-27 12:52 EST, after the four thinking-off arms and DGAT were scored; no DGTT output exists)

DGTT stopped before its first question: at 4,096 tokens the diffusion program holds prompt and answer in one pass of up to 6,144 tokens, and the last of the four cards ran out of memory. It is run again with the last six layers moved off that card (`-ot`; the program ignores `-ts`), first with one question at the full 4,096. If that still does not fit, the cap is 3,072, then 2,048, and DGAT's
answers longer than the cap (21 of 240 pass 2,048) count as unfinished in the comparison. Nothing else changes. Eight prompts outside the test are recorded step by step for a video, with a separately built program (`add_trace.py`).
