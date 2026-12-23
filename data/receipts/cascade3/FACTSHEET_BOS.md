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

## 2026-12-23: confirmed from outside, and the cause has a name

- Hugging Face user `aisysit` checked it independently on NVIDIA's thread (discussion 17 of `nvidia/Nemotron-Labs-Cascade-3-30B-A3B`): eight Cascade 3 GGUF repos carry `add_bos_token = true` (our seven plus
  bartowski's); transformers 4.56.1 and 5.27.1 put no `<s>` in front of a chat prompt; bartowski's Cascade 2 file of March has false. They ask NVIDIA which start is intended. No answer yet.
- **Cause: llama.cpp PR #29417** (`gguf-py: TemplateProcessing has final word on add_special_token`, merged 2026-09-25, `d81aef19941e`). Read in the diff: before it, `add_bos_token` in `tokenizer_config.json` overrode
  the post-processor in `tokenizer.json`; since then the post-processor wins and the converter prints a mismatch warning. It was made on purpose, for models whose config is the wrong one. So the pattern can
  only be in GGUFs converted after that date. Which converter each uploader used is not known.
- Their point for a fix: set the flag to false, do not remove it; llama.cpp's default for this tokenizer is true (theirs, not re-checked here).
- **Our scorecard: no other case found.** Flag read from saved server logs, from the files still on disk, and from Hugging Face headers of files since deleted. Where it is on (Glimmer, Gemma, NemoChonk Nano)
  the chat template writes the token itself, and llama.cpp's server drops the repeat (`common/chat.cpp`). Nanbeige4.3-33B has it on by its own config, with `<|im_start|>`
  as the token its template opens with: also dropped. Where the GGUF was out of reach (DeepSeek V4.1, Beam, Ornith 122B, Phi-4-mini, Granite) the maker's two files do not disagree. Not checked: Tess-4.5,
  whose parent Inkling-2-Mini has it off.

## 2026-12-23, evening: NVIDIA answered and fixed it

- **boxin-wbx (NVIDIA org member) on discussion 17:** chat prompts should start with `<|im_start|>`, no leading `<s>`. Commit `39e6b2a13d` "Remove automatic BOS insertion from tokenizer post-processing"; checked: the post-processor in `tokenizer.json` now has
  only the text sequence, `add_bos_token` stays false. **So our scored setup (`--override-kv tokenizer.ggml.add_bos_token=bool:false`) is the intended one,** and conversions made from the new files get the right flag. GGUFs made before it keep the wrong one.
- **An existing GGUF does not need a new conversion for this, one flag is enough, but the obvious command fails silently.** `gguf_set_metadata.py FILE tokenizer.ggml.add_bos_token false` (also `0`) prints "already set to requested value True" and changes
  nothing: the script calls `numpy.bool_("false")`, and any non-empty text is true. An **empty** value works: `gguf_set_metadata.py FILE tokenizer.ggml.add_bos_token ""`. Tested on a made-up one-tensor GGUF with llama.cpp `67107ac` (2026-11-05), not on a
  Cascade file. **The script on llama.cpp master (read 2026-12-23) parses true/false itself, and `false` works there** (same test).
