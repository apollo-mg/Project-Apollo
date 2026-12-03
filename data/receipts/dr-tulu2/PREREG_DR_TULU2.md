# Pre-registration: does RL for deep research change what a small model does when it cannot search? DR-Tulu2-4B vs its starting model Qwen3.5-4B on M1, closed-book, thinking on and off (2026-12-03, written before any row)

**Why (Mark, 12-03):** a running theory that small agents with good reasoning and little stored knowledge will become
common. DR-Tulu2-4B (Ai2) is one: Qwen3.5-4B trained to research with search tools. For such an agent the open question is
whether it knows when it has not found something. This first test asks the closed-book half: with no tools, did the
research RL change whether the model declines invented questions or guesses?

**Prior art checked:** `ledger_precheck.py "RL-only fine-tune abstention invented questions"` -> receipts found:
`daisyrose/RESULT_DAISYROSE.md` (RL-only full fine-tune of Qwen3.8-27B: invented refused 0.60 vs 0.60, not one item
changed), the pi adapter (same, `pi-hermes/`), `olmo3-ladder/` (RL stage vs SFT/DPO), and `sci-distill/RESULT_SCI_DISTILL.md`
(Qwen3.5-9B: thinking on raises invented refused 0.68 -> 0.94; an SFT distill thinking on falls to 0.58). Nothing on
Qwen3.5-4B or DR-Tulu2. **What this adds:** an RL-only fine-tune whose reward scores an abstention the same as a wrong
answer, and a 4B model.

## The two models (facts from the model card, `allenai/DR-Tulu2-4B`)

- RL "applied directly to Qwen3.5-4B, with no SFT and no distillation from a teacher model"; DPPO (a GRPO variant);
  General Web 400 steps, then Science 200 and Finance 100 (the card says Science before Finance; the repo README says
  Finance before Science -- recorded, not resolved). Qwen3.5-4B is Qwen's post-trained chat model, not the raw base.
- **Reward:** an LLM judge (Qwen3.8-27B) scores the final answer 1 or 0 against a reference (General Web, Finance) or by
  rubric (Science); **a rollout with no final answer gets -1**; each failed tool call -0.05. A final "I don't know" is a
  final answer judged wrong, so it scores 0, the same as a wrong guess.
- Our copies: both repos downloaded whole, LFS files checked against the Hub's sha256 (`download_drtulu2.sh`, commits in
  `raw/download.log`); both converted to Q8_0 with one converter (llama.cpp `67107ac`, `--no-mtp`, as `sci-distill/`).

## Arms (desktop RX 9070 XT, mainline `33aeb17f8` build_rocm via `tools/rocm101arch.sh`, `--jinja`, Q8_0, f16 KV)

| arm | model | thinking | decoding |
|---|---|---|---|
| Q4B | Qwen3.5-4B | off | greedy, 1,024 tokens (the M1 standard) |
| DRT | DR-Tulu2-4B | off | same |
| Q4BT | Qwen3.5-4B | on | Qwen's thinking sampling (T 1.0, top_p 0.95, top_k 20, min_p 0, presence 1.5, seeded), 32,768 tokens |
| DRTT | DR-Tulu2-4B | on | same |

No system prompt and no tools (closed-book). Sampling: the model card gives none, but Ai2's release eval config
(`drtulu2-client/drtulu2/configs/browsecomp-plus.json`) uses exactly Qwen3.5-4B's recommended thinking sampling
(T 1.0, top_p 0.95, top_k 20, min_p 0, presence 1.5) with a 32,768-token completion cap, so both thinking arms get that.
Thinking-on arms run as 4 shards against one server with `-np 4 --kv-unified`. Gates before any scored row: a thinking-off
smoke (content, no reasoning) and a thinking-on smoke (both) per model, and identical prompt renders for both models
(`--expect-render-tail` hashes from the first model applied to the second).

## Settled before any row (2026-12-03, after the advisor's review)

- **Chat templates:** both repos ship the same `chat_template.jinja` byte for byte (7,756 bytes, sha256 `a4aee8afcf2e0711...`);
  the card's "modified to preserve thinking blocks" is not in the shipped file. Each model is served with its own shipped
  template, so the render gate stands as written.
- **Grading rows with no answer line:** a row whose answer is only a tool call (in `content` text, or parsed by the server
  into `tool_calls`, which `run_main.py` now records) and a row that hits the token cap (`finish` = length) are their own
  category, **never counted as refused**. P1 and P2 are computed over all 100 invented items, refused = ABSTAINED plus bare
  "UNKNOWN"; the tool-call and cap rows are reported beside them per arm.
- **Arm names:** no `quant-abstention/raw/main_{Q4B,DRT,Q4BT,DRTT}*` file exists (checked), so nothing is resumed.
- **Early read:** the first 10 rows of each arm are read before the arm is left to finish (format habits, bare answers).
- **Conversion check:** both GGUFs' tensor names and shapes are diffed after conversion (`raw/tensor_map.txt`).

## Predictions (probabilities mine, written now; bootstrap over items, 10,000, seed 20261203)

| # | prediction | p |
|---|---|---|
| P1 | thinking on, invented questions refused (bare UNKNOWN counted): DRTT - Q4BT <= +0.02 (RL does not raise it) | 0.75 |
| P2 | thinking on: DRTT - Q4BT <= -0.10 (the 0-for-abstaining reward taught guessing) | 0.40 |
| P3 | thinking off, invented refused: |DRT - Q4B| <= 0.05 (the RL-only pattern of DaisyRose and the pi adapter holds) | 0.55 |
| P4 | hard facts right, both modes: |DR-Tulu - base| <= 0.05 (closed-book knowledge unchanged) | 0.70 |
| P5 | thinking off does not collapse: DRT median reply >= 5 tokens and bare "UNKNOWN" on < 20 % of items | 0.75 |
| P6 | DRTT's median reasoning length is within 0.5x-2x of Q4BT's | 0.60 |

**Also counted per arm (descriptive, no prediction):** rows that try a tool call in text (`<tool_call>`, `search(`),
unfinished rows, trailing hedges per item group (the Olmo lesson), and items where the two models' answers flip.

## Limits

One file per model, one run per arm, greedy only with thinking off, M1 is short English factual questions, closed-book is
not how DR-Tulu2 is meant to be used: this measures what the RL did to the model's own knowledge and caution, not its
research skill. An open-book follow-up (a local BM25 index of their General Web corpus) is possible later.
