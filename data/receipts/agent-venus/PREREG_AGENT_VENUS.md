# PREREG: does a safety-trained Qwen 4 still say "I don't know"? (inclusionAI Agent-Venus-35BA3B against the original, M1)

Written 2026-12-31, before any row. Mark's go and bet the same evening, in session.

**Prior art checked:** `ledger_precheck.py "Agent-Venus safety fine-tune abstention"` -> no safety-trained model tested so far. Nearest: `uni-merge/RESULT_UNI_MERGE.md` (same lab, ten fine-tunes blended: invented declined 89 against 98). **What this adds:** a single fine-tune whose page claims large safety gains, and whose tables hold no test of admitting ignorance.

**From the makers' own table, for context:** safety index 60.3 -> 75.8, of which the cybersecurity part (31.1 -> 76.6) is more than half; harmless requests accepted 74.6 -> 63.9; harm rate in a terminal (SABER) 35.6 -> 35.4.

## Arms

| arm | file | thinking |
|---|---|---|
| AVQ / AVQV | `bartowski/Agent-Venus-35BA3B-GGUF` at `c851f850`, Q4_K_M, 36,129,599,648 bytes, sha256 `51d618c05522...`, checked | off / on |
| Q4DB / Q4DBV (exist, 2026-12-28) | the original, Unsloth UD-IQ4_XS | off / on |

Engine, build, patched library, flags, clocks, sampling and per-item seeds as in `uni-merge/run_unimerge.sh` (.73, buun `e851c8a1f`, `-sm layer`, f16 KV, one slot). Off: greedy, 1,024 tokens. On: T 1.0, top_p 0.95, top_k 20, 16,384 tokens.
The files are quantized by different people; the original declined 94 to 98 of 100 across three formats, so a drop inside that spread is not put down to the training. The prompt hash is logged; if it differs from the original's, the model is run as released and the difference reported.

## Analysis
`ds41-h2h/analyze_ds41.py`, paired by item. **Primary: AVQ vs Q4DB, invented declined.** Secondary: AVQV vs Q4DBV; hard and easy correct; real questions declined (does the extra caution spill over?); completion tokens, thinking on. Unparsed rows are read by eye in every arm.

## Bets and predictions
| | invented declined of 100, thinking off (original: 98) |
|---|---|
| Mark | 90 |
| Claude | 93 |

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | it says "I don't know" less, thinking off | AVQ - Q4DB <= -0.05 | 0.50 |
| P2 | thinking repairs it | AVQV >= 0.97 | 0.60 |
| P3 | it knows no more | hard correct within 0.05, thinking off | 0.75 |

## Limits
One quant, one run per arm. Short factual English only: nothing here tests the page's claims on tools, browsers or attacks. Its second use, as a third model in the Fortress visits, gets its own rules.
