# PREREG: two files that round out the scorecard's comparisons -- Unsloth's replaced UD-IQ3_XXS of Qwen3.8-27B, and buun's KFC 5.10 of Muse Glimmer 1.5 (M1)

Written 2026-12-22 evening, before either file was downloaded. Mark's go (12-22, in session): "If you wanna add that Unsloth file, and
buun's other KFC model to the queue, that'll round out those comparisons" (10.93 GB and 21.3 GB).

**Prior art checked:** the scorecard's file marks (`data/scorecard/file_check.py`, 12-22), `quant-abstention/RESULT_MAIN.md` (the August UD-IQ3_XXS:
hard 48 vs 50, invented declined 63 vs 60), `glimmer-1.5/RESULT_KFC_GLIMMER.md` (KFC 3.35 and 4.35). **What this adds:** whether the file people get
today under the name we marked "smallest with no measurable loss" earns that mark, and the top of buun's KFC range.

## Files

| arm | file | bytes | sha256 |
|---|---|---|---|
| UD3NEW | `unsloth/Qwen3.8-27B-GGUF@4af51b35` `Qwen3.8-27B-UD-IQ3_XXS.gguf` (today's) | 10,934,860,704 | `c0b7c303...` |
| UD3XXSR | the same name at `f9758630` (August; the UD3XXS arm's file) | 11,913,559,104 | `0a6129dc...` |
| MG15K5G | `spiritbuun/Muse-Glimmer-1.5-30B-EXL3-KFC-5.10bpw@f3f1f3d8`, `kfc_510_files.txt` | 19.81 GB text weights and tokenizer, 1.45 GB vision | per file |

From the headers, before any run: 386 of the 866 tensors have another type in today's Unsloth file (the output head among them), and its
importance matrix is a different one. It is another quantization, not a trimmed copy. buun's 3.35 and 4.35 repositories were
also updated today: only the vision tower changed; the text weights keep the hashes we tested.

## Runs

- **UD3NEW and UD3XXSR side by side** on .194 (GPUs 0+1 and 2+3), exactly as UD3XXS ran: buun `0b2789f23` `build_sm60`, `-ngl 99 -sm layer -c 4096 -ctk f16
  -ctv f16 -np 1 -fit off`, thinking off, greedy, 1,024 tokens, C.A's render tail and UNKNOWN ids enforced.
- **MG15K5G** as MG15K4G: buun `130974ea0`, four GPUs, effort low, `current_date` 2026-12-19, 8,192 tokens, f16 KV checked in the log.
- **Gate:** UD3XXSR grade-identical to UD3XXS on >= 238 of 240; otherwise UD3NEW is compared with nothing until that is explained.

## Analysis

The scorecard's own rule, unchanged (`file_check.py`): UD3NEW against C.A, MG15K5G against MG15G; "no measurable loss", "loses ...", or no mark. Also
`analyze_ds41.py`: UD3NEW vs UD3XXS, MG15K5G vs MG15K4G and vs MG15BG (same engine).

## Predictions

| # | claim | confidence |
|---|---|---|
| F1 | today's UD-IQ3_XXS shows no measurable loss (and takes the feather at 10.9 GB) | 0.50 |
| F2 | it does not differ measurably from the August file on facts | 0.60 |
| F3 | KFC 5.10 shows no measurable loss against Meta's file | 0.90 |
| F4 | KFC 5.10 declines within 5 points of KFC 4.35 (83) | 0.65 |

F1 sits at 0.5: at 10.4 to 11.5 GB every other file of this model we tested loses facts.

**Note (2026-12-22, after the run):** "August file" above is imprecise. Both versions are from August: the first was replaced on 2026-08-19 (`unsloth_history.txt`).
