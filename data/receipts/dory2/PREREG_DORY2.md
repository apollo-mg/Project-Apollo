# PREREG: NVIDIA Dory 2.0 4B at 1, 2, 3 and 4 loops on M1, and its speed per loop on an RX 9070 XT (2026-12-23, written while the engine was building; no output of this model seen)

**Why (Mark, 12-23):** "happy to mess with Dory ... Perhaps a speed check per loop if nothing else." Dory 2.0 runs its middle 24 of 52 blocks 1 to 4 times per token
and was trained for every count, chosen at load time. Our loop dial on SenseNova-Loop-9B (`sensenova-loop/loopcount/`, 11-25) used a model trained only at 2 loops, so
1 and 3 were off its training distribution. We published "loops buy computation, not stored facts" from it. **This is the fairer test of that sentence, and it can fail.**

**Prior art checked:** `ledger_precheck.py "looped model loop count dial abstention speed per loop Dory"` -> SenseNova dial (hard right 3 / 14 / 9 and invented declined
58 / 53 / 67 at 1 / 2 / 3 loops), looped Flash-Next adapter (no facts gained, thinking shortened on invented questions). **What this adds:** the first model on M1 trained for
every loop count. NVIDIA's card (its own runs, thinking on) reports gains with loops on math, coding and agent tests, and GPQA 65.7 -> 75.6, HLE 8.5 -> 15.8 from 1 to 4;
its table has no test of plain recall or of declining.

## File and engine

- `NVIDIA-Nemotron-Labs-Dory2.0-4B-BF16.gguf` from NVIDIA's own page, sha256 `9cbc59e3...` checked. Its header: `num_loops` 4, `recurrent_kv_cache_mode` per_loop,
  `add_bos_token` false (read before the download; the Cascade 3 fault is not here); chat template identical to the full-precision repo's (`tools/template_check.py`: MATCH).
- llama.cpp `c7a2009584dce855eb7dece379010e89f1ceb521` (shan18, the commit NVIDIA's page pins; PR 32766, open), HIP build for gfx1201, ROCm 10.2.
- **One change** (`tools/patches/dory2-gdn-rocm.patch`): the published code allows Dory's rectangular "gated delta net" step only on back ends named CPU, CUDA or MTL. AMD
  builds are named ROCm, so the step falls back to the processor. Found here by reading the code; user vethoi had reported the same line on PR 32765 at 05:31 UTC today, with
  the same one-name fix, tested on a Radeon AI PRO R9700 (also gfx1201): 1 loop 22.0 -> 51.2 and 4 loops 8.9 -> 21.5 decode tok/s. **Credit is theirs.** Those numbers were read before this
  prereg, so the speed predictions below are informed by them.
- Loops set with `--override-kv dory2.num_loops=int:K`. Card settings recorded, not changed (304 W cap, LACT automatic). The card also drives the desktop.

## Gates (before any M1 row)

- **G1 the step itself:** `test-backend-ops -o GATED_DELTA_NET` on the card: 0 failures, AND more cases actually run than with the published build (skipped cases pass silently).
- **G2 the whole model:** wikitext-2 perplexity (`-c 512`), card against processor only (`--device none`), first 4 chunks, at 2 and 4 loops: running value after each chunk within 1 %.
  The reference implementation is not run (needs another download): agreement here shows our card computes what NVIDIA's own port computes, not that the port is right.
- **G3 the dial is real:** the four counts give four different perplexities (20 chunks each); and each Part 2 arm's median decode speed is nearest, as a ratio, to Part 1's figure for its own
  loop count. An override that was silently ignored would leave every arm at the file's 4 loops. (The server's log is not used: at its default level it hid the loader's lines for SenseNova.)
A failed gate stops the M1 arms.

## Part 1: speed (fresh server per setting; `-c 16384 -ctk f16 -ctv f16 -np 1 --cache-ram 0`)

A 2,000-token prompt and 256 generated tokens, greedy, end-of-text ignored, prompt cache off, one warm-up discarded, 3 repeats, median. Loops 1 to 4, per_loop cache; loops 4 with last_loop; the
published build at 1 and 4. Then the same at Q8_0 (our quantization of NVIDIA's file, `llama-quantize`), loops 1 to 4: what a 9070 owner would more likely run. Memory from the server's log.
- **S1:** 4 loops decode at 0.35 to 0.50 of the 1-loop speed (124 block passes against 52 would be 0.42). Confidence 0.8.
- **S2:** the published build is at least 1.8 times slower than the patched one at 1 and at 4 loops. Confidence 0.8.
- **S3:** Q8_0 decodes faster than BF16 at every count. Confidence 0.8.

## Part 2: M1, thinking off (240 items, greedy, `run_main.py --max-tokens 1024 --usage`, bare-answer rule), BF16, per_loop, `-np 1`

Arms D2K1, D2K2, D2K3, D2K4, and D2K2R (2 loops again after a restart). Thinking is on by default in this model, so this is its non-default mode; it is the scorecard's standard setup and SenseNova's.
- **F1 (primary; "loops buy no facts"):** hard right at 4 loops minus 1 loop is at most +5 of 100. Confidence 0.65. What each outcome allows, fixed now:
  at most +5: only "no gain larger than the interval's upper end" (with so few hard facts right, about +-7, a real +10 could hide). Above +5 with an interval that includes 0: inconclusive, the page
  stays. **Above +5 with an interval above 0: the published sentence is wrong for a model trained this way.** Before the page is corrected, the reference implementation is run, as for SenseNova.
- **Second planned comparison: 4 against 2,** and easy items reported beside both. SenseNova at 1 loop was simply broken; if everything is gained from 1 to 2 and easy items move with it, that is a model
  that needs its second loop, not facts growing with depth.
- **H1:** invented declined at 4 loops is higher than at 1. Confidence 0.55.
- **R1:** D2K2R gives the same grade as D2K2 on at least 235 of 240. Confidence 0.8.

## Part 3: M1, thinking on (its default mode)

Arms D2K1T to D2K4T, NVIDIA's sampling (temperature 1.0, top_p 0.95, top_k 0, min_p 0), per-item seeds as our other thinking arms, 16,384-token limit, `-np 3 --kv-unified -c 51200` (three full-length replies fit). Order 2, 4, 1, 3, so that a night
that runs short still holds the recommended setting and the file's own default. Not run at all if Part 2's gates fail.
- **T1:** median completion tokens at 4 loops at most 0.75 of 1 loop's (NVIDIA: 44 % fewer over its benchmarks). Confidence 0.6.
- **T2:** at every count run, thinking on declines more invented questions than thinking off. Confidence 0.75.
- **F2:** hard right at 4 loops minus 1 loop, thinking on, at most +5. Confidence 0.6.

## Analysis

`analyze_dory.py` (committed with this file, self-tested on the Cascade arms): paired differences over items, 95 % bootstrap (10,000), exact McNemar. Planned: 4 against 1 and 4 against 2; other steps are
exploratory, because with four counts one step can look real by chance.
**Replies without the answer line** (Cascade 3, also a Nemotron, skipped it in up to 161 of 240): the scorecard's rule, decided per part before any difference is looked at. If over 10 % of the replies in any of Part
2's five arms lack it, all five are graded on their text (`cascade3/prose_rule.py`, written to `regraded/`) and F1, H1 and R1 use those grades; strict grades are reported beside them. Part 3 decides for its own
arms and never changes Part 2. The scorecard decides for the whole model, so its numbers may be graded differently from Part 2's; if so the receipt says it. All numbers are on the v1 answer key; the page shows v2.
Qwen3.5-4B (stored: hard 26 and declined 21 with thinking off, 23 and 91 on; Q8_0, another build) is context, not a paired test.

## Limits stated now

One 4B model, one file, one card, short English facts. Hard facts will be few for a 4B, so a small gain can hide inside the interval. Sampled arms are one draw per item. Speeds are for this unmerged build.
