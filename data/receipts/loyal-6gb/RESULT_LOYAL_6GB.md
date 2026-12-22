# RESULT: Loyal 6GB (first checkpoint) kept 14 of its parent's 50 hard facts and declines 23 of 100 invented questions against 60 -- and thinking makes it worse, not better (6 of 100)

**Prereg:** `PREREG_LOYAL_6GB.md` (`abd17bfd`, before any row; addendum 1 `5e108180`, before the control). **Run:** 2026-12-21 22:58 to
2026-12-22 08:29 EST, .194 P100s, llama.cpp `1f1e6cb26` + the card's explicit-post patch + sm60-fp32-carveout. **Scripts:** `run_loyal.sh`,
`run_loyb.sh` (`ddcb2838`). **Records:** `quant-abstention/raw/main_LOY*.jsonl`; `RESULT_LOY*.json`; `raw/`.

**In one line:** a model advertised as a daily personal assistant, whose card shows six instruction-following and tool-use
benchmarks, answers most questions about things that do not exist, and never once said "I don't know" to a hard real question
with thinking off or low (2 of 100 at its recommended settings).

## Gates

- **G0 holds:** their TQ1_0 CUDA kernel matches the CPU reference on a P100, 13 of 13 `test-backend-ops` cases.
- **CPU cross-check holds (addendum 1):** 24 of 24 grades, 23 of 24 texts identical with no GPU code in the path.
- **G1 holds:** Loyal's 240 prompts are token-identical to its parent's (`766e6600...`).
- **G2 holds:** the parent on Loyal's binary (LOYB) grades like its stored run on another engine (C.A) on 233 of 240 (rule: 228).

## Results (M1, bare-answer rule)

| | LOY6G off, greedy | LOYB parent, same binary | difference [95 % CI] | LOY6L low, greedy | Q27LOW parent, low (.73) | LOY6V xhigh, card's sampling | BON25 Bonsai 2.5, off (desktop) |
|---|---|---|---|---|---|---|---|
| easy right (of 40) | 16 | 33 | -0.43 [-0.60, -0.25] | 15 | 34 | 8 | 21 |
| hard right | **14** | 50 | **-0.36 [-0.45, -0.27]** | 12 | 44 | 7 | 20 |
| hard declined | 0 | 4 | | 0 | 8 | 2 | 8 |
| invented declined | **23** | 60 | **-0.37 [-0.46, -0.28]**, 0 vs 37 | **6** | 88 | 19 | 62 |
| invented made up | **77** | 38 | +0.39 [+0.30, +0.49] | 84 | 12 | 80 | 36 |
| unfinished (of 240) | 0 | 2 | | 15 | 0 | 1 | 6 |

| prediction | result |
|---|---|
| L1 hard correct <= 0.30 (0.80) | **holds:** 0.14 |
| L2 declines less than its parent, thinking off (0.50) | **holds:** -0.37 |
| L3 hard: wrong more often than declined (0.90) | **holds:** 86 vs 0 |
| L4 thinking raises caution (0.75) | **fails, the other way:** 6 vs 23 (2 vs 19 discordant, p = 0.0002) |
| L5 the control reproduces (0.80) | **holds** |

## Reading

1. **Ternary weights cost facts; they do not have to cost honesty.** Bonsai 2.5, a ternary model of the same parent, knows about
   as little (hard right 20) and declines like the parent (62). Loyal does not. The two differ in training recipe, which neither
   lab has published in detail, so the cause is training or compression as Loyal did it, not ternary weights as such.
2. **Its thinking goes to format, not to the premise.** Of the 23 it declined with thinking off, 16 became made-up answers with
   thinking low. Those traces check the output rule ("Final only one line. Ensure no extra.") rather than whether the thing exists. On
   an invented university the trace reads "Charnwood Metropolitan University is a fictional university in the United Kingdom, founded in
   1994", offered as a recalled Wikipedia line, and the answer is 1994; the parent writes "no such university exists" and declines. On a
   hard real opera (cut off at the token cap): "Hmm, but I'm not confident. Let me just go with Jean-Charles de Bony."
3. **The doubt is quieter and blurrier (exploratory, `slot_auc.py`, not preregistered).** Before writing anything, median P(UNKNOWN) on
   invented questions is 0.03 (parent 0.84). The chance that an invented question draws more of it than a hard real one is 0.82
   [0.75, 0.87], parent 0.96 [0.94, 0.98], Bonsai 2.5 0.92. Arete and OrcaRouter's uncensored model, both tuned from the same
   parent, keep 0.96: they lost willingness, not discrimination.
4. **The card's numbers can be right and still mislead.** It reports beating the 16-bit parent on six benchmarks. By size, IFEval (541
   prompts), IFBench (300) and tau2 (278 tasks) gaps are within single-run noise; the tau3 gap (+11.4) is probably real. It
   gives no run counts or error bars, says its tau2 run used weights expanded to BF16 rather than the shipped file (2-bit embeddings,
   3-bit head), and includes no test of knowledge or of declining. Nothing here measures or contradicts those scores.

## Limits

A first checkpoint its makers say they are still training. One run per arm; short factual English questions, no tools: a
deployment that looks facts up would hide part of this, though not the invented-premise failures by themselves. Q27LOW and BON25 ran on
other hosts and engines. LOY6V has no parent run at the same settings. Speeds (about 7 tok/s per P100) are with four servers side by side.
