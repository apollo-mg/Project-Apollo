# RESULT: Qwen4-35B-A3B on .73 returns all three needles at 119K and 232K tokens under f16, turbo4 and dynamic VBR KV; prompt reading keeps 72 % of its speed when the context doubles (sparse attention), and the attention KV costs exactly 20 KiB/token at f16 (turbo4 4.125 bits/value) -- but about as much again goes to the index and context-scaled buffers, which VBR does not touch

**Prereg:** `PREREG_NEEDLE_Q4.md` (`15e28245`, before any run). **Run:** 2026-12-06 20:06-21:22, .73 (2x P100), buun
`1c4829360`, UD-IQ4_XS, `-sm layer -c 262144`, `run_needle_q4.sh` + `needle_q4.py`; `raw/state_needle.log`,
`raw/needle_q4.jsonl`, `raw/server_N*.log`. Haystack `wiki.test.raw`; needles: three invented access codes at 10/50/90 % depth.

## Results

| leg | KV | needles at 118,605 tokens | needles at 232,194 tokens | prompt tok/s (119K / 232K) | decode tok/s (119K / 232K) | VRAM at load / after (MiB, both cards) |
|---|---|---|---|---|---|---|
| NF16 | f16 | 3/3 | 3/3 | 317.5 / 229.3 | 33.7 / 30.9 | 30,004 / 30,800 |
| NT4 | turbo4 | 3/3 | 3/3 | 307.9 / 225.1 | 33.1 / 31.1 | 26,214 / 27,914 |
| NVBR | VBR, floor t2, budget auto | 3/3 | 3/3 | 276.8 / 193.0 | 33.2 / 30.0 | 24,888 / 29,256 |

8K-context smoke load (same build and file, f16): 20,342 MiB.

| prediction | result |
|---|---|
| N1 f16 3/3 at both sizes (0.75) | **holds** |
| N2 turbo4 3/3 at both sizes (0.65) | **holds** |
| N3 VBR 3/3 at both sizes (0.55) | **holds** -- but VBR never had to compress (reading 3) |
| N4 f16 prompt tok/s at ~240K >= 0.6 x at ~120K (0.5) | **holds:** 0.72 |
| N5 f16 load VRAM minus the 8K load > 5.6 GiB (0.5) | **met (9.4 GiB), not diagnostic** (reading 2) |

## Reading

1. **Retrieval holds at a quarter million tokens** in every KV format tried, at the same decode speed (31 tok/s at 232K vs 34
   at 119K). Prompt reading takes 5-7 minutes per 100K tokens here: 119K took 6 minutes and 232K took 17 on f16.
2. **What the KV costs, measured.** f16 loads 3,790 MiB heavier than turbo4 at 262,144 cells; 20 KiB/token at f16 against
   turbo4's 4.125 bits/value predicts 3,800 MiB. So the attention KV is exactly 10 layers x 2 heads x 256 x 2 bytes x (K+V).
   But f16 at 256K also loads 9.4 GiB more than at 8K, ~4.7 GiB beyond the attention KV: the QSA index plus buffers that grow
   with context. VBR and turbo formats compress only the attention part. N5 was meant to separate a per-token index from a
   compressed one; the context-scaled buffers make that load-VRAM test unable to.
3. **VBR did not compress at 232K on this box:** its pool grew by 4.4 GiB over the run, an f16-sized amount, because the free
   VRAM covered f16 KV. Its retrieval result is therefore an f16 result; the floor's cost at long context needs a context or
   a budget that forces it.
4. **Toward 1M:** attention KV alone would be ~20 GiB at f16, ~5.2 GiB at turbo4, ~2.8 GiB at the t2 floor. If the
   non-KV context-scaled memory keeps growing linearly (~19 KiB/token here), it alone would exceed .73's free VRAM before 1M;
   a smaller ubatch or a buun change might be needed. Extrapolated, not measured.

## Deviation

At ~20:55 a test of page-cache eviction (`posix_fadvise DONTNEED`, for the next experiment) dropped ~2.75 GB of the n-gram
table's cached pages just after the NVBR server loaded. NVBR's prompt speeds may include extra table reads from the QLC drive;
retrieval is unaffected. The chain's own summary line failed to print (a quoting bug); the rows in `raw/needle_q4.jsonl` are
complete.

## Limits

One run per leg and size, one haystack, three needles, layer split only, thinking off; 1M not run; VBR's floor not exercised.
