# PREREG: do buun's EXL3-KFC files keep Qwen4-35B-A3B, and what do they cost in speed on a P100? (3.00, 3.25, 3.50 bpw; M1, thinking off)

Written 2026-12-22 evening, before any of these files was downloaded. Mark's go (12-22, in session): "Yeah might as well test both his KFC
models." His expectation, recorded: "his fancy math probably can't find parity with older quant methods on my hardware when factoring in
performance."

**Prior art checked:** `glimmer-1.5/RESULT_KFC_GLIMMER.md` (KFC keeps Glimmer, at 0.51x the decode speed of Meta's Q4_K on the same engine),
`qwen4-engines/RESULT_BUUN_QWEN4.md` (buun matches mainline on UD-IQ4_XS), `strata-qwen4/` and `qwen4-uncensored/` (the other Qwen 4 files). **What
this adds:** KFC on a sparse model, where only about 3B weights are active per token, and on ONE 16 GB card, which no Qwen 4 file that kept
the model has done here. The card's own evaluation is KLD; it reports no recall or honesty test.

## Files (sha256 per file; `files_*.txt`)

`spiritbuun/Qwen4-35B-A3B-EXL3-KFC-{3.00@6bb0e93d, 3.25@3d077c79, 3.50@7dc8fb47}bpw`: 15.9, 17.1 and 18.2 GB, plus one shared 20.80 GB n-gram table (the same
sha256 in all three), kept in host RAM. By whole download they are 36.7 to 39.0 GB, more than UD-IQ4_XS (32.0); their claim is GPU memory:
12.7, 13.9 and 14.9 GiB by the card.

## Runs (.194, buun `130974ea0` `build60`, one server at a time, so decode speeds are clean; 1,063 MHz)

| arm | file | cards |
|---|---|---|
| QK4B (engine control) | ggml-org Q8_0, the QW4G file | 4, `-c 20480` as QW4G |
| QK300, QK325, QK350 | KFC 3.00, 3.25, 3.50 | **1**, `-c 4096` |

All: `-ngl 99 -ctk f16 -ctv f16 -np 1 -fit off --cache-ram 0 -lv 4`, thinking off, greedy, 1,024 tokens, `--neutral-penalties`. Prompt hash must equal
`78ff2da9...` on every server. If a tier does not fit on one card it runs on two and that is reported. GPU memory in use is recorded.

## Analysis

`data/scorecard/file_check.py`'s rule against QW4G (the card's reference), and `analyze_ds41.py` against QK4B (same engine). Speed: median decode over the
240 answers, as every arm here reports it; against QK4B (four cards) and, for context only, UD-IQ4_XS on buun (45.9 tok/s, two cards, .73 at 1,328 MHz).

## Predictions

| # | claim | confidence |
|---|---|---|
| K1 | QK350 shows no measurable loss | 0.85 |
| K2 | QK300 shows no measurable loss | 0.65 |
| K3 | every tier fits and runs on one P100 | 0.70 |
| K4 | Mark's: every tier decodes slower than the Q8_0 GGUF on the same engine | 0.65 |
| K5 | the gap is smaller than Glimmer's: at least 0.6x of QK4B | 0.55 |

## Limits

Thinking off only; one run per arm; decode on short answers. A P100 lacks the instructions EXL3's kernels were tuned for, so nothing here says how
KFC runs on newer cards.

## Deviation 1 (2026-12-22 21:35 EST, before any scored row exists)

The control QK4B died on its first request (0 rows): `dsv4-hc.cu:7213: hc_mix: unsupported token count 13`. Since `db489d1a8` (12-06; still so in his newest `0be2b7c28` of 12-22) buun's Qwen 4 graph uses the
fused `dsv4_hc_mix` for batches of up to 16 tokens when the hyper-connection weights are BF16; the 9-to-16 kernel needs Ampere tensor cores, and older cards fall
through to a switch that ends at 8. The stock binary answers prompts of 4 and 8 tokens and dies on 17 (split 13 + 4). **All four arms therefore run on `130974ea0` plus
one number** (`max_fused_nt` 16 -> 8 for BF16, `tools/patches/buun-qwen4-hcmix-pascal.patch`): batches of 9 to 16 tokens use the ordinary unfused path that longer batches
already use. Checked before use: every prompt length from 1 to 20 and 31, 64, 65, 94, 200 answers. Patched binary sha256 `cbeb5062...`, stock `02b0ebfe...` kept beside it.
QK4B is run again, alone, same flags, after the three KFC arms (`run_qk4b_redo.sh`).

## Deviation 2 (2026-12-22 21:40 EST, before any scored row exists)

QK300 then failed to load, on one card and on two: `prepare_file: preparing per_layer_token_embd.weight (19836.87 MiB) in /dev/shm/q4kfc/3.00 ... Disk quota exceeded`. The loader stages a
second copy of the n-gram table beside the model, and table + tier + copy exceed the 48.6 GiB quota. **Placement mistake, not a property of the file; it says nothing on K3.** All arms start again from
`run_kfc_q4b.sh`: control first, then the three tiers, `LLAMA_CACHE=/tmp/q4kfc_stage` (a separate RAM disk), everything else unchanged. It replaces `run_qk4b_redo.sh`, which never ran.

## Deviation 3 (2026-12-22 22:00 EST; QK4B has its 240 rows, no KFC row exists)

The download loop of the first chain kept running on .194 after I stopped that chain, finished the 3.25 files on its own and filled the quota together with 3.00, whose download was cut short (size check failed,
arm skipped, nothing loaded). `run_kfc_q4c.sh`: same flags and gates, control not repeated, order 3.25, 3.50, 3.00 (the three whole 3.00 shards are parked in /tmp), every file checked by size and hash again.

(Times in the headings of Deviations 1 to 3 were estimates and run up to seven minutes late; the commits are 822e0232, 53fe73e0 and bb1cd475, and `state*.log` has the clock.)
