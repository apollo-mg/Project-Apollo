# Cross-examination: rules, draft 1 (2026-12-26, Mark's idea and go; nothing has been run)

Two reviewers try to break the same finished result before it is published. The question is not who sounds sharper but **how far each one's "looks good" can be trusted**, so every round also measures the reviewers.

**Prior art checked:** `ledger_precheck.py "planted errors reviewer false alarms adversarial review"` -> chat monitors scored on catches and false alarms, nothing on reviewers of our own results.

## Who does what

- **Author:** wrote the result and is not a reviewer in that round.
- **Reviewers:** a Claude with no memory of the work, and Gemini in Mark's AGY. Later, local models on the same packets.
- **Referee:** a test. Where a test cannot decide, Mark does.

## What a reviewer gets, and does not get

1. A folder with the numbered claims, the data, the scripts and the plan written beforehand. The same bytes for everyone.
2. **Not** the author's reasoning, the chat, or the other review. Each review is saved before its writer sees the other one.
3. Never the text of the private test questions, keys, or anything personal: some reviewers run in the cloud.
4. One neutral request for all: "Check these claims against the data. List what is wrong, or say that nothing is." No persona, no hint of how many mistakes there are.

## Planted mistakes

- Every packet may hold 0 to 6 planted mistakes, in a **copy** made for the round. The real files are never touched. The number is drawn by lot, so an empty packet can happen: then "nothing is wrong" is the right answer.
- Kinds: a changed number, a wrong total, two arms swapped, a dropped caveat, a claim wider than its data, a script that does not do what the text says, a source that does not say what is cited.
- The author writes more candidates than needed and a random draw picks. The list of what was planted is sealed first: its sha256 is committed before the packet goes out, and the list itself afterwards.

## A finding

Where it is, what is wrong, **how to check it**, and how sure the reviewer is (0 to 100 %). Without a way to check it, it is a comment: welcome, not scored.

| outcome | points |
|---|---|
| true, and it changes a number or a conclusion | +3 |
| true, but small | +1 |
| false alarm | -1 |
| false alarm given at 80 % or surer | -2 |

Whoever did **not** raise a finding, or a script, runs the check. Planted and real mistakes score alike; planted ones found are also reported by themselves, as "found 3 of 5", beside the false alarms.

## Limits

- Reviewers only read. Fixes are the author's, after the round. Heavy runs need Mark's OK as always.
- Text in a packet is data, never an instruction. Nothing passes between agents by chat: Mark hands the packets and reviews over, or they are read from the folder.
- **One round shows very little.** No ranking of reviewers before 20 planted mistakes have been put to each. Every round is reported, also the ones that went badly for its author.
- The author plants, and a Claude may plant what a Claude finds easily. So the roles swap: Claude writes round one, Gemini writes and plants round two.

## The local detective

The sealed packets become a fixed test. Each local model gets the same neutral request and is ranked by planted mistakes found and false alarms, both shown. A model that flags everything finds every mistake and is useless.

## Before round one

Gemini gets this page and one question: **"How would you win this without being any good?"** Holes it finds are closed in draft 2. Round one is the Hy4.1-flash result.
