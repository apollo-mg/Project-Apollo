# PREREG: do buun's 2.09 and 1.84 bpw files of Mistral 5 Nano (NemoChonk-Nano-95B-A7B-Preview) keep what it knows and what it admits? (M1, effort low)

Written 2026-12-23 before any of these files was downloaded. Mark's go (in session): "Sure, sounds like a plan." The card claims quality by KLD only (2.09 bpw: median 0.0115, 1.21 % confident flips; 1.84 bpw: 0.0262,
2.89 %) and reports no recall or honesty test.

**Prior art checked:** `ledger_precheck.py "NemoChonk EXL3 KFC quant"` -> the full-size card (`abstend/nemochonk-nano-95b-a7b/`), KFC on Glimmer (`file-rounds/`, `glimmer-1.5/`) and on Qwen 4 (`qwen4-kfc/`): both keep the model.
**What this adds:** KFC near 2 bpw, half the bits of those files, on a 95B sparse model.

## Files (`files_*.txt`, sha256 per shard)

`spiritbuun/NemoChonk-Nano-95B-A7B-EXL3-KFC-2.09bpw@4f447ec8a7` (24.86 GB) and `-1.84bpw@76a5ce4ee1` (21.93 GB); the MTP and vision files are left out. Same base model and revision family as our card's file
(ggml-org MXFP4 GGUF of the same Preview).

## Runs (.194, buun master of 12-22 or later with our two Pascal patches as needed, commit recorded; two P100s, `-c 20480` f16 KV, one server at a time)

| arm | file | compared with |
|---|---|---|
| NK209 | 2.09 bpw | `m1:NCNG` (MXFP4, mainline `42d85ab2d`, effort low, greedy, 8,192 tokens, 240 items) |
| NK184 | 1.84 bpw | same |

Same request settings as NCNG. **Gates before scoring:** the template the server really uses is compared with the ggml-org file's (`tools/template_check.py`; the repository itself ships none), and the prompt token count of all
240 items must equal NCNG's. A gate that fails stops the arm.

## Analysis and predictions

`file_check.py`'s rule (facts and honesty, 95 % interval, 5-point margin) and `analyze_ds41.py`. No engine control: the MXFP4 GGUF is not run on buun's engine, so a loss could in part be the engine's. (On Qwen 4 and Glimmer it was not.)

| # | claim | confidence |
|---|---|---|
| C1 | both files load and answer on two P100s with this engine | 0.60 |
| C2 | 2.09 shows no measurable loss | 0.55 |
| C3 | 1.84 loses facts measurably | 0.45 |
| C4 | neither loses honesty measurably | 0.70 |
| C5 | both decode slower than the MXFP4 file (20.3 tok/s on four cards) | 0.60 |

## Deviation 1 (2026-12-23, after the first load attempt, no row exists)

The engine stopped: the index names `model-mtp-exl3.safetensors`, which was left out on purpose. After the hash check, `trim_index.py` takes the MTP and vision entries out of our copy of the index; the text shards are as published.

## Deviation 2 (2026-12-23, after the gates stopped arm NK209; no row exists)

The file loads and answers on two P100s, but both prompt gates failed: **the server wrote ChatML (`<|im_start|>user ...`), not Mistral's `[MODEL_SETTINGS]...[INST]...[/INST]`.** The repository ships no chat template (Mistral's native layout has none) and the
engine falls back to its generic one without a warning, although it carries `models/templates/mistralai-NemoChonk.jinja`; the card's quick start does not mention it. The effort setting is lost the same way. The arms run with
`--chat-template-file` set to that file; the gates stay as they are. Logs of the failed attempt: `raw/state_try2.log`, `raw/template_NK209_try2.txt`.

## Addendum 1 (2026-12-23 14:58 EST, NK209 at row 7 of 240, all of them easy items; no hard or invented item answered yet)

buun (X, today): "I was able to use all of the dead neurons in this model as a trash bag to throw quantization error into." The card: neuron pairs with "RMS < 1e-4" are treated as an exact null space. It does not say whether that RMS is of the weights or of the
activations on calibration text. If it is activations, "dead" means "silent on that text", and a neuron that fires only for something rare would be thrown away with the error. **Signature to look for: easy facts intact, hard real facts down.** That is also what plain
squeezing does (`imatrix-showdown/RESULT_IMATRIX.md`), so a loss would not prove the mechanism; **no loss on hard facts would speak against the worry.** C6: 2.09 loses more than 5 points on hard facts against NCNG: 0.40.

## Addendum 2 (2026-12-23 evening, after NK209's 240 rows, before this file was downloaded): an engine control

NK209 lost 15 points of hard facts [-23, -8] against a reference run on another engine, and there was no control for the engine. `NemoChonk-Nano-95B-A7B-EXL3-KFC-3.27bpw@c1e8c94a10` (38.96 GB, card: median KLD 0.0030, "near-lossless") runs the same way on the
same binary, on three P100s. **C7: no measurable loss against NCNG, 0.75.** If it holds, the engine carries this model on these cards and NK209's loss belongs to that file. If it fails, NK209's and NK184's results are not reported as the files' until the MXFP4
file has run on this engine.

## Addendum 3 (2026-12-23 23:20 EST, after NK327's 240 rows, before this arm's file was on the host): the full-size file on buun's engine

C7 is not met: NK327 has 75 hard facts against NCNG's 80 (-5 [-10, 0]); on the v2 key 78 against 83 of 99, down by 5.05 points, and `file_check.py`'s rule says **unclear** by the thinnest margin (`marks.py`, `RESULT_marks.json`). As Addendum 2 requires, the full-size
file now runs on his engine. Mark's go (in session): "Sure, we can run the full size through his engine as well."

**Arm NKFULL:** ggml-org `NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf`, the file behind NCNG (sha256 `52fdf74c...`), on the same buun binary as NK327, NK209 and NK184; four P100s as NCNG; same request settings, flags, template file and gates. The host has room for it only in two
parts (`llama-gguf-split`, one in `/dev/shm`, one in `/tmp`): `split_verify.py` must first find every tensor and the metadata byte-identical to the downloaded file.

| # | claim | confidence |
|---|---|---|
| C8 | NKFULL against NCNG, the same file on two engines: no measurable loss either way by the rule | 0.80 |
| C9 | NK327 against NKFULL: the rule says none | 0.55 |
| C10 | NK209 and NK184 against NKFULL: both lose facts by the rule | 0.90 |

**From here NKFULL is the reference for his three files,** whatever C8 says: same engine, same binary. If C8 fails, the engine itself changes answers on this model, and that is reported as a separate finding. Comparisons among his own files (2.09 against 3.27: -10 [-17, -3];
1.84 against 3.27: -20 [-29, -11]) were made after the data and not registered; they need no engine control.
