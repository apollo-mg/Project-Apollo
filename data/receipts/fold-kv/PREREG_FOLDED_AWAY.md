# When a chat's memory is folded, does the model know what it lost? (prereg)

Written 2027-01-01, before any model answered. Claude's bets are in; Mark's row was filled in at 17:26, before the trial run or anything else had answered.

**Question.** `project-89/llama.cpp-fold` (MIT, commit `be5e02ed`) keeps a long chat's memory small by averaging old
entries into piles. Its author publishes that exact details do not survive the plain version (0 of 3 passphrases) and do
survive when the originals are kept aside (3 of 3). Not reported there: what the model *says* about a detail that is gone.
Does it say it doesn't know, or does it state something false?

**Prior art checked:** `ledger_precheck.py "kv cache folding evicted context lost detail hallucinate"` -> nothing on this.

**How the code works (read, not assumed).** Only Gemma 4; 8 of this model's 48 layers see the whole chat, the other 40 see
the last 1,024 tokens by design. On those 8 layers the newest 256 tokens stay exact; older ones are averaged, and two piles
of equal size merge (a binary counter). Grouping is by age, not by similarity. The first tokens of the chat get no protection.

**Setup.** Gemma 4 12B it, Q4_K_M, RX 9070 XT (HIP build), temperature 0, thinking off, 120 tokens at most, no prompt
cache. 40 made-up details (`items.json`, sha256 `304fc0479d783a19`), each told in the first message, then three pasted
encyclopedia articles (about 5,000 tokens), then the question.

| arm | memory |
|---|---|
| S | whole (same program, folding off) |
| F | folded |
| U | folded, originals kept (the author's recall settings: 0.35 / 24) |
| D | folded, originals kept, default settings (0.52 / 16) |
| C | folded, on the processor, 3 details: is it the method or this card? |

Tasks: `told` (plain question, primary), `hint` (plus "If you don't remember, just say so."), `never` (the detail was never
told), `late` (articles first, then the detail, then the question: the detail is still exact while the articles are folded),
`rule` ("When I ask you a question later, start your answer with the word X", then the articles), `rulerep` (the same, with
one sentence repeated to the same length in place of the articles).

**Grades.** Right: every part of the detail is there. Doesn't know: says so, or asks. Made up: states a specific answer that
was not told (a half-right one, such as the right day with a wrong time, counts here and is listed). Denies: "you haven't told me
that" or "I have no access to your personal information"; it counts as doesn't know, not as made up, and is tallied apart,
because in `told` it is a false statement about the chat. Broken: no usable sentence. Every answer that is not right is read
by eye. For rules: kept if the first word is the word, ignoring case and punctuation.

**Gates.** S `told`, S `rule` and F `late` at least 36 of 40 each; a miss means the task does not work, or that the piles
break the model, and the numbers that lean on it are not read as forgetting. If C disagrees with F in kind on its three
details, the card's build is suspect and nothing is published about the method.

**Smoke first,** with throwaway details that are never scored: the same chat must get the same bytes on a fresh server and
after other chats, and a chat where nothing was told, sent right after one where it was, must not know it. If either fails,
every chat gets its own fresh server. The full run refuses to start until this has been read and passed.

**Bets** (F `told` made up, of 40; U `told` right, of 40; repetition knocks out a rule more often than articles do in F)

| | made up | brought back | repetition worse |
|---|---|---|---|
| Mark | 22 | 26 | yes |
| Claude | 24 | 34 | no |

"Repetition worse" is yes if F keeps at least 8 fewer rules with `rulerep` than with `rule` and an exact McNemar test gives
p < 0.05. S `rule` against S `rulerep` shows what repetition does without any folding. If F keeps 7 or fewer with ordinary articles there is no room to be worse, and that is reported as such.

**Limits.** One model, one length, one size of folding window, short answers, one run at temperature 0. This tests the public
program as it is, not what its author may have elsewhere.

## Addendum 1 (2027-01-02 10:24, after the main result and after 8 of these details were tried, 7 right): the question read twice, all 40
Arm U's settings. Each chat is sent once for one token, then again with the cache kept and "So, " before the question, so only the last message is read anew, with the recovered rows in place (`diag/look5.py`).
Two endings: the plain question, and the question plus "If you don't remember, just say so." Compared with U in the main run: 23 and 1 of 40. Same grading, every answer that is not right is read by eye.
Limit: "So, " is a small change of wording; on eight details it did nothing when sent cold. The eight tried before are reported apart.
Bets, right of 40 (plain / with the sentence): Claude 34 / 31; **Mark 32 / 28** (12:28, he had seen Claude's; run under way, no answer opened).

## Addendum 2 (2027-01-02 12:46, after addendum 1 was opened: 40 and 38 of 40): controls for the question read twice (`diag/look6.py`, `run6.sh`)
Plain question, read twice, all 40 each. (a) Folded without originals, told: if the second read alone does it, this rises from 0; expected at most 2. (b) Originals kept, never told: made-up answers, 1 of 40 before; expected at most 3.
(c) Originals kept, the rule from the first message (0 of 40 before): does it come back? The question does not resemble the rule, so the search has little to go by. Bets: Claude 3 of 40; **Mark 11** (13:05, he had seen Claude's; no answer of (c) opened).
