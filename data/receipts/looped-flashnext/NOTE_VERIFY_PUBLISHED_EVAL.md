# NOTE: the looped Flash-Next adapter's published eval reproduces exactly -- and shows a token-efficiency adapter, not a smarter model: no overall gain (+29/-22, p = 0.40); its significant LiveCodeBench gain is the stock model running out of budget; with thinking off it is significantly worse

**What:** `alesha-pro/Looped-Qwen3.8-Flash-Next` @ `6dd1db3e9e66` (2026-12-01, MIT): a 268 MB FP32 overlay (70.2M params,
0.056 % of the base) that makes Qwen3.8-Flash-Next's layers 16-31 run T = 1, 2 or 3 times per token (64 effective layers
at T = 2), base frozen. Trained by KL distillation onto two other Flash-Next variants (one a distill fine-tune), then 200
steps of GSPO RLVR. **Checked:** the authors' own per-item outputs (`eval_flash_full/*_T1.jsonl`, `*_T2.jsonl`, 731
paired items, vLLM FP8 on H200, 64k-token cap, Qwen's thinking sampling), downloaded 2026-12-04 to
`/mnt/TG_2TB/AI/looped-flashnext/eval-6dd1db3e/` with our `SHA256SUMS` (outside the repo: two files hold GPQA items).
Nothing was run on our hardware.

## Their table, recomputed from their rows (every pass count, cap count and token mean matches the README)

| suite | n | stock T=1 | looped T=2 | flips (gain/loss) | McNemar p | cap hits | mean tokens | flips where both finished |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| LiveCodeBench v6 | 175 | 136 | 150 | +18/-4 | 0.004 | 30 -> 11 | -33.5 % | **+1/-3** |
| GPQA-Diamond | 198 | 181 | 181 | +5/-5 | 1.00 | 6 -> 4 | -37.3 % | +4/-5 |
| AIME 2025 | 30 | 29 | 28 | +0/-1 | 1.00 | 1 -> 1 | -32.9 % | +0/-1 |
| HumanEval+ think | 164 | 135 | 136 | +5/-4 | 1.00 | 0 -> 0 | -3.2 % | +5/-4 |
| HumanEval+ direct (no thinking) | 164 | 138 | 131 | **+1/-8** | **0.039** | 0 -> 0 | -12.0 % | +1/-8 |
| **total** | 731 | 619 | 626 | +29/-22 | 0.40 | 37 -> 16 | | |

## Reading

1. **Shorter thinking, same answers.** Thinking falls by a third on every reasoning suite. Where both versions finish,
   the looped model wins and loses about equally. The one significant gain (LiveCodeBench) is items the stock model did
   not finish inside 64k tokens; the README's 24k-budget table, where truncation dominates, shows the same mechanism
   larger. Their own wall-clock figures agree it is not faster overall (-2.1 %): each token runs 64 layers instead of 48
   (their RTX 3090 decode: 132.6 -> 90.5-92.1 tok/s).
2. **With thinking off it is worse** (HumanEval+ direct 138 -> 131, p = 0.039); the card's own tip is to drop to T = 1
   for direct prompts.
3. **For Abstend:** the adapter moves part of the reasoning out of readable thinking into hidden extra passes, by
   design, and its first training stage distils onto a distill fine-tune -- the recipe that cut "I don't know" in
   `sci-distill/` (Qwen3.5-9B thinking on: invented made up 6 -> 40). Whether caution survives is untested here; the
   M1 run (Flash-Next thinking on, T = 1/2/3) needs the authors' Strata fork to run on our hardware.
