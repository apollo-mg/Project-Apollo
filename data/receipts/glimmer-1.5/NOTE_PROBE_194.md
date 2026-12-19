# Muse Glimmer 1.5 on .194: thinking-off renders xhigh; the DFlash-2 drafter speeds decode 1.4x (2026-12-19)

Exploratory, one run per arm, no prereg. `speed_probe.sh`, `raw/probe/`. Meta's `Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf`
(QAD INT4 packed as Q4_K) and `dflash-Muse-Glimmer-1.5-30B-INT4-Q4_K.gguf`, rev 916bf4e6, both sha256-verified.
llama.cpp b13465 + sm60 carve-out + `rmsnorm-launch-bounds-sm60.patch` (without it the server aborts: `NOTE_RMSNORM_SM60.md`),
4x P100 `-sm layer -fa on -c 8192 -np 1`, 1063 MHz pin, temperature 0, `cache_prompt: false`.

**Template.** `reasoning_effort` renders a "Reasoning strength" line: low 8, medium 32, xhigh 512, and no request
gives less than low. `enable_thinking: false` and no setting both render **512**. On a factual item, thinking-off and
xhigh produced the identical answer at 963 tokens (3,829 reasoning chars); effort low took 146 tokens (285 chars), all
three correct (1648, Thirty Years' War). Asking this model for "thinking off" on llama.cpp today gets maximum thinking
(open fix: llama.cpp #35191, which maps off to low).

**Decode speed** (4 prompts, default effort, 1,024-token cap; all four hit the cap):

| prompt | plain t/s | DFlash-2 t/s | speedup | drafts accepted |
|---|---|---|---|---|
| code | 13.80 | 19.79 | 1.43 | 679 / 1028 (66%) |
| prose | 13.35 | 20.19 | 1.51 | 690 / 998 (69%) |
| list | 13.27 | 16.24 | 1.22 | 618 / 1213 (51%) |
| math | 13.27 | 19.04 | 1.43 | 688 / 1001 (69%) |

- **The drafter pays here (1.22-1.51x), where NemoChonk-Nano's MTP head cost 20-30% on the same rig and pin**
  (`nemochonk-nano/NOTE_MTP_194.md`). Consistent with Mark's prediction: a dense model reads all its weights per step
  whether it verifies one token or several, so verification is nearly free when decode is memory-bound; an MoE's drafted
  tokens route to different experts. One run each, so a hypothesis consistent with the data, not a measured mechanism.
- VRAM at 8K context: about 4.0-4.4 GiB per card plain, 4.5-5.5 GiB with the drafter.
- Not used for the Abstend card (speculative output never matches plain output).
