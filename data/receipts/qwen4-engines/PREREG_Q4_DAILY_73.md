# Pre-registration: Qwen 4 as .73's daily -- tensor split vs layer split + MTP, and the n-gram table on the Optane M10 vs the QLC drive (2026-12-06, written before any run)

**Why (Mark, 12-06):** swap .73's daily from Qwen3.8-27B to Qwen4-35B-A3B on buun `1c4829360` (validated in
`RESULT_BUUN_QWEN4.md`). Two open choices: (1) buun allows Qwen 4's MTP draft head only with layer split
(`supports_mtp_draft_chain` excludes tensor split), while tensor split was the fastest leg without MTP; (2) .73's main drive is
the QLC side of an Optane H10 on PCIe 3.0 x2, and a 32 GB Optane M10 is free after Mark shrank its swapfile; the 11.5 GB n-gram
lookup table (shard 2) is read from the host by mmap a few rows per token, the access pattern Optane is good at.

**Prior art checked:** `ledger_precheck.py "MTP speculative tensor split Optane mmap page cache"` -> MTP on the 27B daily (1.83x,
`wake-on-demand` record), MTP's VRAM cost rising with context (INDEX L101), mmap first-touch faults (memory
`mmap-first-touch-faults`), cold vs warm page cache never measured for the n-gram table. **What this adds:** both, on Qwen 4.

## Setup (both parts)

.73, buun `1c4829360`, UD-IQ4_XS, `-ngl 99 -fit off -c 32768 -ctk f16 -ctv f16 -np 1 --cache-ram 0 --jinja`,
`CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal`, thinking off, temperature 0. Requests: three decode prompts
(conversation, structured JSON, prose; 700 tokens) x 3 repeats, then one ~16K-token prompt (prefill), one request at a time,
`cache_prompt: false`, nonce-prefixed (`speed_mtp_desktop.py` prompts).

## Part 1 -- daily split and MTP (page cache warm)

| leg | flags |
|---|---|
| DTS | `-sm tensor` |
| DLM | `-sm layer --spec-type draft-mtp --draft-max 3` |
| DTM | `-sm tensor --spec-type draft-mtp --draft-max 3` (expected to refuse or run without drafting; logged either way) |

| # | prediction | p |
|---|---|---|
| D1 | DLM decodes faster than DTS (median over the 9 decode requests) | 0.6 |
| D2 | DLM's draft acceptance on the structured prompt >= 70 % | 0.6 |

## Part 2 -- the n-gram table on the Optane (page cache cold)

Shard 2 copied to `/mnt/optane/models` (sha256 checked). A second model folder holds symlinks: shard 1 -> the original on the
QLC drive, shard 2 -> the Optane copy, so only the table's location differs. Before each leg both shard files are dropped from
the page cache (`posix_fadvise DONTNEED`, checked with `fincore`), then the server starts (`-sm tensor`). Order QLC, OPT, QLC,
OPT. Measured: decode tok/s of the first three requests (cold), of the last three (warm), the 16K prefill, and `fincore` of
shard 2 at the end.

| # | prediction | p |
|---|---|---|
| O1 | cold: the first three requests decode >= 10 % faster with the table on the Optane (mean of both runs) | 0.5 |
| O2 | warm: the last three requests decode within 3 % of each other | 0.7 |
| O3 | the 16K prefill is faster with the table on the Optane | 0.5 |

The daily configuration follows the faster correct options; a needle-test result on KV (`PREREG_NEEDLE_Q4.md`) sets its KV
format. Limits: one host, short runs, one model.
