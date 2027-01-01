# Qwen 4 without the right lookup entries: it still speaks fluently, loses most of its facts, and often says they were never real

2027-01-01. Rules: `PREREG_TABLE_OFF.md` (`a1567309`, addenda `916e2796`, `6a7d64a9`) and `gentle/PREREG_GENTLE.md` (`ec5e2568`).
Qwen4-35B-A3B (UD-IQ4_XS, two P100s) adds a push from a 20.5-billion-parameter table of two- and three-token combinations at layer 2.
We replaced that push in four ways and asked the 240 M1 questions (thinking off, temperature 0, the prompt allows UNKNOWN).

| what each word gets | easy facts /40 | hard facts /100 | UNKNOWN on hard | invented declined /100 | unfinished /240 | right when it answers |
|---|---|---|---|---|---|---|
| T1: the real push | 34 | 71 | 2 | 98 | 0 | 105 of 139 |
| T0: nothing | 0 | 0 | 11 | 17 | 194 | - |
| TA: the same average push for every word | 9 | 6 | 80 | 94 | 0 | 15 of 43 |
| TN: that push, stretched to normal length | 8 | 11 | 58 | 90 | 1 | 19 of 71 |
| **TW: real pushes from the wrong rows** | **21** | **14** | **52** | 90 | 1 | 35 of 90 |

T1 repeats the daily's earlier run (Q4DB) in every count. TC, the gentle engine with the real push, repeats T1's five plain answers exactly.

## What it says
1. **Removing the push entirely breaks the model.** Word salad and loops; code 24 of 164 against 150 (raw scores; 126 problems lost, none gained). By the
   rules that says it leans on the table, and nothing about what the table holds.
2. **Any normal-looking push is enough to speak.** TA, TN and TW answer all five plain requests sensibly (greeting, three sentences, a sum, a repeat, a
   small puzzle) and finish their answers. That is fluency on simple requests, not proof that nothing else suffered: some longer answers go in circles.
3. **Recall depends on the right entry.** TW changes only which row is read: hard facts 71 -> 14 (-57 points [-66, -47]), easy 34 -> 21 (-32 [-50, -15]).
   TA also removes all difference between words and loses more (easy 9 against TW's 21, p = 0.004; hard 6 against 14, p = 0.04; not planned, so a hint).
4. **It declines most of what it lost, often by insisting the thing isn't real.** Of the 65 hard facts TA lost, 58 came back as UNKNOWN and 6 as a wrong
   answer. All 100 of TA's declines on real questions were read by eye: about 37 state flatly that the thing does not exist or the question is false, 47 say
   they never heard of it or can't confirm it, 16 are a bare UNKNOWN. World-famous books and large universities are among the "invented" ones. With the real
   push that happened in 0 of 3.
5. **When it does answer, it is usually wrong:** right in 15 of 43 (TA), 19 of 71 (TN) and 35 of 90 (TW), against 105 of 139 with the real push.
   So this is not a model that knows what it lost. TA's 94 of 100 on invented items comes with 100 of 140 real ones declined too.

## What it does not say
- **Whether the facts sit in the table or only the way to them.** Both fit. Next step, as planned in the first file: ask the lost facts again as multiple
  choice. What comes back was still in the layers.
- Whether harder skills survive. The five plain requests are easy; code was only measured with nothing at all (T0).
- One model, one quantization, one average (24,576 tokens of encyclopedia text).

## Bets
- *Breaks entirely* (T0): **Mark** had it at one in two, Claude at one in three. It broke. Their numbers for hard facts (55, 50) were conditional on it not breaking.
- *TA talks again:* **Mark and Claude yes** (0.60). Right. After checking random table rows Claude would have said 0.40: wrong.
- Gemini: *if* the average is small, TA is almost the same as off. Not tested: the average random *row* is small (13-15 % of a normal one), but the average
  push over ordinary text turned out to be **74 %** of a normal push. Gemini also said a wrong or stretched push still works: right; Claude gave those 0.45 and 0.35.
- Claude: any version that talks gets at most 45 hard facts (0.70). Right.
- First file's predictions on T0: T-a (not broken) failed. T-b (hard at most 45) and T-d (invented declined below 90) came out, T-c (code loses at most 10) failed
  by far (126), T-e (more than half of the lost facts return as a wrong answer) failed: they return as unfinished text. With a broken model none of these tells much.

## Next to what was known
DeepSeek switched its own table off (arXiv 2601.07372, section 6.3) and kept 29-44 % on fact tests and most reading ability. Here 0 to 20 % of the hard facts
T1 knew survive, and a plain switch-off ruins Qwen's model. That section does not report whether the model notices what it lost.

Data: `state.log`, `raw/`, `gentle/state.log`, `gentle/raw/`, `../quant-abstention/raw/main_T1.jsonl`, `main_T0`, `main_TA`, `main_TN`, `main_TW`. Grades by the M1 grader; the
plain answers of every arm, all 100 of TA's declined real questions, and samples of the declined, wrong and right ones of TN and TW were read by eye
(one of TW's "wrong" answers is a spelling variant; the frozen grader was left alone).
