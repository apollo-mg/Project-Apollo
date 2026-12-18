# NemoChonk-Nano-95B-A7B-Preview (Mistral 5 Nano) on .194: first look (2026-12-18)

Exploratory, not a scored run; no prereg. Prior art: `ledger_precheck.py "nemochonk mistral"` -> none (model released
2026-12-16).

**Setup.** `ggml-org/NemoChonk-Nano-95B-A7B-Preview-GGUF`, `NemoChonk-Nano-95B-A7B-Preview-MXFP4.gguf` (59,897,383,776 B,
sha256 `52fdf74c...928115`, matches Hugging Face's LFS hash; the card says the MXFP4 build keeps the original MXFP4
expert weights) and `mmproj-...-BF16.gguf` (3,375,478,720 B, `89b57b7d...18fc4fd`, not used yet). llama.cpp b13465
(42d85ab2d) + `tools/patches/sm60-fp32-carveout-b13465.patch` (the sm_60 FAST_FP16 carve-out, re-applied by hand: the
file split of #34725 moved two of its three edits to `common-arch.cuh`), static, sm_60 (`build.sh`). 4x P100,
`-ngl 99 -sm layer -fa`, `GGML_CUDA_ALLREDUCE=internal`. Architecture from `params.json`: 72 layers, 512 experts with
10 active, 16 query heads and **1 KV head** (head dim 256), plus a 4-head sparse-attention indexer. Native precision MXFP4.

**Results** (`raw/firstlook/`):
- **Fits entirely in the 64 GB of VRAM at 16K context:** peak 14.0 / 15.3 / 15.4 / 12.2 GiB on GPUs 0-3
  (`clocks_1hz.csv`). The server's auto-fit stands aside when `-ngl 99` is given ("failed to fit params ... n_gpu_layers
  already set by user"); the load still succeeded.
- **llama-bench: prompt 512 = 223.9 t/s (+/- 0.2), decode 128 = 20.7 t/s (+/- 0.0)**, 3 repetitions. Clocks pinned at
  1063 MHz on all four cards (the .194 power cap), max 110 W, max 39 C.
- **One chat (temperature 0, default reasoning effort, no MTP):** correct in substance in three sentences, one slip:
  Canberra is placed "in New South Wales" (it is in the Australian Capital Territory, carved out of NSW). 306 completion
  tokens of which ~1,150 characters of terse reasoning; 20.3 t/s generation in the server.

**Not tested yet:** the built-in MTP head (`--spec-type draft-mtp`, llama.cpp #35052), vision, reasoning effort
low/max, long context, any score. Disk: .194's NVMe had 53 GB free; its duplicate copy of Ripple-65B-Preview-Q6_K
(sha256 identical to the desktop's) was removed to make room, with Mark's OK.
