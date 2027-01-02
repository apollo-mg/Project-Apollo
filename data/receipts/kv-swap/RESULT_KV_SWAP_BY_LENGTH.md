# Keys or values first? Keys, in six of six models; how much depends on the model far more than on the length

**2027-01-01; sixth model added 2027-01-02.** Rules, bets and five addenda: `PREREG_KV_SWAP_BY_LENGTH.md`. Same KV bytes, mirrored: 8-bit keys with 4-bit values (KR) against 4-bit keys with
8-bit values (VR). The table says how many times more damage (mean KL divergence from the f16 cache) it does to squeeze the **keys**. 1 = no difference.

| model | layers with a KV cache | 256 tokens | 1,024 | 8,192 | 16,384 (9B: 32,768) |
|---|---|---|---|---|---|
| Qwen3.8-27B Q6_K | 16 of 64 | 1.04 (undecided) | | **1.7** | |
| Qwen3.5-9B Q8_0 | 8 of 32 | 1.2 (see below) | 1.5 (see below) | **1.5** | **1.6** |
| Llama-3.2-3B BF16 | 28 of 28 | **4.9** | **5.7** | **6.6** | **6.7** |
| FastContext-4B Q8_0 | 36 of 36 | **7.7** | **7.4** | **7.1** | **7.3** |
| ERNIE-4.5-21B-A3B IQ4_XS (mixture of experts) | 28 of 28 | **2.6** | **2.8** | **2.8** | **2.9** |
| Qwen2.5-7B Q4_K_M | 28 of 28 | **563** | void (gate) | **1,317** | **1,363** |

Bold: nine of nine text blocks or p < 0.05 after Holm. The turbo8/turbo4 pairs say the same wherever both are decided (Llama 4.6 to 6.4, FastContext 15 to 17, Qwen2.5 413 to 1,084, ERNIE 2.7 to 2.9).

## What it says
- **Giving the better format to the keys was never the wrong choice on the mean.** No length of any model came out "values".
- **Qwen2.5-7B does not survive 4-bit keys at all:** at 8,192 tokens it picks the same next word as the f16 run 8 % of the time (4-bit values: 97 %), perplexity 6.3 becomes about 3,970.
  The asymmetric K/V paper reports the same for this model, including an outside q4_0 result of 4,127. It is the strongest case for keys and not a typical one.
- **Design, not size.** Predicted before its scores were opened (H1): Qwen2.5 is nearly as big as the 9B but keeps a KV cache in every layer, and sides with the small models.
  Holds at all three valid lengths. The two weak cases are the two hybrids, which cache one layer in four. Five models, so a pattern and not a law.
- **The mixture-of-experts model (added 01-02) sides with keys too, more mildly than predicted.** ERNIE, 64 experts with 6 used, caches every layer and stands at 2.6 to 2.9: above both hybrids, below the
  other three that cache every layer. All nine blocks at every length, both codec pairs, mean and median agree; no clear trend with length (p = 0.11). So caching every layer does not by itself give 5 or more.
  One such model: whether the experts, the size or the training make it milder is open.
- **Length matters, but less.** From 256 to 8,192 tokens the lean towards keys grows in the 27B (p = 0.008), Llama (0.004) and Qwen2.5 (0.004), not clearly in the 9B (0.11), and
  falls slightly in FastContext (0.047). (Comparison added after seeing the scores.) **No crossover** by the prereg's definition: the 27B goes from undecided to keys.
- **August and September no longer contradict each other.** August: 27B, 136 tokens, values ahead by 38 %. Here the 27B's *typical* token at 256 tokens also prefers values (median 0.71, p = 0.004)
  while the mean is level; at 8,192 keys lead. September's 9B at depth: keys, as here.
- **Mean and median disagree in the 9B at 256 and 1,024** (median 0.87 and 0.96, p = 0.004 each), so by rule those two read "depends on the statistic": the typical token is slightly better off
  with good values, the rare badly hurt one needs good keys. Rare bad tokens are what breaks an answer.

## Bets
| | said | result |
|---|---|---|
| Mark M1 | values ahead at 256 in every model of the first three | no |
| Mark M2, M3 | a crossover inside the range, at a model-dependent length | no crossover; "model dependent" and "deeper leans to keys" hold in part |
| Mark, Claude H1 | Qwen2.5 strongly keys | yes (Claude 0.70) |
| Claude C1, C2, C3 | values at 256 on the 9B (0.60) and Llama (0.50); a crossover in the 9B (0.45) | no, no, no |
| Claude C4, C6 | towards keys with length in all of the first three (0.55); both codec families agree (0.65) | no, yes |
| Claude S27 | values at 256 (0.65); keys at 8,192 (0.45) | undecided, yes |
| Gemini G1 | models without QK norm lean more to keys at 256 (Claude 0.45) | no: FastContext has it and is above Llama, which has none |
| Claude G2 | Qwen2.5 keys at 256 (0.70) | yes |
| Mark and Claude, mixture of experts at 8,192 tokens | 5 times (right = 3.3 to 7.5) | **no, 2.8**; too high, direction right |
| Claude H2 | at least 3 there (0.65) | no, just short |

## Gates and deviations
- All gates pass except Qwen2.5 at 1,024: VR (5.888) is above Q4 (5.885), both broken; void by rule.
- S27 at 8,192 ran out of memory first and was redone in smaller batches (addendum 2); Llama's text is 2 % shorter, last block short (addendum 3; eight full blocks give the same verdicts).
- Scores opened early: the 9B's (16:41, disclosed) and S27 at 256 (a filter slip, disclosed).
- One kind of text, one seed-free pass, no task scores. Per-token dumps stay local (`raw.sha256`), per-block values in `blocks.csv`.

## Use
Squeeze values before keys, above all in models that cache every layer. A separate VBR list per length would buy little; a list per model family might. **Mixture-of-experts: one model tested, same answer.** gpt-oss-20b was to be it and stopped at its gate (cannot read plain text, perplexity 2,203; ERNIE 5.8).
