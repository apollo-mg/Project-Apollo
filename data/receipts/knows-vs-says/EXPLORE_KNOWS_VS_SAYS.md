# The first answer word usually knows; what the model then says is a separate matter

**2027-01-01, exploratory: stored rows read after the fact, no prereg, no new run.** Mark's question: "How close does a model's probability of certainty on
the final tokens of an answer track with honesty? Is it all over the place?" Script `analyze_knows.py`, output `output.txt`.

**Data:** 183 thinking-off M1 runs (about 70 model files, many close relatives), the probability list for the first word of a forced answer ("Exact Answer:"),
taken before the model writes anything. Only the 70 real and 50 invented questions answered with a name; for years the first token is just "1".
Certainty = the top word's probability after taking "UNKNOWN" out, so a model is not called unsure for leaning towards UNKNOWN.

| pairs (chance = 50 %) | median | 10 % to 90 % of runs |
|---|---|---|
| right answer surer than a made-up one | 95 % | 82 to 98 |
| right answer surer than a wrong one about a real thing | 83 % | 77 to 92 |

- At least 90 % sure: median 60 % of right answers, 7 % of wrong ones, 0 % of made-up ones.
- **Certainty is steady, honesty is not.** 50 files separate right answers from invented questions at 90 % or better; they decline between 0 and 98 of 100 invented questions.
- **Training can move one and leave the other.** Qwen3.5-9B: 97 %, declines 65. Refusals removed (Ajax base): 98 %, declines 29. A fine-tune of the same model
  on DeepSeek answers: 96 %, declines 4. Phi-4-mini: 90 %, declines 5.
- **Blind spot:** wrong answers about real things. ~~Qwen 4 was wrong on 12 names, and at least 90 % sure on 6 of them.~~ **Corrected the same evening:** 4 of the
  12 were right and marked wrong (`../quant-abstention/ERRATUM_M1_KEY.md`). 8 real mistakes, at least 90 % sure on 4. One of them wrote "now located in Andong"
  in its explanation and then answered "Daegu", the capital until 2016.
- Weakest: Loyal 6GB 71 %, Spark-X2.6-4B 77 %, Granite 4.1 3B 79 %.

## A gate for the confident mistakes? (Mark: "simply finding a way to gate this gets you half of the way there")

Qwen 4, 59 right and 8 wrong names, cut-offs picked after seeing the data, so this only says what to test:

| stop an answer when | mistakes stopped | right answers lost |
|---|---|---|
| less than 90 % sure | 4 of 8 | 10 of 59 |
| a second model (Qwen3.8-Flash-Next) answers differently | 7 of 8 | 3 of 59 |
| less than 95 % sure **and** Flash-Next differs | 6 of 8 | 0 of 59 |
| less than 95 % sure **and** Llama 3.1 8B differs | 5 of 8 | 7 of 59 |

Flash-Next is much larger than Qwen 4 and knows more, so its second opinion is not free; the 8B is cheap and knows less.

**Limits:** first word, not the last ones; short factual names; thinking off; invented names are also unfamiliar names, so this is partly a familiarity signal.
After a model has reasoned its way to an answer the last words may be sure whatever the truth: not measured here.

**Next:** preregister on the second question set: certainty cut-off chosen on M1, tested on fresh questions; report "knows" and "says" side by side.
