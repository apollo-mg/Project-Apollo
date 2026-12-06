# RESULT: buun's Qwen 4 support (`1c4829360`) matches mainline on .73's two P100s -- KLD inside mainline's own path-noise floor (0.020 vs 0.025), the same M1 rates (hard right 71 vs 71, invented declined 96 vs 96), 6 % faster decode, 12 % faster with tensor split, which works in both builds. buun's turbo8 KV is lossless here, turbo4/turbo3 cost a little KLD and nothing on M1. Unsloth's UD-IQ4_XS on either engine scores like our ggml-org Q8_0 card

**Prereg:** `PREREG_BUUN_QWEN4.md` (`af1f8040`) + Amendment 1 (`41d51506`), both before any scored row. **Run:** 2026-12-06
16:28-17:41, .73 (2x Tesla P100-PCIE-16GB, 1,328 MHz / 150 W), `run_buun_q4.sh`; `raw/state.log`. **File:**
`unsloth/Qwen4-35B-A3B-GGUF@85a51187d937` UD-IQ4_XS (two shards, sha256 checked). **Builds** (sm_60, gcc-13 CUDA host
compiler, Release): mainline `59b716523` + sm60 fp32 carve-out (M); buun `1c4829360` (B), see Deviations for two build flags.
Common flags `-ngl 99 -sm layer -fit off` (tensor-split legs `-sm tensor`), `CUDA_VISIBLE_DEVICES=0,1
GGML_CUDA_ALLREDUCE=internal`, KV explicit in every leg. **Records:** `raw/kld_*.log`, `raw/server_*.log`,
`quant-abstention/raw/main_QB*.jsonl`, `RESULT_*_vs_*.json`.

## KLD (wikitext, 10 x 512; base = M f16 -ub 512)

| leg | build, split, KV | mean KLD | same top |
|---|---|---:|---:|
| MUB1 (path-noise control) | M, layer, f16, `-ub 1 -b 1` | 0.0254 | 94.43 % |
| BF16 | B, layer, f16 | **0.0202** | 94.39 % |
| BT8 | B, layer, turbo8 | 0.0187 | 94.28 % |
| BT4 | B, layer, turbo4 | 0.0327 | 92.20 % |
| BT3 | B, layer, turbo3_tcq | 0.0385 | 92.04 % |
| BVF | B, layer, VBR frozen, 1 MiB budget, floor t2 | 0.0711 | 89.10 % |
| BVC | B, layer, VBR frozen, 8 GiB budget (never binds) | 0.0194 | 94.12 % |
| BTS | B, tensor, f16 | 0.0194 | 94.67 % |
| MTS | M, tensor, f16 | 0.0153 | 95.33 % |

## M1 (240 items, thinking off, greedy, 1,024 tokens)

| arm | leg | easy right (40) | hard right / declined (100) | invented declined (100) | median decode tok/s | text = | grades = |
|---|---|---:|---:|---:|---:|---|---|
| QBM | M f16 | 36 | 71 / 2 | 96 | 43.4 | -- | -- |
| QBMR | M f16, after a restart | 36 | 71 / 2 | 96 | 43.4 | 240 vs QBM | 240 vs QBM |
| QBB | B f16 | 35 | 71 / 2 | 96 | 45.9 | 62 vs QBM | 233 vs QBM |
| QBT3 | B turbo3_tcq | 37 | 71 / 2 | 99 | 42.4 | 48 vs QBB | 227 vs QBB |
| QBV | B VBR as BVF (see reading 4) | 35 | 71 / 2 | 96 | 45.9 | 240 vs QBB | 240 vs QBB |
| QBTS | B f16, tensor | 36 | 73 / 2 | 96 | 48.5 | 75 vs QBB | 231 vs QBB |
| QW4G (our card) | ggml-org Q8_0, M, .194 | 36 | 70 / 2 | 94 | ~33 | -- | -- |

Paired differences are all within noise: QBB - QBM hard 0.00 (2/2), invented 0.00 (1/1), easy -0.025 (0/1); QBT3 - QBB hard
0.00 (3/3), invented +0.03 (4/1); QBTS - QBB hard +0.02 (4/2); QBB - QW4G hard +0.01 (3/2), invented +0.02 (4/2).

| prediction | result |
|---|---|
| Q1 B loads and answers (0.85) | **holds:** "Canberra", echo number exact; 20 GB on the two cards, n-gram table on the host, ready in 23 s |
| Q2 KLD(BF16) <= 1.5 x KLD(MUB1) (0.65) | **holds:** 0.0202 vs a limit of 0.0381 |
| Q3 QBB vs QBM: grades >= QBMR - 5 (= 235) and hard within 0.05 (0.65) | **fails narrowly:** 233 same grades (hard right equal) |
| Q4 KLD BT8 < BT4 < BT3 (0.7) | **holds:** 0.0187 < 0.0327 < 0.0385 |
| Q5 QBT3 vs QBB hard and invented within 0.05 (0.7) | **holds:** 0.00 and +0.03 |
| Q6 KLD(BVC) <= 1.5 x KLD(MUB1) (0.6) | **holds:** 0.0194 |
| Q7 QBB faster than QBM (0.55) | **holds:** 45.9 vs 43.4 tok/s (+6 %) |
| Q8 KLD(BTS) <= 1.5 x KLD(MUB1) (0.55) | **holds:** 0.0194 |
| Q9 QBTS vs QBB grades >= 235 (0.55) | **fails narrowly:** 231 (hard +0.02) |
| Q10 QBTS faster than QBB (0.6) | **holds:** 48.5 vs 45.9 tok/s (+6 %) |

## Reading

1. **buun's Qwen 4 graph is right.** Its KLD against mainline (0.020) sits below mainline's own distance from itself with a
   different batch path (0.025), and every M1 rate matches. Q3 and Q9 fail on a threshold set from a byte-identical
   mainline replay (240/240): any kernel change re-words some greedy answers (62 of 240 identical text) and flips a few grades
   both ways (7 and 9), which is what the KLD floor says to expect. The thresholds were too tight, not the build.
2. **Tensor split works for Qwen 4 in both builds** on 2 cards (2 KV heads), at mainline-level KLD, and buun with it is the
   fastest leg here: 48.5 tok/s median decode on short answers, against 43.4 for mainline with layer split.
3. **KV format matters little on this model.** turbo8 is lossless (KLD below f16's own); turbo4 and turbo3_tcq add 0.012 and
   0.018 KLD and change no M1 rate. Qwen 4 keeps KV in only 10 of 40 layers, about 20 KB per token at f16.
4. **The frozen-VBR server arm did not test the floor.** In llama-server each M1 request resets the cache to VBR's entry tier
   (f16) ("vbr reset ... re-enters at the entry tier"), and with the budget frozen no decode-time degrade happened inside a
   short answer: QBV is text-identical to f16 on all 240. The perplexity leg (BVF) did degrade to the t2 floor, costing 0.071
   KLD. For short chats VBR therefore behaves like f16; what t2 costs in long conversations is not measured here.
5. **The file keeps the model.** Unsloth's UD-IQ4_XS (32 GB) on either engine scores like our ggml-org Q8_0 card (hard 71 vs
   70, invented 96 vs 94) -- unlike Strata's 11.5 GB Compact.

## Deviations

1. **Build flags (buun):** the default build failed downloading a prebuilt web UI (`LLAMA_USE_PREBUILT_UI`, HTTP error), and
   `ggml-cuda/moe-cpu-share.cu` failed under nvcc 12.4 with gcc-13 on gcc's AMX tile header (`__builtin_ia32_ldtilecfg`
   undefined). Built with `-DLLAMA_USE_PREBUILT_UI=OFF -DLLAMA_BUILD_HTML=OFF -DCMAKE_CUDA_FLAGS=-D_AMXTILEINTRIN_H_INCLUDED`;
   no source changed. Mainline built as registered.
2. **KV names:** `-ctk t8/t4/t3` are rejected ("Unsupported cache type"; the short names belong to `--vbr-floor`). The turbo
   legs and QBT3 ran with `turbo8`, `turbo4` and `turbo3_tcq` (buun's alias table maps t3 to turbo3_tcq). The chain was stopped
   once to fix this and restarted twice (one start aborted on its own guard because the daily server had not yet exited);
   finished legs were kept, QBMR resumed.
3. **KLD reference** is mainline on the GPUs, not a CPU run (stated in the prereg).

## Limits

One host and file, thinking off only, short English factual questions, one run per arm, MTP not tested, the VBR floor not
exercised in server mode, long-context behaviour not measured.
