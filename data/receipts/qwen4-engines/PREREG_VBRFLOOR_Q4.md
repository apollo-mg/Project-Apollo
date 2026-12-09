# Pre-registration: does Qwen4-35B-A3B still find needles at 119K and 232K tokens when VBR's KV sits at the 2.25-bit floor? (2026-12-09, written before any run)

**Why:** `RESULT_NEEDLE_Q4.md` (12-06) found all three needles at both lengths under f16, turbo4 and dynamic VBR, but its own
point 3 says VBR never compressed there ("its pool grew by 4.4 GiB ... because the free VRAM covered f16 KV ... the floor's cost
at long context needs a context or a budget that forces it"). And `RESULT_BUUN_QWEN4.md` point 4: in llama-server each
request re-enters VBR at the f16 entry tier, so a frozen budget never reached the floor on short M1 answers. Mark asked
(12-05) how far VBR compresses Qwen 4 and what it costs.

**Prior art checked:** `ledger_precheck.py "vbr floor long context needle retrieval t2"` -> the two receipts above and their
compendium lines (`models/qwen4-35b-a3b.md` L26-35). **What this adds:** the floor actually exercised at long context, two ways:
entered at the floor, and reached by the controller under a budget too small for f16.

## Legs (same as the 12-06 needle chain except the KV flags)

.73, buun `1c4829360`, UD-IQ4_XS (the daily's copy, n-gram table on the Optane), `-ngl 99 -sm layer -fit off -c 262144 -np 1
--cache-ram 0 --jinja`, `needle_q4.py` unchanged (same haystack, needles, depths, prompt sizes, thinking off), `VBR_TRACE=1`.

| leg | KV flags | what it tests |
|---|---|---|
| NE2 | `-ctk vbr -ctv vbr --vbr-entry t2 --vbr-floor t2` | every token stored at the floor from the start (the worst case) |
| ND2 | `-ctk vbr -ctv vbr --vbr-floor t2 --vbr-vram 2G` | f16 entry, controller forced to degrade: f16 attention KV fills 2 GiB at ~105K tokens, t2 holds 262K in ~0.7 GiB |

**Flags checked before the run** (dry parse on .73 with no GPU visible, `--vbr-codec turbo` added only for the check): NE2
logs "entry tier t2tcq, floor 2.25 bits/value"; ND2 logs "KV budget 2048 MiB (explicit), entry tier f16, floor 2.25
bits/value, price-ordered decode-time degrades"; a bad tier (`t9`) is rejected, so the check can fail. The legs leave the codec
on auto, which selected turbo for this model on 12-06 (`raw/server_QBV.log`).

**Runs after `run_persona_q4.sh` in the same .73 window** (`--inner`), only if this file, the script and `vbrfloor.READY` were
committed before the persona chain reaches its end.

Baseline for comparison: the 12-06 NF16 and NT4 rows (3/3 and 3/3 at both sizes), not rerun.

**Recorded:** needles found per size, prompt and decode tok/s, VRAM after load and after the run per card, and from the server
log every VBR trace/degrade line (counted and summarised, tiers reached).

## Predictions (mine)

| # | prediction | p |
|---|---|---|
| V1 | NE2 finds 3/3 at 119K | 0.7 |
| V2 | NE2 finds 3/3 at 232K | 0.55 |
| V3 | ND2's log shows degrades during the 119K request (the controller acts on a long prefill, not only on decode) | 0.5 |
| V4 | ND2 finds 3/3 at both sizes | 0.6 |
| V5 | NE2 prompt tok/s at 232K within 15 % of NT4's 225.1 | 0.6 |

## Limits

One run per leg and size, one haystack, three needles each (a retrieval floor, not a quality measure), layer split, thinking
off. A miss is evidence; 3/3 says the floor did not erase these three facts, not that it is free.
