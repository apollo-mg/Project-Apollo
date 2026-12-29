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

## Update 2026-12-29: on buun's newest code, and the patch got smaller

Run on `e851c8a1f` (two P100s, each check with the cards to itself). `lora-tensor-split.patch` is now this version.

- **The first patch had a mistake.** With `LLAMA_SPLIT_EXPERTS=parallel` the unpatched code already handles LoRAs correctly, and the first patch made it abort. The new one leaves that mode alone.
- **It is not only a crash.** A LoRA on a weight that is split on its *output* side (`attn_q/k/v`, `ffn_up`, `ffn_gate`, `output`) loads without the patch and gives wrong output, with no warning. `every_weight.cpp`, tiny random Llama, one LoRA on one weight,
  tensor against layer split: `attn_v` off by 2.6e-2 (the LoRA itself moves the output by 2.8e-2), `output` off by 4.9e-1 (4.8e-1). With the patch 9e-8.
- **Every adaptable weight** of the tiny Llama, Llama MoE, Qwen 3.5 and Qwen 3.5 MoE, normal and expert-parallel: tensor and layer split agree to 2e-7. This includes the `lora_b` side listed as untested above.
- **Qwen4-35B-A3B, a random LoRA on the output-side weights** (strength 1.0, 22 prompts, mean KL against layer split): unpatched 0.233, patched 0.022, the LoRA's own effect 0.106. With the 122-place LoRA: 0.057 patched (0.037 at another `-ub`), effect 1.46.
- **Speed, median of 3:** tensor 52.3 off / 23.0 on, layer 50.4 off / 36.6 on (only this LoRA loaded; measured with the first patch, which places these weights the same way; the new one with a second LoRA loaded at strength 0: 50.8 / 21.9). Layer split is still the faster choice with this LoRA.
- Still aborts, with and without the patch: a LoRA on `ffn_down_shexp` of the *tiny* Qwen 4, where the whole weight lands on one card. The real one is fine.
- Also seen on the way: `../tensor-split-race/NOTE_TENSOR_SPLIT_RACE.md`.
