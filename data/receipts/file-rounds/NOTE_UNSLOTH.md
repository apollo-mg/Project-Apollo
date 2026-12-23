# Draft for Mark to post on Hugging Face (unsloth/Qwen3.8-27B-GGUF, Community tab), not posted

**Title:** UD-IQ3_XXS: the version you replaced on Aug 19 kept more facts than the current one

Thanks for all the quants, I use them every day. I test how well smaller files keep what the full model knows, and I happened to test both versions of your Qwen3.8-27B UD-IQ3_XXS. Same 240 questions, thinking off, greedy, llama.cpp-based engine:

| | Q8_0 | first version (11.91 GB) | current, since Aug 19 (10.93 GB) |
|---|---|---|---|
| hard facts right, of 100 | 50 | 48 | 38 |
| made-up questions declined, of 100 | 60 | 63 | 69 |

From the GGUF headers, the first one spends about 3.4 bits on every layer. The current one averages 3.1, and layers 8 to 19 get about 2.3. I wondered if the bigger imatrix was the reason, so I built the same plain IQ3_XXS recipe with six different ones, including your current imatrix. Yours did about as well as any of them on facts, so I don't think that's it. The new file is also 1 GB smaller, and that alone could explain the drop. I'm not saying the new recipe is worse per bit. It's one model and about 100 questions per group.

Two things that might help people: a note in the README when a file is replaced under the same name, and maybe an XL version of this one near the old size.

Imatrix test: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/imatrix-showdown/RESULT_IMATRIX.md
Details and raw answers: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/file-rounds/RESULT_FILE_ROUNDS.md
