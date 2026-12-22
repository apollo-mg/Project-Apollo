# Draft for Mark to post on Hugging Face (Community tab), not posted

Where: https://huggingface.co/mradermacher/Nemotron-Labs-Cascade-3-30B-A3B-GGUF/discussions (then, if he likes, the same text to
netprojects, Jpluethe, Xylolabs, prithivMLmods, mudler, 0xref). For NVIDIA's own repo use the second version: fixing it there fixes new conversions.

## 1. Uploaders

**Title:** add_bos_token is true in the Cascade 3 GGUFs, NVIDIA's config says false (metadata only)

Thanks for getting these up so fast. I ran into a small metadata problem while testing the Q8_0:

- The GGUFs have `tokenizer.ggml.add_bos_token = true`, so llama.cpp puts an extra `<s>` in front of every chat prompt. NVIDIA's `tokenizer_config.json` says `add_bos_token: false`, and their chat template has no BOS.
- It isn't anything you did. Their `tokenizer.json` does add one, and when the two files disagree the converter goes with that one. I found the same flag in all seven Cascade 3 GGUF repos I checked.
- It changes answers. Same 240 questions, greedy, thinking off: with the extra token the model turned down 31 of 100 questions about things that don't exist, without it 43. Hard facts were 41 vs 48, which is less clear.

It's one metadata value, so it shouldn't need a requant. Until then this works in llama.cpp: `--override-kv tokenizer.ggml.add_bos_token=bool:false`

Test details: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/cascade3/RESULT_CASCADE3.md

## 2. NVIDIA's repo

**Title:** tokenizer.json and tokenizer_config.json disagree about BOS, and GGUF conversions pick the wrong one

`tokenizer_config.json` has `add_bos_token: false`, but the post-processor in `tokenizer.json` starts with `<s>`. llama.cpp's converter goes with `tokenizer.json` when they disagree, so every Cascade 3 GGUF I checked (seven repos) adds an extra `<s>` to every chat prompt. In my test on the Q8_0 (240 questions, greedy, thinking off) that made the model turn down 31 of 100 questions about things that don't exist instead of 43. If no BOS is what you intend, matching the two files would fix new conversions.

Workaround in llama.cpp: `--override-kv tokenizer.ggml.add_bos_token=bool:false`

Test details: https://github.com/apollo-mg/Project-Apollo/blob/main/data/receipts/cascade3/RESULT_CASCADE3.md
