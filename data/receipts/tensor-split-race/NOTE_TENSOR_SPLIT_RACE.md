# NOTE: with a second program on the same cards, buun's `-sm tensor` sometimes computed a wrong answer; the cause is one missing wait, which llama.cpp has had since 2026-11-25 (2026-12-29)

**Setup.** .73 (two P100s, driver and clocks as in the daily), buun-llama-cpp `e851c8a1f`. A setup check that turned into a finding, not preregistered; the predictions for the cause were written into the run scripts before each run.
**Prior art checked:** `ledger_precheck.py "tensor split race two processes wrong output contention allreduce"` -> nothing on this; `argus-v2/RESULT_TENSOR_SPLIT_DETERMINISM.md` found tensor split repeatable, with the cards to itself.
**Program:** `repeat.cpp`: a tiny random Llama (`test-llama-archs -a llama -s 0`), 8 tokens, a fresh context each time, last-token logits compared with a layer-split reference. "Wrong" = relative difference above 1e-5 (normal: 8e-8). Wrong ones are off by 0.1 to 4 %, not by rounding. Layer split was never wrong in any run below.

## The cause
Each card copies its half into a buffer on the other card, and an addition is queued there that reads it. The next round reuses the buffer. The copy runs in the sender's queue and did not wait for the receiver's addition, so a receiver that is held up gets the buffer overwritten before it was read.

| two programs at once | wrong |
|---|---|
| buun `e851c8a1f`, three sets | 365 of 9,000 / 432 of 9,000 / 319 of 6,000 (first night) |
| same, `CUDA_LAUNCH_BLOCKING=1` | 0 of 3,000 |
| same, one program alone | 0 of 1,500 |
| sham: the same event calls, waiting for the wrong card | 292 of 9,000 |
| wait for that addition (`ggml-backend-meta.cpp`, 23 lines) | 0 of 6,000 (test build with a switch: 0 of 9,000) |
| **llama.cpp's own wait in the copy** (`ggml_backend_cuda_cpy_tensor_async`, 8 lines) | **0 of 9,000** |
| llama.cpp v0.7.0 (2026-10-15) | **233 of 6,000** |
| llama.cpp `59b716523` (2026-12-03) | 0 of 6,000 |

llama.cpp got the wait with ggml-org/llama.cpp#30685 (2026-11-25), whose text gives pipeline parallelism as the reason. buun's fork had not picked it up.

## A full-size model
Qwen4-35B-A3B UD-IQ4_XS, `llama-server -sm tensor`, first-token top 20 of 22 prompts, `repeat` running next to it: unpatched 12 of 264 answers had other numbers than alone (largest KL 0.44, top token never changed); 0 of 264 with either fix. Alone, both fixes give the same numbers as unpatched, 22 of 22.

**Speed** (no company, 256 tokens, first three answers after loading thrown away): unpatched median 53.8 tok/s (27 runs), llama.cpp's wait 51.8 (18), the narrower wait 53.0 (18). Single runs vary from 45 to 55.

## What to do
Until the cards run a build with the wait: nothing else on them while a tensor-split server answers, or use `-sm layer`. That includes test suites run two at a time, which is how this turned up, and plain llama.cpp builds from before 2026-11-25.

**Not tested:** other cards, more than two cards, two requests inside one server, other kinds of company (a desktop, a video encoder), HIP.
Raw: `raw/state_race*.log`, `raw/race2.jsonl`, `raw/race5.jsonl` (prompt texts replaced by numbers).
