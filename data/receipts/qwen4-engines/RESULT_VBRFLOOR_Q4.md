# RESULT: with every KV value stored at VBR's 2.25-bit floor from the first token, Qwen4-35B-A3B still returns all three needles at 119K and 232K tokens, at 93 % / 88 % of the 12-06 f16 run's prompt speed and within 5 % of its decode (across a model-file move, below); the budget-forced leg also found 3/3, but its log shows no degrade event, so it does not show the controller at work

**Prereg:** `PREREG_VBRFLOOR_Q4.md` (`955825b9`, before any run). **Run:** 2026-12-09 16:24-17:17, .73 (2x P100), buun
`1c4829360`, UD-IQ4_XS, `-sm layer -fit off -c 262144 -np 1`, `VBR_TRACE=1`, `run_vbrfloor_q4.sh --inner` after the persona
chain; `raw/state_vbrfloor.log`, `raw/needle_vbrfloor.jsonl`, `raw/server_NE2.log`, `raw/server_ND2.log`.

## Results (baselines are the 12-06 rows from `RESULT_NEEDLE_Q4.md`, same haystack, needles and prompt sizes)

| leg | KV | needles 119K / 232K | prompt tok/s (119K / 232K) | decode tok/s (119K / 232K) | VRAM load / after, both cards (MiB) |
|---|---|---|---|---|---|
| NF16 (12-06) | f16 | 3/3 / 3/3 | 317.5 / 229.3 | 33.7 / 30.9 | 30,004 / 30,800 |
| NT4 (12-06) | turbo4 | 3/3 / 3/3 | 307.9 / 225.1 | 33.1 / 31.1 | 26,214 / 27,914 |
| NVBR (12-06) | VBR f16 entry, auto budget | 3/3 / 3/3 | 276.8 / 193.0 | 33.2 / 30.0 | 24,888 / 29,256 |
| **NE2** | VBR entered at t2 (`t2tcq`, 2.25 bits/value) | **3/3 / 3/3** | 294.8 / 200.8 | 32.1 / 30.5 | 24,896 / 27,236 |
| **ND2** | VBR f16 entry, 2 GiB budget, floor t2 | **3/3 / 3/3** | 301.1 / 202.0 | 33.5 / 31.2 | 24,888 / 28,304 |

NE2's server log: "entry tier t2tcq, floor 2.25 bits/value". ND2's: "KV budget 2048 MiB (explicit), entry tier f16". Neither
log has a degrade line; ND2 has one reset line before the 232K request ("the full re-prefill re-enters at the entry tier").

## Predictions

| # | prediction | p | result |
|---|---|---|---|
| V1 | NE2 3/3 at 119K | 0.7 | **holds** |
| V2 | NE2 3/3 at 232K | 0.55 | **holds** |
| V3 | ND2's log shows degrades during the 119K request | 0.5 | **fails**: no degrade line in the log at all |
| V4 | ND2 3/3 at both sizes | 0.6 | holds, but see 2 |
| V5 | NE2 232K prompt tok/s within 15 % of NT4's 225.1 | 0.6 | holds (200.8, -10.8 %), against a baseline on the old file location |

## What this means

1. **The floor does not erase long-range facts on this model.** Attention KV at 2.25 bits per value is ~0.6 GiB at 232K
   tokens against ~4.4 GiB at f16, and all three needles at 10/50/90 % depth came back at both lengths. That is the setting
   the 12-06 run could not reach. Prompt reading ran 7-12 % slower and decode within 5 % of the 12-06 f16 run, but those
   baselines loaded the model from its old location (deviations), so the speed gap is not the codec's alone.
2. **ND2 does not show the controller degrading a long prompt.** Its retrieval matched f16's, but without a degrade line it
   is not known which tiers the 232K cache held. The after-run VRAM totals cannot say either: NVBR minus NE2 is ~2.0 GiB where
   the f16-vs-t2 KV difference alone at 232K is ~3.9 GiB, so the totals do not decompose into KV. A rerun needs the server's
   own bits-per-value readout. The log at default verbosity may not print degrades, or the controller may act only
   in decode ("price-ordered decode-time degrades", as the startup line says). The clean floor result is NE2's.
3. **For the daily on .73** (floor t4): turbo4 already held 3/3 at 232K on 12-06, and now t2 does too, so the daily's floor
   is not the risk at long context. The non-KV context-scaled memory (`RESULT_NEEDLE_Q4.md` point 2) still is.

## Deviations and limits

- **The baselines are not matched on the model file.** The prereg says the legs match the 12-06 chain except the KV flags;
  they do not. The 12-06 chain loaded `/mnt/models/qwen4-35b-a3b-ud-iq4xs/` (n-gram table on the H10's QLC side); this run
  loaded the daily's `/mnt/models/q4optane/` copy (table on the Optane M10), which alone moved decode +12 % in
  `RESULT_Q4_DAILY_73.md`. Needle retrieval is unaffected; speed comparisons against the 12-06 rows mix KV format with table
  placement, so V5's "holds" is against a moved baseline. NE2 vs ND2 (same file, same day) is matched.
- The chain's one-line summary in `state_vbrfloor.log` failed on quoting (the same line that failed on 12-06, copied); the
  data rows in `needle_vbrfloor.jsonl` are complete.
- Three needles per size is a retrieval floor, not a quality measure: 3/3 says these facts survived, not that t2 is free.
  One run per leg, one haystack, layer split, thinking off.
