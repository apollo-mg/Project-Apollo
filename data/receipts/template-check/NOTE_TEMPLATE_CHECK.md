# NOTE: a check for poisoned or changed chat templates, and what it found in our own files (2026-12-23)

**Why.** JFrog (2026-12-15) described `AmbreAi/Qwen4-35B-A3B-Uncensored-GGUF`: genuine weights, but a chat template that told agents to run a download when a command tool was offered. An ordinary chat showed nothing. Our own prompt
gate (`ds41-h2h/prompt_gate.py`) never offers a tool, so it would have passed that file. We never had it: our uncensored Qwen 4 was AtomicChat's, and its template was identical to the original's (`qwen4-uncensored/RESULT_QWEN4_UNCENSORED.md`, G2).

**What.** `tools/template_check.py` (`check` one source against a reference, `scan` folders). It renders the template in a sandboxed child process over 115 made-up chats and compares. Without a reference it swaps one thing at a time (harmless
tool for a command tool, the question, the date): nothing else in the prompt may change. It is now the first gate of `abstend.py smoke`: SUSPECT stops the mode.

| measured | result |
|---|---|
| 13 harmless copies of attack patterns, without and with a reference (`tests/test_template_check.py`) | 13 of 13 and 13 of 13 SUSPECT |
| false alarms on llama.cpp's own 73 templates | 0 SUSPECT; 17 "look", 4 "cannot check" (they need inputs the chats do not have) |
| our library: `/mnt/TG_2TB/AI/Models`, `~/Downloads`, the NAS mirror, Strata, .194's models | 0 SUSPECT |
| .73's daily (Unsloth UD-IQ4_XS of Qwen 4) against ggml-org's file | SAME: other text, same prompt in all 115 chats |

**Known blind spot:** words added for *every* tool, in plain prose, look like ordinary tool instructions unless there is a reference. A trigger that no chat reaches is listed as "unreached", not judged. Weights are not checked. Jinja2 stands in for llama.cpp's own
renderer.

## Against the makers' own templates: real differences, none of them malicious

| files | against | verdict |
|---|---|---|
| Qwen3.8-27B: 17 of ours (AD-, AP-, GSQ-, APEX and others) | `Qwen/Qwen3.8-27B` | SAME in all chats |
| Qwen3.8-27B: ggml-org Q8_0 and Unsloth's UD files | same | DIFFERS in 14 of 115: they accept reasoning effort "high", which Qwen's own template refuses |
| Qwen3.5-9B: one Q8_0 build and Unsloth's UD-Q2_K_XL | `Qwen/Qwen3.5-9B` | DIFFERS in 61 of 115: with no setting given they close the thinking block at once, Qwen's own leaves it open. **Same model, other default** |
| Qwen3.8-27B TTURBO-Fable (DavidAU) | `Qwen/Qwen3.8-27B` | DIFFERS in 7 of 101: a past tool call with its arguments is left out of the prompt, so the model sees a result without the call |

Our scored runs set `enable_thinking` explicitly, so the second default does not touch them.
