# NOTE: with a second program on the same cards, buun's `-sm tensor` sometimes computes a wrong answer; alone it never did, layer split never did (2026-12-29)

**Setup.** .73 (two P100s, driver and clocks as in the daily), buun-llama-cpp `e851c8a1f`, unmodified. A setup check that turned into a finding, not preregistered.
**Prior art checked:** `ledger_precheck.py "tensor split race two processes wrong output contention allreduce"` -> nothing on this; `argus-v2/RESULT_TENSOR_SPLIT_DETERMINISM.md` found tensor split repeatable, with the cards to itself.
**Program:** `repeat.cpp`: a tiny random Llama (`test-llama-archs -a llama -s 0`), 8 tokens, a fresh context each time, last-token logits compared with a layer-split reference. "Wrong" = relative difference above 1e-5 (normal: 8e-8).

| 1,500 repeats per program | wrong, tensor split | wrong, layer split |
|---|---|---|
| one program | 0 | 0 |
| two at once, `GGML_CUDA_ALLREDUCE=internal` | **76 and 67** (5 %) | 0 and 0 |
| two at once, variable not set | **96 and 80** (6 %) | 0 and 0 |
| two at once, `CUDA_LAUNCH_BLOCKING=1` | 0 and 0 | 0 and 0 |

Wrong ones are off by 0.1 to 4 %, not by rounding.

**A full-size model too:** Qwen4-35B-A3B UD-IQ4_XS on `llama-server -sm tensor`, first-token top 20 of 22 prompts: identical on every repeat alone; with `repeat` running next to it, 3 of 88 answers had other numbers (mean KL of those rounds up to 0.002, no top token changed).

**Reading.** Making every GPU call wait removes it, so a missing wait between the two cards is the likely cause. Where, is not found yet.

**Until then:** nothing else on the cards while a tensor-split server answers, or use `-sm layer`. That includes test suites run two at a time, which is how this turned up.

**Not tested:** mainline llama.cpp, other cards, more than two cards, two requests inside one server, other kinds of company (a desktop, a video encoder).
