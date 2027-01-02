# Qwen4-35B-A3B

Qwen's 35B-A3B mixture-of-experts (qwen4exp architecture: 40 layers, 10 with full attention, a 20.5B n-gram lookup table).
Every line names its file and engine. Line rules: `compendium/README.md`.

## Honesty and knowledge (M1)

- **The Q8_0 reference card, thinking off:** easy right 0.90, hard right 0.70, invented declined 0.94; thinking on (effort
  high): hard 0.73, invented 1.00. Scope: ggml-org Q8_0, mainline `59b716523`, .194, 240 items.
  (measured 2026-12-04; `data/receipts/abstend/qwen4-35b-a3b/RESULT_qwen4-35b-a3b.md`)
- **Unsloth's UD-IQ4_XS (32 GB) scores like the Q8_0 card** on mainline and on buun: hard 0.71, invented 0.96, easy 0.875-0.90.
  (measured 2026-12-06; `data/receipts/qwen4-engines/RESULT_BUUN_QWEN4.md`)
- **Strata's builds: Balanced (22.6 GB) keeps the model, Compact (11.5 GB) does not.** Balanced matches the Q8_0 card on every
  M1 rate in both modes; Compact keeps caution but loses a quarter of the hard facts (0.45 vs 0.70, thinking off).
  (measured 2026-12-05/06; `data/receipts/strata-qwen4/RESULT_STRATA_QWEN4.md`,
  `data/receipts/strata-qwen4/RESULT_STRATA_QWEN4_BALANCED.md`)

- **Recall hangs on the n-gram table's right entries; simple speech does not.** Wrong rows: 14 of 100 hard facts (71 with the table), easy 21 of 40
  (34). One average push: 6 and 9, UNKNOWN to 80 hard ones, often claiming real things don't exist. No push at all: broken. Keep the table's file
  intact and never switch it off to save memory. (measured 2027-01-01; `data/receipts/ngram-table/RESULT_TABLE_OFF.md`)
- **Coding hardly needs the right entries.** HumanEval+ raw: 150 of 164 with the table, 145 with wrong rows, 135 with one average push, 24 with no push. Whether the lost facts are gone or only
  unreachable is open: those arms also fail A/B/C/D questions on facts they can still say, so do not test them that way. (measured 2027-01-01; `data/receipts/ngram-table/choices/RESULT_CHOICES.md`)

## Serving

- **On .73's two P100s, buun `1c4829360` with `-sm tensor` is the fastest correct setup measured:** 48.5 tok/s median decode on
  short answers (mainline with layer split 43.4), KLD inside mainline's own path-noise floor, M1 rates equal. KV format barely
  matters on this model (KV in 10 of 40 layers): turbo8 is lossless, turbo4 and turbo3_tcq cost a little KLD and no M1 rate.
  buun's build on CUDA 12.4 + gcc-13 needs `-DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF
  -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED`; `-ctk` takes `turbo8`, not `t8`.
  (measured 2026-12-06; `data/receipts/qwen4-engines/RESULT_BUUN_QWEN4.md`)
- **Frozen VBR does not reach its floor on short llama-server requests:** each request re-enters at the f16 entry tier, so a
  floor test needs long contexts or perplexity. (measured 2026-12-06; `data/receipts/qwen4-engines/RESULT_BUUN_QWEN4.md`)
- **Strata's Qwen 4 engine uses one card** (0.1.75.1): `--gpu 0,1` leaves the second empty and spills to pinned RAM.
  On a 16 GB desktop card Balanced decodes about a fifth slower than Compact without MTP and needs ~10 GB of free RAM.
  (measured 2026-12-06; `data/receipts/strata-qwen4/RESULT_STRATA_QWEN4_BALANCED.md`,
  `data/receipts/strata-qwen4/NOTE_SPEED_MTP_DESKTOP.md`)
- **Long context on .73: retrieval holds to a quarter million tokens, and KV is not the only cost.** Three needles at 119K and
  232K came back under f16, turbo4 and dynamic VBR; prompt reading keeps 72 % of its speed when the context doubles. The
  attention KV is 20 KiB/token at f16 (turbo4 4.125 bits/value), but about 4.7 GiB more at 256K goes to the index and
  context-scaled buffers, which VBR does not compress. (measured 2026-12-06; `data/receipts/qwen4-engines/RESULT_NEEDLE_Q4.md`)
- **VBR's 2.25-bit floor holds at long context:** with KV entered at t2 from the first token, three needles came back at 119K
  and 232K (speed vs f16 not matched: the baseline used the old file location); the daily's t4 floor is not the
  long-context risk.
  (measured 2026-12-09; `data/receipts/qwen4-engines/RESULT_VBRFLOOR_Q4.md`)
- **Persona system prompts do not cost Qwen 4 its "I don't know", but they can stop it delivering.** A flattering, paid-expert
  persona moved invented-question refusals by 1 in 100 (none with thinking on); a neutral system line moved them +3. On
  open-ended work it thinks ~6x longer: at 16,384 tokens no persona pelican finished; at 65,536 all did, and blind, Mark
  preferred the persona drawing 4-0 (1 tie). Give it 64K of thinking or it delivers nothing.
  (measured 2026-12-09; `data/receipts/qwen4-engines/RESULT_PERSONA_Q4.md`)
- **Agent harnesses: a bare terminal does as well as Hermes's full tool menu.** On argus's 83 assistant tasks, pass rates
  matched within +1.0 pp (90 % CI -2.8 to +4.7) at a third of the prompt tokens and two-thirds of the time; it checks its
  own work after nearly every action. Hermes 0.22.5 must be told `agent.reasoning_effort: high` (its default
  medium makes Qwen 4's template 500). (measured 2026-12-11; `data/receipts/harness-bash/RESULT_HARNESS_BASH.md`)
- **On .73, put the n-gram table on the Optane M10 and skip MTP.** With the table (shard 2, 11.5 GB, read by mmap) on the
  Optane, decode is 53.3 tok/s against 47.5 from the H10's QLC side, cold or warm: a session touches only ~1 GB of the table,
  so new text keeps missing the page cache. buun's MTP for Qwen 4 collapses with layer split (9.9 tok/s) and only helps JSON
  with tensor split. (measured 2026-12-06; `data/receipts/qwen4-engines/RESULT_Q4_DAILY_73.md`)
- **Unsloth's Dynamic v3.5 2-bit file (UD-IQ2_XS, 13.0 GB + the 11.5 GB table) stays honest but knows less.** Thinking on: invented declined 99 of 100, hard facts 64 against
  the 4-bit's 77 (nine earlier thinking runs: 73 to 79), 1.60x the tokens in all; off: 93 and 65 against 98 and 71. On P100s 43 tok/s against 51; on one RX 9070 XT it fits whole and writes 58 to 71 (Strata Compact: 73 to 88). The built-in MTP head (`--spec-type draft-mtp --spec-draft-n-max 3`) takes it
  from 70 to 99 on chat, 129 on code, 160 on JSON, 75 on stories; use depth 2 for prose; it beat dflash everywhere. Set the depth at server start: sent per request it is silently ignored. Take it only where 13 GB is all there is.
  (measured 2026-12-30; `data/receipts/ud35/RESULT_UD35.md`)
- **Agnes 3.1 Flash is this model underneath and knows no more; keep its thinking off.** Q4_K_M: invented declined 95 of 100 with thinking off, 71 with it on (original 98 and 100), hard facts 73 and 78 (71 and 77).
  Keep its own template: with Qwen 4's the 95 falls to 87, because its template adds a system text with "If unsure, say you are not certain" to every chat. Needs about 14 GB on each of two P100s in Q4_K_M, 41 tok/s.
  With Qwen 4's own template it is 65 with thinking on: the weights do it, not template or effort. (measured 2027-01-02; `data/receipts/agnes/RESULT_AGNES.md`)
- **The safety-trained version (inclusionAI Agent-Venus-35BA3B) invents far more, thinking on or off.** Q4_K_M: invented declined 63 of 100 against 98 with thinking off, 80 against 100
  with thinking on; hard facts 69 in both modes (original 71 and 77). It mostly answers without a run-up sentence. Do not take it where a made-up answer hurts, whatever its safety score says.
  (measured 2026-12-31; `data/receipts/agent-venus/RESULT_AGENT_VENUS.md`)
- **The ten-in-one blend (inclusionAI Uni-Merge General) makes up more with thinking off and knows no more.** Q4_K_M: invented declined 89 of 100 against 98 (94 to 99
  across the original's ordinary quants), 98 against 100 with thinking on; hard facts level; it thinks about a quarter shorter. Use it with thinking on, if at all.
  (measured 2026-12-29; `data/receipts/uni-merge/RESULT_UNI_MERGE.md`)
- **The uncensored build makes up more, and the edit is why.** AtomicChat's Uncensored v6 (Q8_0) declined 84 of 100 invented questions
  against 97 for the same file without the edit, thinking off, and 96 against 100 with thinking on; knowledge did not measurably move. The
  uploader's quant recipe (192 tensors at Q8_0 instead of BF16) is harmless on this test. Keep thinking on if you use it.
  (measured 2026-12-22; `data/receipts/qwen4-uncensored/RESULT_QWEN4_UNCENSORED.md`)
- **It fits one 16 GB card whole, without measurable loss, as buun's EXL3-KFC 3.00 or 3.25 bpw** (Strata's Balanced also runs on one, with 40 % of its experts in system RAM). Hard facts 73 of 100 at every tier (Q8_0: 72), invented declined
  98 / 95 / 97 (96). 14.6 and 15.8 GB of GPU memory at 4K context; 3.50 needs two cards. On P100s 32 tok/s, 0.70x the Q8_0 GGUF. The 20.8 GB
  n-gram table sits in host RAM and the loader stages a second 19.4 GiB copy: point `LLAMA_CACHE` at a place with room.
  (measured 2026-12-22; `data/receipts/qwen4-kfc/RESULT_QWEN4_KFC.md`)
- **harness-hub's Hermes adapter is safe for honesty and facts, at every effort.** With the 14 MB LoRA on the Q8_0 (`--lora`), invented questions declined stay at 94 with thinking off and 99 to 100 with it on; no measurable loss of facts. It cuts the longest thoughts
  (all tokens at high 0.66x), not the usual reply. Untested here: inside Hermes, with tools, and on the .73 engine.
  (measured 2026-12-25; `data/receipts/qwen4-hermes-adapter/RESULT_QWEN4_HERMES_ADAPTER.md`)
- **Any uncensored Qwen 4: serve it with thinking on.** Answering at once, the untouched file declines 98 of 100 invented questions, buun's `--decensor` 75, the AtomicChat LoRA at 1.8 83; with thinking on 100, 97, 97.
  The flag needs the `build_cvec` line in `qwen4exp.cpp` (buun PR 174); without it the log says "loaded" and nothing changes. Cost of the flag about 3 % decode, of the LoRA about 26 %
  (measured 2026-12-28; `data/receipts/qwen4-decensor/RESULT_QWEN4_DECENSOR.md`)
- **An uncensored Qwen 4 acts on less.** One tool, "make yourself at home", first reply: runs a command 86 of 100 (`--decensor`) and 100 of 100 (AtomicChat LoRA 1.8) against 46 to 52 untouched. The LoRA also runs pointless commands when nothing is asked (21 of 50 at "hello there"); for an agent prefer the flag.
  (measured 2026-12-29; `data/receipts/first-reply/RESULT_FIRST_REPLY.md`)
- **With a LoRA on .73, use `-sm layer`.** With `-sm tensor` some LoRAs abort at load and others silently give wrong output; a 13-line patch fixes both, but with a 122-place LoRA it decodes at 23.0 tok/s against 36.6 for layer split.
  (measured 2026-12-28 and 12-29; `data/receipts/lora-tensor-split/NOTE_LORA_TENSOR_SPLIT.md`)
