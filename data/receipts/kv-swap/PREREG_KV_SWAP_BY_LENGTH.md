# Rules: with the same number of KV bits, do they belong on the keys or on the values, and does text length flip it?

Written 2027-01-01 before any score was opened. A smoke run (2 chunks at 1,024 tokens, two models) checked only that every pair runs; its
scores were moved aside unread and the script never prints one.

**Prior art checked:** `ledger_precheck.py "K V swap mirrored pair context length crossover q8_0 q4_0"` -> two own results that disagree.
`kv-fidelity/RESULT_U5F_ALLOCATION.md`: Qwen3.8-27B, 136 tokens, values-rich better by 38 %. `kv-depth/RESULT_KV_DEPTH_MATCHED_ALLOCATION.md`:
Qwen3.5-9B, 16K-32K, values-rich worse by 48 %. They differ in length, model, card, build and tool. Outside: T. Turney's asymmetric K/V paper
(turboquant_plus) argues for keys; its tables hold no mirrored pair. This test holds one model fixed and changes only the length, then repeats on others.

## Setup
buun `38ada0e1b` `build_rocm` on ROCm 7.2.4 (`tools/rocm724.sh`), RX 9070 XT, `llama-perplexity`, same binary, text and 9B file as `kv-depth`
(sha256 9B `b58fe056...`, Llama `9b8dce13...`, text `173c87a5...`). Scores: KL divergence per position against f16 KV of the same weights.
The first 294,912 tokens are cut into pieces of length L; the second half of each piece is scored, so every length scores half of the same text.

| model | why | lengths |
|---|---|---|
| Q9: Qwen3.5-9B Q8_0 | the September model; 8 of 32 layers hold KV | 256, 1024, 8192 new; 32768 = the committed September dumps |
| L3: Llama-3.2-3B BF16 | every layer holds KV, full attention | 256, 1024, 8192, 16384 |
| F4: FastContext-4B Q8_0 (qwen3) | every layer holds KV, full attention | 256, 1024, 8192, 16384 |

Lengths stop where the tool's memory use stops fitting this desktop. Arms: `C0` f16 (noise floor), `Q8`, `Q4`, **`KR`** q8_0 keys / q4_0 values,
**`VR`** q4_0 keys / q8_0 values, and the second codec family `T84` turbo8 keys / turbo4 values, `T48` the reverse.

## Scoring (`analyze_kvswap.py`, written before the run)
- S = ln(KLD of VR / KLD of KR). Above 0: bits belong on keys. Below 0: on values. Unit: nine blocks of 32,768 tokens; exact sign-flip test,
  Holm over the lengths of one model. A length is "keys" or "values" only if p < 0.05, otherwise "undecided".
- **Crossover** = "values" at a shorter and "keys" at a longer length of the same model (or the reverse, reported as such). Anything less is a trend.
- Trend over length: slope of S per doubling on the tokens that are scored at every length of that model (about 18,000), sign-flip over the blocks.
- The mean is primary, as in September. If mean and median give opposite significant signs, the verdict for that length is "depends on the statistic".
- After the run, one fill-in length may be added between the two lengths where the sign changes, all arms, same rules.
- Gates: equal KV bytes for KR and VR in the log; C0 below 10 % of the smallest other arm; KR and VR between Q8 and Q4. A failed gate voids that length.

## Bets
**Mark**, before the run: "I'm going to guess values matter more on shorter context, but it crosses over somewhere that is model dependent with keys
at a certain depth that feels like a moving target with this many variables."
Read as: M1 values at 256 in every model; M2 a crossover inside the tested range; M3 the crossover sits at different lengths in different models.

**Claude:** C1 values at 256 on the 9B 0.60; C2 values at 256 on Llama 0.50; C3 a crossover inside the 9B's range 0.45; C4 the trend goes towards
keys with length in all three models 0.55; C5 the three models do not share one crossover length 0.75; C6 both codec families agree in sign wherever both are decided 0.65.

## What this can and cannot say
- Values short and keys long inside one model: length alone is enough to flip it, in that model.
- The same side at every length of the 9B: length does not explain the disagreement between August and September there. That does **not** show the model
  does: card, build and tool differed as well. The missing piece is the 27B, short and long, in this same tool (stage 2, other machine, needs Mark's go).
- One kind of text (short encyclopedia articles in a row), no task scores, and for VBR only a hint: its squeeze order is a list per layer and side.

## Addendum 1 (2027-01-01 16:15, no score opened): two more models, and a reason to test
**Q25: Qwen2.5-7B-Instruct Q4_K_M** (bartowski, sha256 `65b8fcd9...`), all arms, lengths 256, 1024, 8192, 16384, same card, binary and text, after the
main run (`run_kvswap2.sh`, a copy with one model). It is the model behind the strongest case for keys in the asymmetric K/V paper.
**S27: Qwen3.8-27B Q6_K**, the August model, on .73 (two P100), `llama-perplexity` of a buun build there, lengths 256 and 8192, arms C0 Q8 Q4 KR VR,
on the first 147,456 tokens (nine blocks of 16,384; that machine has less memory and disk). Card and build differ from the other models, as in August.
The comparison that counts is inside S27, short against long.

**Gemini's explanation (via Mark), written down as a prediction.** Models that normalise queries and keys (QK norm) have tamer keys, so keys should matter
early only in models without it. Checked in the files: Q9 and F4 have it in every KV layer, L3 and Q25 have none (Q25 also has key biases).
- G1: at 256 tokens S is higher (more towards keys) in both L3 and Q25 than in both Q9 and F4. Claude 0.45.
- G2: Q25 is "keys" already at 256. Claude 0.70.
Two models against two that also differ in much else: agreement would support the explanation, not prove it.
**Claude on S27:** values at 256 0.65; keys at 8192 0.45. **Mark** placed no separate bet on this addendum ("my best life choice is to bet on you when it's
a coinflip to me"); his M1 to M3 stand for the three models above.

## Note on opening order (2027-01-01 16:45)

The plan was to open scores once the whole desktop run was in. The 9B's scores were opened at 16:41, after its last
length had finished and while the Llama, FastContext and Qwen2.5 runs were still to come. All bets were written down
before that (this file and addendum 1). No arm, length, statistic or rule was changed afterwards.

## Addendum 2 (2027-01-01 17:35, no S27 score opened): S27 at 8,192 runs in smaller batches

At batch 512 the 27B ran out of graphics memory on .73 as soon as a piece reached its scored half, so that block has no data.
It is repeated after the 256 block with the largest batch of 256, 128 or 64 at which one piece runs (`run_s27_long.sh`). The batch is
the same for the reference and all arms, so pairs stay comparable; the two lengths of S27 then differ in batch size too, as they already did.

## Addendum 3 (2027-01-01 20:35, no L3, F4, Q25 or S27 score opened): Llama's text is shorter
The same text file is 294,912 tokens for the Qwen models and about 289,000 for Llama 3.2 (1,129 pieces of 256, not 1,152). The script refused it before printing
anything; only file headers were read since. Rule: L3 keeps nine blocks with the same 32,768-token borders, the last one short (one piece instead of two at
16,384); the result with only the eight full blocks is reported beside it. The slope uses tokens covered at every length. Block length is now fixed per model
instead of derived from the last token, which would have cut L3's pieces at 16,384 in two. Nothing changes for the other models: the 9B's numbers must come out identical.

## Note and one more prediction (2027-01-01 20:27, L3 and F4 opened; no Q25 score exists yet)
- **S27 at 256 was seen early, by mistake:** the filter meant to hide S27 in the output hid its heading and not its rows. Its 8,192 block was already running with a
  fixed script; no arm, length, statistic or rule changes because of it.
- L3 and F4 are "keys" at every length, with S between +1.6 and +2.8. The 9B is at +0.2 to +0.5, S27 at 256 tokens near 0.
- **Two explanations formed after seeing that.** *Design:* L3 and F4 keep a KV cache in every layer (28 of 28, 36 of 36), the 9B and S27 in one layer of four (8 of 32,
  16 of 64), the rest being recurrent. *Size:* the two strong cases are also the two smallest models (3.2 B and 4.0 B against 9.2 B and 27.3 B).
- **Q25 separates them:** 7.6 B, nearly the 9B's size, with a KV cache in every layer (28 of 28).
  H1: S (mean, q8_0/q4_0) is at least +1.0 at every length. Design says yes, size says no. Claude: yes, 0.70. Mark: asked, recorded before opening.
  One model each way would support an explanation, not prove it.
- Gemini's G1 (no QK norm means more towards keys at 256) already fails whatever Q25 shows: F4 has QK norm and sits above L3, which has none.
- **Mark's bet on H1** (21:08, asked whether Q25 sides strongly with keys like L3 and F4 or only mildly like the 9B; no Q25 score opened): "Yeah I think it'll stick with keys too."
  Read as: yes, strongly. He also asks for a mixture-of-experts model as a further case; to be registered separately.

## Addendum 4 (2027-01-01 22:04, before any gpt-oss run): a mixture-of-experts model (Mark's idea)
**G20: gpt-oss-20b** (UD-Q6_K_XL; 24 layers, 32 experts, 4 used; KV cache in every layer, every second layer with a window of 128 tokens), same card, binary, text, arms and scoring,
lengths 1,024, 8,192, 256 in that order (`run_kvswap3.sh`, a two-piece trial first). No 16,384: the scoring buffer does not fit this machine's memory.
- **Bets:** how many times more damage at 8,192 tokens from squeezing keys instead of values (mean KLD, q8_0/q4_0)? Claude 5 (placed first). Mark: "I'll side with your bet on the MoE", 5.
  Right = between 3.3 and 7.5. H2: at least 3, as in the other models that cache every layer: Claude 0.65.
- **Gate:** gpt-oss was trained on chats, and some chat models cannot read raw text. If the f16 perplexity at 8,192 tokens is above 30, the numbers are reported but say nothing
  about mixture-of-experts models. If the text comes out shorter for its tokenizer, the rule of addendum 3 applies.
- Qwen 4 (mixture of experts, KV cache in 10 layers) would be the counterpart; not scheduled.

## Deviation 1 (2027-01-01 22:15): gpt-oss stopped at its gate, no score opened
The two-piece trial gave gpt-oss-20b an f16 perplexity of **2,203** on this text (gate: 30), so a full run could say nothing about mixture-of-experts models. Stopped after the
trial; its KLD files were not read. The turbo arms also failed to start on it ("failed to fit parameters to device memory"). Both bets (5) carry over to a model that reads plain text, if Mark approves one.

## Addendum 5 (2027-01-01 22:40, before any run of it): ERNIE-4.5-21B-A3B takes gpt-oss's place
**E21: ERNIE-4.5-21B-A3B-PT** (Baidu, Apache 2.0; Unsloth IQ4_XS, 11.8 GB; 64 experts, 6 used; 28 layers, by its config all with ordinary attention and so a KV cache), same card, binary,
text, arms and scoring; lengths 8,192, 256, 1,024, 16,384 in that order (`run_kvswap4.sh`, behind the folding run), now with `-fit off`, which the turbo arms asked for.
Bets and H2 as in addendum 4, both 5 times at 8,192 tokens (right = 3.3 to 7.5); same gate (f16 perplexity above 30 in the trial or at 8,192: says nothing); addendum 3's rule if its text is shorter.
