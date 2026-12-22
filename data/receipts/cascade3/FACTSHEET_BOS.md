# Fact sheet: Cascade 3 GGUFs add a BOS token the model's own chat path does not (for Mark; not a post)

- **What:** `tokenizer.ggml.add_bos_token = true` in all seven Cascade 3 GGUF repos checked on 2026-12-22 (mradermacher, netprojects,
  Jpluethe, Xylolabs, prithivMLmods, mudler, 0xref). llama.cpp then puts `<s>` in front of every chat prompt.
- **NVIDIA's settings disagree with each other:** `tokenizer_config.json` has `add_bos_token: false`; `tokenizer.json`'s post-processor template
  starts with `<s>`. The chat template contains no BOS. Hugging Face's documentation for chat templates says to tokenize rendered chats without
  adding special tokens again, so the reference chat path has none (stated from the documentation as I know it; not run here).
- **Why the converter picks true:** `gguf-py/gguf/vocab.py` compares the two and logs "Mismatch between tokenizer_config ... and tokenizer
  post_processor ... - opting for the latter" (read in our `67107ac` checkout). So it is a deliberate choice that is wrong for this model.
  Cascade 2 has the same two files but false in its March GGUFs; why was not traced.
- **Measured effect** (Q8_0, llama.cpp `59b716523`, greedy, thinking off, same system text, 240 questions): invented questions declined 31 with
  the token vs 43 without (-12 points [-20, -4], p = 0.0075); hard facts 41 vs 48; replies missing the requested answer line 161 vs 119.
- **Workaround:** `--override-kv tokenizer.ggml.add_bos_token=bool:false`.
- **Who to tell:** the uploaders (a metadata edit fixes a file without requantizing) or ggml-org (Mark writes; no agent posts there).
