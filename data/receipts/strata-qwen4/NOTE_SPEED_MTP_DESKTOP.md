# NOTE (exploratory, not preregistered): Strata Qwen4-35B-A3B Compact on the RX 9070 XT, MTP off vs on (2026-12-06)

**Why:** Mark saw an RTX 5090 panel for an NVFP4 Qwen4-35B-A3B ("Basalt", JabbaTheDuck, 12-04): prefill 16K 15,243 and 64K
18,102 tok/s; decode 783.8 tok/s average with drafting (conversation 507.7 at 74.6 % accepted, structured 1,040.2 at 96.2 %,
prose 403.8 at 66.4 %). That panel is not Strata's (none of its labels are in the Strata install). This measures our own
card in the same shape. The prompts are ours, not his, so acceptance rates are not comparable across the two.

**Setup:** desktop RX 9070 XT, Strata 0.2.28, `strata-q4-lite` 0.1.75.1 hip-rx9070, Compact build (11.5 GB) with the 4-bit
lookup table, normal mode (not `--deterministic`), 128K context, KV fp16, loop off, one request at a time, thinking off,
greedy, `cache_prompt: false` and a fresh nonce per request. All experts on the card in both runs (8,189 of 8,189 MiB); the
lookup table is read from the drive. `speed_mtp_desktop.sh` / `.py`; rows in `raw/speed_mtp_desktop.jsonl`.

| | prefill ~16K | prefill ~74K | conversation | structured (JSON) | prose |
|---|---:|---:|---:|---:|---:|
| MTP off | 2,430 | 2,143 | 88.2 | 73.4 | 87.9 |
| MTP on | 2,029 | 1,955 | 109.6 (55 % accepted) | 158.1 (86 %) | 98.0 (51 %) |

Decode figures are medians of three requests (tok/s); prefill is one request each. The "64K" prompt came out at 73.5K tokens.

**Reading:** MTP is worth +24 % on conversation, about +2x on structured output and +11 % on prose here, and costs 4-17 % of
prefill speed. Against the 5090 panel the gap is about 7x on prefill and 6.5x on decode, against 2.8x in memory bandwidth;
the rest is FP4 tensor hardware and his engine, which this note does not separate. No spill on either card is likely: his
32 GB holds an NVFP4 35B-A3B whole, and ours holds Compact's experts whole.
