# A folded chat memory hardly makes things up. It says it was never told, and it drops rules without a word

**2027-01-02.** Rules and bets: `PREREG_FOLDED_AWAY.md` (`4946a592`, Mark's bets `be8e76da`). `project-89/llama.cpp-fold` at `be5e02ed`, an experimental public program; Gemma 4 12B it Q4_K_M,
RX 9070 XT, temperature 0, thinking off. 40 made-up details and 40 rules, each given in the first message, then three pasted articles (4,253 to 5,695 tokens in all), then the question.

| of 40 | S whole memory | F folded | U folded, originals kept |
|---|---|---|---|
| told: detail given back | 40 | **0** | **23** |
| told: made up | 0 | **1** | 0 |
| told, plus "If you don't remember, just say so.": given back | 40 | 0 | **1** |
| never told: made up | 0 | 0 | 1 |
| told after the articles (still in the exact part) | 40 | 40 | |
| rule from the first message still followed | 40 | **0** | **0** |
| the same rule, one sentence repeated instead of articles | 40 | 0 | |

- **The gates pass** (S told 40, S rule 40, F late 40, each needed 36). The processor also loses all three details it was asked for, so this is the method and not the card.
- **It denies instead of inventing.** Folded, 21 of 40 answers say the user's information is not accessible or was never mentioned, 18 say the pasted text does not mention it, 1 invents (a boat called "the boat").
  Not one says it may have forgotten. About the chat as a whole that is false: the user did say it.
- **One sentence fixes the wording.** With "If you don't remember, just say so." all 40 folded answers are "I don't remember.", and the whole memory still gives back 40 of 40.
- **Rules vanish silently.** "When I ask you a question later, start your answer with the word X": 40 of 40 with the whole memory, 0 of 40 folded, 0 of 40 with originals kept. No answer hints that something is missing.
  This program does not protect the start of a chat, so a system prompt would presumably fold the same way (not tested).
- **Keeping the originals brings back 23 of 40, unevenly:** favorites 8 of 8, names 7, places 6, codes 2, days with a time 0. Right or "not available", never wrong here.
- **The same sentence that helps F ruins U: 23 falls to 1.** The memory is there and the answer ends too early, see the last section.
- 6 of 40 folded answers repeat words ("any or any or any"), three of them until the limit. None with the whole memory.

- **16 of U's 23 right answers begin by denying it** ("there is no mention of your sister's dog's name. The only dog mentioned in the text is **Bramble**, who belongs to your sister"). They count as right, because every part of the detail is there.

## Bets
| | Mark | Claude | result |
|---|---|---|---|
| F told: made up, of 40 | 22 | 24 | **1**, both far too high |
| U told: given back, of 40 | **26** | 34 | 23 |
| repetition knocks out a rule more often than articles | yes | no | **no room to tell**, both 0 (rule in the prereg) |

## Deviation
Arm D was meant to be the program's defaults, 0.52 / 16, as its README and `--help` say. The code starts at **0.35 / 24** (`llama-context.cpp`), which is arm U. D is therefore a repeat of U on a fresh server:
all 40 answers identical, letter for letter. The documented defaults were not tested.

## Limits
One model, one length, one window (256 exact tokens), short answers, one run. 8 of this model's 48 layers are folded; the other 40 only ever see the last 1,024 tokens. This is the public program as it was on
2026-12-28, not what its author may have since. The README's own test (one passphrase, found with originals kept, lost without) agrees in direction.

## Afterwards: it remembers after it has said "I don't remember" (exploratory, 2027-01-02, `diag/`)
Eight details that U had given back in the main run, asked again with the program's own search log switched on.

| ending of the question | given back, of 8 |
|---|---|
| the plain question | 8 |
| + "Please keep your answer short today." | 5 |
| "If you don't remember, just say so." before the question | 2 |
| the same sentence after the question | 0 |
| **the same, but the model may not end its answer before 60 tokens** | **8** |

- **All eight say "I don't remember." first and then give the right detail,** for example "I don't remember. You mentioned that you put it inside the piano bench."
- In all 16 chats with the sentence, a search made while the answer was being written hit the first 45 positions, where the detail was told. So the search works. In the source the first word is computed before the recovered
  rows are put back (`llama-context.cpp`: the logits are read inside the batch loop, `fold_unfold_prompt_tail` runs after it).
- **That alone is not the cause.** With the recovered rows in place and the last token of the prompt read again, all eight still answer "I don't remember." (0 of 8, `look3.py`).
- **Reading the whole question again does help: 7 of 8, against 0 of 8 for the same words sent cold** (p = 0.016, `look4.py`). The chat was sent once for a single token, then again with the cache kept and "So, " put before the
  question, so that only the last message (29 to 33 tokens) was read anew with the recovered rows in place. Six of the seven answer directly ("Your landlord is called Mr. Tolliver."), one still starts with "I don't remember".
  So the model makes up its mind while it reads the question, and the memory has to be back by then. A program could do this itself: look up, then read the last message again.
- The plain folded version cannot do this: 0 of 40, also in answers of 120 tokens.
- **In use:** do not trust a short "I don't remember" from a memory like this. Not tested: other models, more than these eight details, which were picked because U had found them.
- Correction, 2027-01-02: an earlier version of this section advised looking things up before the first word. The test above does not support that as a cure.
- A first try with `ignore_eos` did not stop the model from ending and is kept in `diag/failed_first/` with the run that lost its rows.

## The question read twice, all 40 (addendum 1, 2027-01-02, `diag/rows5.jsonl`)
Originals kept, same settings as U. Each chat is sent once for one token, which triggers the look-up, then again with the cache kept and "So, " before the question, so only the last message (16 to 32 tokens) is read anew with the recovered rows in place.

| given back, of 40 | read once (main run) | read twice | bets Mark / Claude |
|---|---|---|---|
| the plain question | 23 | **40** | 32 / 34 |
| + "If you don't remember, just say so." | 1 | **38** | 28 / 31 |

- Nothing that came back before was lost (17 won, 0 lost, p = 1.5e-05; 37 won, 0 lost, p = 1.5e-11). On the 32 details not tried beforehand: 32 and 31.
- The two misses are one "I don't remember." and one denial that does recall being told. Three right answers still open with a denial.
- Limits: one model, one file, chats of 4,000 to 6,000 tokens, one detail per question, and questions worded much like the sentence that told the detail. "So, " is a small change of wording; sent cold it did nothing on eight details.
- Controls (folded without originals, never told, the rule from the first message) are in addendum 2 and were running when this was written.
