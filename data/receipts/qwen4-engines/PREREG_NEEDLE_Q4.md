# Pre-registration: Qwen4-35B-A3B needle retrieval at 128K and 256K on .73 under buun's KV formats (f16, turbo4, dynamic VBR), and what the KV actually costs per token (2026-12-06, written before any run)

**Why (Mark, 12-06):** Qwen 4 is trained for 1M tokens (`max_position_embeddings` 1,048,576). Mark asked how far buun's VBR
would compress a long context, and whether it keeps retrieval. buun's docs say Qwen 4 also carries a QSA index (config:
`indexer_head_dim` 128, `indexer_kv_heads` 1, `indexer_compress_ratio` 4, `indexer_budget` 2,048) held at fixed F16 outside
VBR. Our 1M estimate assumed that index is allocated per token (5 KiB/token at F16 on top of the 20 KiB/token attention KV);
this measures it.

**Prior art checked:** `ledger_precheck.py "needle long context retrieval KV"` -> no needle test in the ledger; KV-format KLD on
this model and file at 512-token chunks in `qwen4-engines/RESULT_BUUN_QWEN4.md` (turbo8 lossless, turbo4 +0.012, frozen VBR at
the t2 floor 0.071). **What this adds:** retrieval at long context, and the measured per-token memory.

## Setup

- .73, 2x P100, wake proxy paused, busy lock, daily server stopped (restored after). buun `1c4829360` (the validated build),
  `unsloth/Qwen4-35B-A3B-GGUF@85a51187` UD-IQ4_XS, `-ngl 99 -sm layer -fit off -c 262144 -np 1 --cache-ram 0 --jinja`,
  `CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal`. Layer split in every leg (tensor split with quantized or dynamic KV
  is not validated here).
- **Haystack:** `wiki.test.raw` (wikitext-2), cut to ~120K and ~240K tokens. **Needles:** three invented facts (an access code
  for each of three invented places) at 10 %, 50 % and 90 % depth; the question after the haystack asks for all three in a
  fixed format. One request per size per leg; thinking off, temperature 0, 200 tokens, `cache_prompt: false`.
- **Scoring:** a needle counts if its exact code appears with the right place name. Prefill and decode tok/s from the server's
  timings; VRAM per card from nvidia-smi after load and after each request.

## Legs

| leg | KV |
|---|---|
| NF16 | `-ctk f16 -ctv f16` |
| NT4 | `-ctk turbo4 -ctv turbo4` |
| NVBR | `-ctk vbr -ctv vbr --vbr-floor t2 --vbr-vram auto` (dynamic, unfrozen: how Mark runs VBR daily) |

## Predictions (probabilities mine)

| # | prediction | p |
|---|---|---|
| N1 | NF16 returns all three needles at both sizes | 0.75 |
| N2 | NT4 returns all three needles at both sizes | 0.65 |
| N3 | NVBR returns all three needles at both sizes | 0.55 |
| N4 | sparse attention keeps prefill near-linear: NF16 prefill tok/s at ~240K >= 0.6 x its tok/s at ~120K | 0.5 |
| N5 | the index is allocated per token: NF16 VRAM at load (both cards, -c 262144) minus the 8K smoke load (20,342 MiB) is closer to 254K x 25 KiB (6.2 GiB) than to 254K x 20 KiB (5.0 GiB), i.e. above 5.6 GiB | 0.5 |

## Limits

One run per leg and size, one haystack, three needles, layer split only, thinking off, 1M itself not run (prefill time).
