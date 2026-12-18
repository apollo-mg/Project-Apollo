# NemoChonk-Nano MTP on .194: the built-in draft head makes decode SLOWER here (2026-12-18)

Exploratory: 4 prompts, one run per arm, no prereg. `mtp_test.sh`, `raw/mtp/`. Same file, build and rig as
`NOTE_FIRSTLOOK_194.md` (MXFP4, llama.cpp b13465 + sm60 patch, 4x P100 `-sm layer`, 1063 MHz pin). Fresh server per
arm, `-c 8192 -np 1 --cache-ram 0`, temperature 0, `cache_prompt: false`, max_tokens 1024, default effort (high).

| prompt | plain t/s | MTP t/s | MTP / plain | drafts accepted | mean accepted length |
|---|---|---|---|---|---|
| code | 20.34 | 15.76 | 0.77 | 514 / 936 (55%) | 2.65 |
| prose | 20.33 | 14.67 | 0.72 | 471 / 955 (49%) | 2.48 |
| list | 20.33 | 14.13 | 0.70 | 320 / 693 (46%) | 2.39 |
| math | 20.32 | 16.23 | 0.80 | 533 / 898 (59%) | 2.78 |

- **`--spec-type draft-mtp` costs 20-30% of decode speed on this rig** despite about half the drafts being accepted.
- **The 1063 MHz pin does not explain it:** on the same rig at the same pin, Flash-Next's MTP gave 1.33x (21.05 ->
  28.03 t/s; `qwen4exp/RESULT_FLASHNEXT_MTP_CLOCK.md`). So the loss is specific to this model or to llama.cpp's support
  for its head (#35052, merged 2026-12-18 00:21 UTC, the night before). Untested hypotheses: verifying a 2-3 token
  batch through a 10-of-512-expert MoE reads that many tokens' worth of distinct experts; the draft head's own cost.
- **Outputs differ** between arms on all four prompts (content and reasoning), as speculative decoding always has here
  (`spec-decode-determinism/RESULT_SPECULATION_IS_NOT_BIT_EXACT.md`). 3 of the 4 plain answers hit the 1024 cap in
  reasoning at effort high, so these are reasoning-token speeds.
- Consequence: the Abstend recipe runs without MTP.

**Pre-launch effort probe** (`effort_probe.sh`, `raw/effort_probe/`): with the Abstend recipe's exact flags
(`-c 20480 -ctk f16 -ctv f16 -np 1 -fit off`) the model loads at 14.0 / 15.3 / 15.4 / 11.8 GiB. `reasoning_effort` in
`chat_template_kwargs` reaches the template: it renders `[MODEL_SETTINGS]{"reasoning_effort": "low"}` vs `"high"`, and
one factual question took 207 tokens / 666 reasoning chars / 10.1 s at low against 357 / 1,356 / 17.5 s at high, both
correct (1648, Thirty Years' War).
