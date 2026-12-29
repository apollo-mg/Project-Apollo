# NOTE: a LoRA plus `-sm tensor` aborts at load in buun's fork; 13 lines fix it here, but layer split stays faster with the LoRA on (2026-12-28)

**Setup.** .73 (two P100s, 1,328 MHz), buun `1c4829360`, Qwen4-35B-A3B UD-IQ4_XS, `AtomicChat/Qwen4-35B-A3B-Uncensored-GGUF` `Qwen4-35B-A3B-Uncensored-LoRA.gguf` (107,287,392 bytes, sha256 `d9f44af7...`, rank 1, 122 places) at 1.8,
f16 cache, `-c 20480 -np 1 --cache-ram 0`. A setup check, not preregistered.
**Prior art checked:** `qwen4-hermes-adapter/` used `--lora` on .194 with layer split only.

**The abort** (warm-up, before any request): `ggml-backend-meta.cpp:876: unsupported mul_mat split states: src0=blk.0.ssm_out.weight.lora_a axis=10 src1=final_output-0 axis=0`. The LoRA's first matrix is kept whole on each card (axis 10, mirrored) while its input is cut in half (axis 0).
llama.cpp master `4ce0974e7` has the same multiplication rule and nothing about LoRA in its split code, so it should stop at the same place (read, not run).

**The fix** (`lora-tensor-split.patch`): a LoRA pair takes the split of the weight it adapts, as buun's code already does for EXL3 scale vectors. Applies to buun `e851c8a1f` (2026-12-26) too; not to mainline as is. One file recompiled, loaded next to the untouched build.

| first-token distributions, 22 prompts, mean KL (top 20) | LoRA on | LoRA off |
|---|---|---|
| **fixed tensor split vs layer split** | **0.050** | 0.034 |
| jitter: layer split, `-ub 16` vs default | 0.041 | 0.024 |
| jitter: fixed tensor split, `-ub 16` vs default | 0.057 | 0.010 |
| what the LoRA changes (layer split, off vs on) | 1.456 | |

The two split modes differ by no more than the same mode does at another batch size. With the LoRA loaded at strength 0, the fixed library gives the same numbers and the same 22 of 22 texts as the stock library without a LoRA.

| tok/s, one 256-token answer each | LoRA off | LoRA on |
|---|---|---|
| tensor split (fixed) | **52.9** | 28.4 |
| layer split | 47.7 | **37.3** |

**So:** with this LoRA on, layer split is the faster choice on these two cards even with the fix. Likely because every adapted place adds one more exchange between the cards (not measured).

**Not tested:** LoRAs on input-side weights (`attn_q`, `ffn_up` and the like, the `lora_b` branch of the patch), `LLAMA_SPLIT_EXPERTS=parallel`, more than two cards, one speed sample per cell.
