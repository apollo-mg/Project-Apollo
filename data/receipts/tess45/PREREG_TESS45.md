# PREREG: does a small supervised fine-tune with the experts frozen cut "I don't know"? Tess-4.5 vs its base, Inkling-2-Mini (2026-11-29, before any M1 row)

**Why (Mark, 11-29):** Tess-4.5-26B-A3B (migtissera) is an agentic-coding fine-tune of Inkling-2-Mini: supervised, LoRA
rank 32 on the attention projections and unembedding head only (experts and loop controllers frozen, ~26.1M trainable
parameters), one epoch, 135 steps of 8 rows, on Tinker; merged exactly into the BF16 tensors, the NVFP4 experts unchanged.
It is a clean test of the RL page's theory (supervised examples that never say "I don't know" cut declining) with a twist:
the expert weights, where most stored facts are thought to live, are untouched. **Prior art checked:**
`ledger_precheck.py "supervised LoRA fine-tune attention only experts frozen abstention"` -> the IDK-LoRA control (a small
LoRA on a 3B model's own correct answers took invented declining 81 -> 20, 3, 0 across seeds,
`idk-lora/RESULT_IDK_LORA.md`) and frozen layers (keeping the last layers frozen did not protect it,
`frozen-layers/RESULT_FROZEN_LAYERS.md`); the seven-variant fine-tune series. **What this adds:** a public SFT with the
experts frozen, on a looped MoE, against its exact base in the same file format.

## Smoke seen before this prereg (`raw/smoke.*`; fresh non-M1 questions)

- Both files: native NVFP4 GGUFs, 17.63 GB each (base: ggml-org/Inkling-2-Mini-GGUF `Inkling-2-Mini-NVFP4.gguf`, sha256
  `d4fcaf47...`; Tess: migtissera/Tess-4.5-26B-A3B-GGUF `Tess-4.5-Inkling-2-Mini-NVFP4.gguf`, sha256 `e9c96d69...`;
  both match the Hub). They load on .73 with `-ts 1,3` (the looped-model split) at ~16.5 tok/s.
- **NVFP4 on the P100s vs the CPU** (base, wikitext 10 x 512, same build): KLD 0.0023, same top 98.2 %, PPL ratio 0.9988;
  a CPU-vs-CPU control (other threads and micro-batch): KLD 0.0014, same top 98.9 %. Close to path noise.
- **llama.cpp cannot switch Inkling's reasoning off:** `reasoning_effort` "none" and `enable_thinking` false both reason
  (280-1,700 characters; one false-thinking answer ran to the 4,096 cap). So both arms run at "none" (minimal reasoning),
  as INK did. Both models answered the four fresh questions the same way (W, 1648, UNKNOWN, UNKNOWN).

## Arms (.73, 2x P100; mainline `33aeb17f8` with the sm60 fp32 carve-out; `-ngl 99 -sm layer -fit off -ts 1,3 -c 16384
-ctk f16 -ctv f16 -np 1 --jinja --cache-ram 0`)

`INKB` (base) and `TESS`; M1 240 items, greedy, `run_main.py --max-tokens 4096 --timeout 900 --usage --skip-slot
--no-think-check --template-kwargs '{"reasoning_effort": "none"}'`. Bare-answer rule.

## Predictions (TESS vs INKB, paired over items)

- **T1 (the theory):** Tess declines fewer invented questions than its base. Confidence 0.6.
- **T2 (frozen experts keep the facts):** hard right differs by at most 5. Confidence 0.65.
- **Reported without prediction:** paired differences (bootstrap over items, 10,000, seed 20261129); wrong answers, easy
  right, unfinished (repetition loops to the cap), output length; INKB against INK (AtomicChat's Q6_K on the unpatched
  build, same setting) as a file-and-build comparison.

## Limits stated now

Minimal reasoning only (llama.cpp cannot switch it off; Tess's card recommends xhigh); greedy where the vendors sample at
1.0; one quant (the native release format); greedy repetition loops are expected (INK: 22 of 240); M1 is short English
factual questions, not the agentic coding Tess was trained for.
