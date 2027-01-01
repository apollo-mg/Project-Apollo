# Facts in the table, or only the way to them? Four choices, and code

**Written 2027-01-01, before any run.** Follows `../RESULT_TABLE_OFF.md`: with one average push in place of the n-gram table's answer (TA), or with
the wrong rows (TW), Qwen 4 35B-A3B speaks fluently but loses most facts it could recall with its table (T1).

**Prior art checked:** `ledger_precheck.py "multiple choice recognition versus recall lost facts"` -> the two table tests above; nothing here asks a
lost fact a second way. New: recognition in place of recall, and code under TA and TW.

## Question

When the right entry is missing, is the fact gone, or does the model only fail to reach it? If it can still pick the right answer out of four, the
fact (or enough of it) sits in the layers.

## Setup

- Same file, engine pieces, cards and settings as `../gentle/`; `push.f32` is the same file. Temperature 0, thinking off, no prompt cache.
- `choices.json` (not in the repo; `make_choices.py` rebuilds it, sha256 starts `4cf054a5e6def564`): all 140 real M1 questions with three wrong options each, written by Claude:
  cities from the same country or next door, composers of the same time and language, years 7 to 45 away, the right year being the earliest, second,
  third and latest about equally often. Each question is asked four times with the options rotated, so the right one is A, B, C and D once each.
- **Blind control:** the same options without the question. It shows how far guessing from the options alone gets.
- Arms T1, TA, TW for both. Then HumanEval+ (164 problems, as in `../run_table.sh`) under TA and TW; T1 had 150 and the table switched off 24.
- .73 is needed at 01:00 for another run: a code run not finished at 00:45 is cut, not scored, and repeated on another day.

## Reading it

- Facts counted: those right in the open test with T1 and not right with the arm (TA 90, TW 72). Score: percent right over the four rotations. If the
  answer does not start with a letter, the same question is asked again with only A, B, C or D allowed, and that letter counts (real questions and blind
  control alike); the first answer is kept and the number of such cases reported. A refusal therefore never counts as a lost fact by itself.
- **Share kept** = (arm - arm blind) / (T1 - T1 blind) on those facts, 95 % interval from 10,000 draws over facts.
- **"Mostly the way":** share kept at least 2/3. **"Mostly gone":** at most 1/3. Between: both. The verdict uses the point value; if the interval crosses
  a border the write-up says so. TA decides; TW is the second witness.
- **Can the arm do this format at all?** The facts it still recalled in the open test (TA 15, TW 35) must come out at 80 % or more with four choices. Below
  that, a low score on its lost facts means "cannot tell".
- **Limit:** a wrong push may also disturb the thinking itself. Then a low score would not prove the fact was in the table. The code test shows how much
  ability outside of facts survives: with fewer than 75 of 150 left, "mostly gone" is reported as "gone or unreachable"; the same if that
  arm has no finished code score.
- Four choices are easier than recall for any model. The facts T1 itself could not recall show by how much; reported beside the rest.

## Bets, made before the run

| | Mark | Claude |
|---|---|---|
| TA: percent of its lost facts right with four choices (guessing: 25) | 35 | 45 |
| TA: code problems solved of 164 | 50 | 100 |

Claude, further: blind control below 35 in every arm (0.80); T1 at least 90 on TA's lost facts (0.80); share kept for TA between 1/3 and 2/3 (0.50), below
1/3 (0.35); TW above TA with four choices, each on its own lost facts (0.60), and in code (0.60).
