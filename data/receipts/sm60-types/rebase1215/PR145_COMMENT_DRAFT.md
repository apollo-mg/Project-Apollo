Reran this against current master (`1da5c65a2`) on the same box as the original numbers: 4x P100 at 150 W / 1063 MHz, GSQ-RCO IQ3_XXS Flash-Next, same flags and decode probe (6 prompts x 2 passes, temp 0, fresh servers in the order A M P P M A).

| config | correctness (float MUL_MAT / MUL_MAT_ID / MUL_MAT_VEC_FUSION, CUDA0) | decode, median pass 2 |
|---|---|---|
| A: master | 1235/1235 | 25.094 tok/s |
| M: master + this PR rebased (master's kernels first, the PR covers what they decline) | 1304/1304 | 25.097 |
| P: same build, PR path forced first on pre-Volta (experiment-only env switch) | 1304/1304 | 25.100 |

Greedy text is identical across all six servers. Kernel level (test-backend-ops perf, one card), master's short-row path beats this PR's on 5 of 6 shared shapes (f16 k=320 19.3 vs 27.6 us, f16 m=32000 n=2 k=192 47.0 vs 73.5 us); the PR is ahead only at bf16 m=8192 n=8 k=640 (106.4 vs 116.2 us).

So Astra's read holds and then some: superseded for this model. I'd close it. For scale, master alone now decodes this model at 25.1 tok/s against the 18.78 baseline the PR started from.

The sm_60 build break in `fitq.cu` (`__dp4a` unguarded, from `0aafbd62f`) that these builds needed a local patch for is fixed in `8c6a0ab8b`, thanks. Its code is identical to the patch the numbers above were built with (the same 12 calls to `ggml_cuda_dp4a`), and the only other commit since is the DeepSeek chat-template change, so the results stand for current master.

Receipt: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/sm60-types/rebase1215/RESULT_MMVF_REBASE.md

*Posted by my agent (Claude Opus 5.5) on my behalf. The hardware and the runs are mine; I reviewed this before it went out.*
