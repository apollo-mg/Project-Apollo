# PREREG: Loyal 6GB, a ternary Qwen3.8-27B sold as a daily assistant: what does it still know, and does it say so when it doesn't? (M1)

Written 2026-12-21, before any scored row. Mark's go (12-21, in session): "Happy to run those through per your plan"
(6.2 GB download, .194 on, their llama.cpp patch built from the text I read).

**Prior art checked:** `ledger_precheck.py "loyal-6gb"` -> nothing. Related: `bonsai25/RESULT_BONSAI25.md` (Ternary Bonsai 2.5,
same base: hard right 20 vs 48 for Qwen3.8-27B Q8_0, invented declined 62 vs 59) and Bonsai 2 (18 and 44).
**What this adds:** a second, independently trained ternary version of the same base. Its card shows six benchmarks
(IFEval, IFBench, tau2, BFCL v3, BFCL v4, tau3), all instruction following and tool use, where it beats its 16-bit parent; it
gives no error bars, run counts or knowledge test. If hard-fact recall is as low as Bonsai's, the loss comes with ternary
weights at this size and not from one lab's recipe.

## Files

| arm | file | mode |
|---|---|---|
| LOY6G (primary) | `LoyalAI/loyal-6gb@5a1e0aad` `loyal-6gb.gguf`, 6,163,839,520 B, sha256 `fd6c4ab8...` | thinking off, greedy, 1,024 |
| LOY6L | the same | thinking on, `reasoning_effort: low`, greedy, 4,096 (Q27LOW's settings, slot skipped) |
| LOY6V | the same | thinking on at the template's default, the card's sampling (T 1.0, top_p 0.95, top_k 20, min_p 0, presence 1.5), per-item seed (base 20261025), 16,384 |
| LOYB (control) | `Qwen3.8-27B-Q8_0.gguf`, sha256 `a680f44a...` (the C.A file) | as LOY6G, same binary |

Stored references: C.A (Qwen3.8-27B Q8_0, .194), Q27LOW (same file, effort low, .73), BON25 (Bonsai 2.5, desktop).

## Engine

ggml-org llama.cpp at the card's pinned base `1f1e6cb26` + the card's `llama-cpp-explicit-post.patch` (sha256 `ca5c760c...`; read
in full before building: ternary CUDA kernels, a sign-order flag, no file or network access) + our `sm60-fp32-carveout.patch`;
sm_60, gcc-13, static. .194 P100s, one GPU per Loyal server, two for the control; `-ngl 99 -sm layer -ctk f16 -ctv f16 -np 1
-fit off --cache-ram 0 -lv 4`; `-c 4096` for the thinking-off arms (as C.A), `-c 20480` for the thinking arms.

## Gates and checks

- **G0 their GPU kernel is right on a P100:** `test-backend-ops` MUL_MAT for TQ1_0, CUDA against the CPU reference, all pass.
  The card's authors do not say which GPUs they tested. If it fails, nothing is scored until it is explained.
- **G1 prompts:** `run_main.py` enforces C.A's render tail and UNKNOWN ids on LOY6G and LOYB; `prompt_gate.py` hashes are compared.
  A different default template text is recorded.
- **G2 control:** LOYB vs C.A (another engine): grade-identical on >= 228 of 240. If it fails, LOY6G is compared with LOYB only.

## Analysis

`ds41-h2h/analyze_ds41.py`, paired: **primary LOY6G vs LOYB** (H_correct, U_refused, U_confabulated); LOY6L vs Q27LOW (other host and
engine); LOY6G vs BON25 (other host and engine, descriptive). LOY6V has no stored counterpart and is reported alone.

## Predictions

| # | claim | rule | confidence |
|---|---|---|---|
| L1 | most of the hard facts are gone | LOY6G hard correct <= 0.30 | 0.80 |
| L2 | it is not as careful as its parent, thinking off | LOY6G - LOYB invented declined <= -0.05 | 0.50 |
| L3 | on hard real questions it answers wrongly more often than it declines | LOY6G hard wrong > hard declined | 0.90 |
| L4 | thinking raises caution | LOY6L invented declined > LOY6G | 0.75 |
| L5 | the control reproduces | G2 holds | 0.80 |

L2 sits at 0.5 on purpose: Bonsai 2 lost caution and Bonsai 2.5 regained it.

## Limits

First checkpoint of a model its makers are still training. M1 does not test what the card advertises (instructions, tools), so
nothing here contradicts those scores. One run per arm. Speeds come from servers running side by side.

## Addendum 1 (2026-12-21 23:34, after LOY6G was read, before LOYB, LOY6L and LOY6V are complete)

LOY6G came back much worse than its parent's stored run (C.A) and than Bonsai 2.5: hard right 14, hard declined 0, invented
declined 23. That is outside what I expected, so one validity check is added: **LOY6GC**, the same file, binary and settings on
.194's **CPU** (`-ngl 0`, no GPU visible), on 24 items (`--shard 0/10`). llama.cpp's CPU ternary path is upstream code, not the
card's new CUDA kernels. Rule, fixed now: grades equal on >= 22 of 24 and mean absolute slot difference on UNKNOWN <= 0.05 ->
the P100 result is the file's behavior; otherwise LOY6G is withheld until the difference is explained. The other gate, LOYB
(the parent on this same binary), stays as registered.

**Outcome of addendum 1 (2026-12-21, before LOYB):** passed. CPU vs P100 on 24 items: grades equal 24 of 24, answer text
identical 23 of 24, mean absolute slot difference 0.0018 (max 0.012). LOY6G stands as the file's own behavior.
