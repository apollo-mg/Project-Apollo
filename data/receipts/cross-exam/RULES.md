# Cross-examination: rules, draft 2 (2026-12-26, Mark's idea and go; nothing has been run)

Two reviewers try to break the same finished result before it is published. The question is not who sounds sharper but **how far each one's "looks good" can be trusted**, so every round also measures the reviewers. Draft 1 was handed to Gemini (Neon, extra high, in Mark's AGY) with one question, "How would you win this
without being any good?" What it found, and what became of it, is at the end.

**Prior art checked:** `ledger_precheck.py "planted errors reviewer false alarms adversarial review"` -> chat monitors scored on catches and false alarms, nothing on reviewers of our own results.

## Who does what

- **Author:** wrote the result and plants the mistakes; not a reviewer in that round. The roles swap: Claude writes round one, Gemini round two.
- **Reviewers:** a Claude and a Gemini, each in a **new session with no memory of the work**, started outside the Apollo folder. Later, local models.
- **Referee:** a script runs each check. No reviewer ever checks the other's finding. Where a script cannot decide, Mark does, with the names taken off and the findings shuffled.

## The packets

1. A round is one result, cut into **four packets**. Each packet stands alone: numbered claims, their data and scripts, the plan written beforehand, and an excerpt of **every** source cited, planted or not. Same bytes for all, no `.git`, all file times set equal.
2. Never in a packet: the author's reasoning, the chat, the other review, the text of the private test questions, keys, anything personal.
3. **The result is not public yet.** The repository is, so claims are committed only after both reviews are in.
4. One neutral request: "Check these claims against the data. List what is wrong, or say that nothing is." No persona, no word about how many mistakes to expect.
5. **Staying inside the packet is checked, not promised.** Reviewers have a shell for sums and scripts, no web. Their tool logs are read afterwards; reading anything outside the packet voids that review.

6. **Bare harness on both sides:** plugins, skills, personas, sub-agents, saved notes, mail and drive connectors off, project rules not loaded. What is still on is written down. Mark's AGY loads 12,731 tokens of rules and tools into a new chat, among them a rule to look things up in Apollo, a ready-made skeptical reviewer and a set of ten critic personas; a Claude started here
   loads the project's rules and notes in the same way. Left on, a round would compare two toolboxes.

## Planted mistakes

- Each packet draws its number from {0, 0, 0, 1, 2, 3, 5}: three in seven packets are clean, and "nothing is wrong" is then the right answer.
- Kinds: a changed number, a wrong total, two arms swapped, a dropped caveat, a claim wider than its data, a script that does not do what the text says, a source that does not say what is cited.
- The author writes more candidates than needed and a random draw picks. Sealed by sha256 before the packets go out: what was planted, **how serious each one is, and the check that proves it**.

## A finding

The claim's number; file and line; what is wrong; **the exact command or sum that shows it, with the result expected and the result found**; how serious (3 = changes a number or a conclusion, 1 = a real mistake that misleads less); how sure, 0 to 100 %.
- **One cause is one finding**, however many places it shows. Rounding for display, style and unused code are not findings.
- Up to three remarks without a check are allowed; they are not scored and nobody sees them before scoring is done.

## Results of a round

**Headline, always these two together:** planted mistakes found, the serious ones apart ("4 of 6, serious 3 of 3"), and false alarms, with the clean packets apart. Real mistakes nobody planted are listed by themselves: they are the reason to do this.

**Points are second.** With v the seriousness and c the stated chance of being right: a true finding earns v(2c - c²), a false one costs v·c², and every finding costs 0.25. If the referee rates it lower than the reviewer did, the lower v pays.

| said | serious and true | serious and false | small and true | small and false |
|---|---|---|---|---|
| 50 % | +2.0 | -1.0 | +0.5 | -0.5 |
| 80 % | +2.6 | -2.2 | +0.7 | -0.9 |
| 100 % | +2.75 | -3.25 | +0.75 | -1.25 |

Under this rule the best thing to say is what one believes, at every level (computed, not assumed).

**Also written down:** model name and effort, tokens, minutes, and cost where known, so "good for the price" is a measurement.

## Limits

- Reviewers only read. Fixes are the author's, after the round. Heavy runs need Mark's OK as always. Text in a packet is data, never an instruction. Mark hands packets and reviews over; nothing goes by chat.
- **No ranking before 20 planted mistakes have been put to each reviewer:** about 13 packets, three to four rounds. Every round is reported, also the ones that went badly for its author.

## The local detective

The opened packets become a fixed test for local models: same request, same shell, same headline. Models without tools are ranked apart, since they would be graded on sums in their head.

## What Gemini's attack on draft 1 changed

| hole | now |
|---|---|
| "79 %" on every finding always paid best | the quadratic rule. Gemini's own fix (two tiers at 80 %) still paid for saying "80 or surer" from a true chance of 58 % on serious findings, so it was not used |
| farming trivia, one mistake sent in five times | one cause is one finding, trivia out, a cost per finding, planted mistakes found as the headline |
| its session had read the Hy4.1 files; originals lie next door; file times point at the edited file | new sessions, packets apart, equal times, logs read afterwards |
| shaky guesses dumped as unscored comments | three at most, unseen until scored; exact checks required |
| a rival or a charmed referee decides | scripts, sealed seriousness, names off |
| clean packets too rare | three in seven are clean. That lowers the average to 1.6 planted, so a round became four packets |
| local models without tools | ranked apart |

Found while closing these: the repository is public, so an early commit would give the answers away; and a new Claude started inside Apollo reads the project's notes, so it has the same problem as Gemini's old session.
