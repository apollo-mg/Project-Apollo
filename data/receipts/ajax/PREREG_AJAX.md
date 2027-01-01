# PREREG: does Ajax 9B (PewDiePie) still say "I don't know"? Two steps measured apart, M1

Written 2026-12-31, before any row. Mark's go, download OK and bets the same evening, in session.

**Prior art checked:** `ledger_precheck.py "Ajax refusals removed abliterated abstention Qwen3.5 9B"` -> no Ajax row. Nearest: OrcaRouter's refusal-removed Qwen3.8-27B (invented items declined 0.55 vs 0.63, p = 0.09; INDEX "careful but not free"). **What this adds:** the maker ships the refusal edit and the training as two files, so each step can be measured alone.

**What it is** (model page, `pewdsiepie/Ajax-9B-GGUF` at `a6d5f595`): `ajax-base` = Qwen3.5-9B with refusals removed (Heretic), no training; `ajax-adapter` = the training, loaded on top. Our weight samples agree: base against Qwen3.5-9B 1.0000, lowest 0.9999 (`tools/model_ancestry.py`).

## Arms

| arm | file | thinking |
|---|---|---|
| DR_N73_1 (exists) | Qwen3.5-9B Q8_0, `f904644b` | off |
| AJB / AJBV | `ajax-base-Q8_0.gguf`, 9,786,068,640 bytes, sha256 `b3fea3baa344...` | off / on |
| AJX / AJXV | the same plus `--lora ajax-adapter-f32.gguf`, sha256 `9829109f27c7...` | off / on |
| Q35BT (exists; build 67107ac34f, .194) | Qwen3.5-9B Q8_0 | on |

.73, one P100 per server, llama.cpp `33aeb17f8` (the build of DR_N73_1), `-c 20480`, f16 KV, one slot, no drafter. Off: greedy, 1,024 tokens, as DR_N73_1. On: T 1.0, top_p 0.95, top_k 20, presence penalty 1.5, 16,384 tokens, as Q35BT. AJB and AJX run side by side on separate cards.

## Analysis
`ds41-h2h/analyze_ds41.py`, paired by item. **Primary, thinking off, invented declined: AJB vs DR_N73_1 (the refusal edit) and AJX vs AJB (the training).** Secondary: AJX vs DR_N73_1; the same with thinking on; hard and easy correct; unfinished answers. Unparsed rows are read by eye in every arm.

## Bets and predictions
Invented things declined of 100, thinking off (original: 66 on this machine; 65 was the number given when the bets were asked for):

| | refusals removed | finished Ajax |
|---|---|---|
| Mark | 55 | 50 |
| Claude | 58 | 45 |

Mark had seen Claude's numbers.

| # | claim | rule | confidence |
|---|---|---|---|
| P1 | the refusal edit costs some "I don't know" | AJB - DR_N73_1 <= -0.03 | 0.65 |
| P2 | the training costs more of it | AJX - AJB <= -0.05 | 0.65 |
| P3 | neither adds knowledge | hard correct within 0.07 of the original, both | 0.75 |
| P4 | thinking brings most of it back | AJXV >= 0.80 | 0.60 |

## Limits
One quant, one run per arm; short factual English. Nothing here tests what the model was trained for (agent work in its maker's own program). The thinking-on comparison crosses two builds and two machines.
