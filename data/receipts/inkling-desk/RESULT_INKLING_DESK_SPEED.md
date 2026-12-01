# RESULT (descriptive, not preregistered): Inkling-2-Mini on Strata, desktop RX 9070 XT 16 GB -- SQ-10 decodes at ~86 tok/s with DFlash (76 plain), SQ-20 spills ~4 GB to RAM and decodes at ~23 (19 plain)

**Run:** 2026-12-01 13:23-13:44 EST, desktop (RX 9070 XT 16 GB, Ryzen 7 5700X3D, 31 GB RAM), Strata 0.2.23 (Inkling engine
0.1.70, Linux rx9070 package with its own HIP runtime), packs copied from .73 (SQ-20 sha256 `0bbfd523...`, SQ-10
`ac4d452a...`, DFlash drafter `cf7dbb08...`, all matching .73's verified copies), `strata launch --context 32k --vision off
--parallel 1 --tune skip`, drafting `auto` (DFlash 2) or `off`. **Benchmark:** `strata bench run` standard-v1 (thinking on,
reasoning effort xhigh, temperature 1.0; short, "4k" and "16k" prompts x 3, 512 output tokens). Status "nonconforming"
because the protocol's prompt targets are Qwen-tokenizer counts (Inkling's tokenizer gives 3,423 and 13,775 tokens) and a
pack loaded by path cannot be hashed by the runner; quality checks 12/12 in every run. **Records:** `raw/` (launch logs,
`bench_<tag>/` with results.json and outputs.jsonl, state.log), `run_desk_bench.sh`.

| pack | drafting | decode tok/s (short / 3.4k / 13.8k prompt) | prefill tok/s (3.4k / 13.8k) | first token at 13.8k |
|---|---|---|---|---|
| SQ-10 (on the card) | DFlash 2 | 86.0 / 76.7 / 74.6 | 2,002 / 2,168 | 6.3 s |
| SQ-10 | off | 76.5 / 71.5 / 66.5 | 2,176 / 2,180 | 6.3 s |
| SQ-20 (~4 GB in RAM) | DFlash 2 | 24.5 / 22.2 / 23.1 | 512 / 619 | 22.1 s |
| SQ-20 | off | 21.3 / 19.1 / 18.8 | 571 / 631 | 21.6 s |

Medians of 3. Strata's own launch probe: plain decoding 78 tok/s (SQ-10) and 20 tok/s (SQ-20), drafting 1.26x and 1.29x.

**Read with:** `inkling-strata/RESULT_INKLING_STRATA.md` -- on M1, SQ-10 is a timid collapse of the model (bare UNKNOWN on
124 of 240, hard right 12 vs SQ-20's 29). The fast pack on a 16 GB card is not the same model. SQ-15 (Strata's pack for
16 GB) is untested.

## Follow-up (2026-12-01 14:12-14:24): SQ-15, Strata's pack for 16 GB cards (`run_desk_bench_sq15.sh`)

| pack | drafting | decode tok/s (short / 3.4k / 13.8k prompt) | prefill tok/s (3.4k / 13.8k) | first token at 13.8k |
|---|---|---|---|---|
| SQ-15 | DFlash 2 | 60.0 / 52.2 / 55.1 | 352 / 371 | 37.0 s |
| SQ-15 | off | 55.5 / 51.4 / 49.0 | 372 / 376 | 36.5 s |

Quality checks 12/12; card memory 15.2-15.9 GB used. SQ-15 decodes between SQ-10 and SQ-20, but its prompt reading is
5.8x slower than SQ-10's (and slower than SQ-20's, which spills to RAM); the engine log does not say where its weights sat.
All runs here used `--tune skip` for reproducibility; Strata's default launch tunes for the card, which may change these
numbers. On M1, SQ-15 is the same model as SQ-20 (`inkling-strata/RESULT_INKLING_STRATA.md`, Amendment 1), unlike SQ-10.
