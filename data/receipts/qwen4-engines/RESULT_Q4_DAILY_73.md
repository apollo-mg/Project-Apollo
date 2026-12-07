# RESULT: on .73, Qwen 4 is fastest with tensor split and no MTP, and with its n-gram table on the Optane M10: 53.3 tok/s median decode against 47.5 with the table on the QLC drive (+12 %, cold and warm alike). buun's MTP for Qwen 4 does not pay on the P100s: layer split + MTP collapses to 9.9 tok/s; tensor split + MTP helps JSON (74.6) and costs conversation and prose

**Prereg:** `PREREG_Q4_DAILY_73.md` (`3254559c`, before any run). **Run:** 2026-12-06 21:23-21:54, .73, buun `1c4829360`,
UD-IQ4_XS, `-c 32768`, f16 KV, `run_q4_daily_73.sh`; `raw/state_daily.log`, `raw/q4_daily_speed.jsonl`. Requests: conversation,
structured JSON and prose prompts (700 tokens) x 3, then one ~16K prompt; thinking off, temperature 0.

## Results (median decode tok/s; draft acceptance where MTP is on)

| leg | setup | all 9 | conversation | JSON | prose | acceptance (conv / JSON / prose) | first 3 / last 3 | 16K prefill tok/s |
|---|---|---:|---:|---:|---:|---|---|---:|
| DTS | tensor, no MTP | 48.7 | 48.7 | 53.6 | 46.7 | -- | 48.2 / 46.6 | 530 |
| DLM | layer + MTP 3 | **9.9** | 9.9 | 14.7 | 8.7 | 34 / 65 / 28 % | 9.8 / 8.8 | 371 |
| DTM | tensor + MTP 3 | 44.1 | 44.1 | 74.6 | 37.8 | 34 / 64 / 26 % | 42.8 / 37.8 | 467 |
| QLC1 | tensor, table on QLC, cold cache | 47.3 | 47.3 | 53.6 | 46.8 | -- | 47.1 / 46.7 | 530 |
| OPT1 | tensor, table on Optane, cold cache | 53.3 | 53.3 | 53.6 | 53.2 | -- | 53.3 / 53.1 | 539 |
| QLC2 | as QLC1 | 47.6 | 47.6 | 53.6 | 46.9 | -- | 47.4 / 46.7 | 530 |
| OPT2 | as OPT1 | 53.3 | 53.3 | 53.6 | 53.2 | -- | 53.2 / 53.2 | 539 |

Page cache: shard 2 had 0 bytes cached before every cold leg (`fincore`), and 0.93-0.96 GB of its 11.5 GB after each leg.

| prediction | result |
|---|---|
| D1 DLM faster than DTS (0.6) | **fails:** 9.9 vs 48.7 |
| D2 DLM JSON acceptance >= 70 % (0.6) | **fails:** 65 % |
| O1 cold first three requests >= 10 % faster on the Optane (0.5) | **holds:** +13 % (53.3 vs 47.3) |
| O2 warm last three within 3 % (0.7) | **fails:** +14 % persists |
| O3 16K prefill faster on the Optane (0.5) | **holds, barely:** 539 vs 530 |

## Reading

1. **The n-gram table never warms up in a short session.** A run of ~6,000 generated tokens touched only ~0.95 GB of the
   11.5 GB table, so new text keeps reaching rows not yet in the page cache, and every miss is a small random read. The
   Optane M10 serves those faster than the H10's QLC side on PCIe 3.0 x2: +12 % decode on conversation and prose, the same
   cold or warm. The JSON prompt, which repeats a small set of n-grams, runs 53.6 tok/s on both drives -- the control the
   mechanism predicts. Prefill (dense table use, sequential-ish) barely changes.
2. **MTP is not worth it for Qwen 4 on the P100s.** buun allows the MTP draft chain for Qwen 4 only without tensor split; with
   layer split decode falls to 9.9 tok/s. With tensor split the server drafts one token at a time ("MTP draft chain
   unsupported; drafting step by step"; sampling also moves to the CPU, "backend sampling not supported with
   SPLIT_MODE_TENSOR"), and the low acceptance on free text (26-34 %) costs more than it saves, except on JSON.
3. **Daily choice:** tensor split, no MTP, table on the Optane (`/mnt/models/q4optane`, symlinked shard 2).

## Limits

One host, short runs (32K context, f16 KV), one prompt set; the table's effect at long context or with two slots not measured.

## Deployed (2026-12-06 22:02)

The wake proxy's start command (`daily_q4_cmd.txt` with port 8080 and the proxy's log) now runs this configuration with
`CUDA_VISIBLE_DEVICES=0,1 GGML_CUDA_ALLREDUCE=internal`, `--mmproj` F16, `-c 262144 -ctk vbr -ctv vbr --vbr-floor t4
--vbr-vram auto -np 2 --kv-unified -sm tensor`, the model card's sampling, and VBR resume in `~/vbr-store-q4`. Checked on a test
port before the switch: text, vision (two colours named), thinking on and off, two slots at once (44 tok/s each); then a cold
start through the proxy answered (health after 41 s). **Two template rules found on the way:** Qwen 4's template accepts only
`reasoning_effort` xhigh / high / low / off (the 27B daily's `medium` fails every request), and it refuses any effort combined
with `enable_thinking=false`, so the server sets no default effort: thinking on renders "high", thinking off renders "off",
and a client can still pass its own level.
