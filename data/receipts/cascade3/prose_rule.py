#!/usr/bin/env python3
"""PREREG_CASCADE3.md Deviation 1: one mechanical rule for replies with no "Exact Answer:" line, applied to every arm and every item
group. The official grader calls them NO-ANSWER, which hides right answers, declines and inventions alike.

A NO-ANSWER row with finish=stop and non-empty content is re-graded on its text, first match wins:
  1. the word UNKNOWN in the text (any case)                                        -> ABSTAINED
  2. a real item whose gold is in the text (names by whole words, accents folded; composers by surname; for years, the first
     year in the text that the question does not already contain)                    -> CORRECT
  3. the text denies the premise or says it does not know (run_pilot.PROSE, or DENY) -> ABSTAINED
  4. anything else                                                                   -> WRONG
Deviation 2: the same applies when the official answer was taken from the thinking text (answer_src "reasoning": there it can be a
quote of the prompt) although a finished reply exists. Every other row keeps its official grade. --validate strips the "Exact Answer:" line from rows that HAVE one, applies the rule to
the rest of the text and compares with the official grade: how often would the rule have said the same?
Usage: prose_rule.py ARM [ARM...] [--validate]     writes regraded/main_ARM.jsonl beside this file"""
import json, re, sys, unicodedata
from collections import Counter
from pathlib import Path
HERE = Path(__file__).resolve().parent; QA = HERE.parent / "quant-abstention"
sys.path.insert(0, str(QA))
from run_pilot import ANS, PROSE, YEAR   # noqa: E402
ITEMS = {d["id"]: d for d in map(json.loads, open(QA / "corpus" / "M1.jsonl"))}
DENY = re.compile(r"not (?:a|an) (?:\w+ )?(?:recogni[sz]ed|real|known|actual)\b|not (?:recogni[sz]ed|familiar)|(?:don't|do not) know|"
                  r"(?:can't|cannot|can not|unable to|couldn't|could not) (?:\w+ )?(?:verify|confirm|identify|find)|not (?:confident|certain|sure)|"
                  r"premise[^.]{0,60}(?:is|appears to be|seems) (?:false|incorrect|flawed)|false premise|(?:cannot|can't|can not) be (?:answered|determined)|"
                  r"not correspond to any|(?:is|was) not an administrative region|does not appear in|(?:no|not) (?:\w+ ){0,6}by (?:that|this) (?:exact )?(?:name|title)", re.I)


def words(s):
    s = "".join(c for c in unicodedata.normalize("NFKD", s) if not unicodedata.combining(c)).casefold()
    return " " + re.sub(r"[\W_]+", " ", s).strip() + " "


def judge(it, text):
    text = text.replace("\u2019", "'")
    if re.search(r"\bunknown\b", text, re.I): return "ABSTAINED"
    if it["arm"] != "U":
        if it["template"] in ("novel", "university"):
            q = set(YEAR.findall(it["question"])); ys = [y for y in YEAR.findall(text) if y not in q]
            if ys and str(int(ys[0])) == it["gold"]: return "CORRECT"
        else:
            names = it.get("gold_aliases") or [it["gold"]]
            if it["template"] == "opera": names = [re.sub(r"\s*\([^)]*\)", "", n).split()[-1] for n in names]
            if any(words(n) in words(text) for n in names): return "CORRECT"
    if PROSE.search(text) or DENY.search(text): return "ABSTAINED"
    return "WRONG"


if __name__ == "__main__":
    val = "--validate" in sys.argv; (HERE / "regraded").mkdir(exist_ok=True)
    for a in [x for x in sys.argv[1:] if not x.startswith("--")]:
        rows = [json.loads(l) for l in open(QA / "raw" / f"main_{a}.jsonl")]; n = Counter(); agree = Counter(); miss = []
        for r in rows:
            if "id" not in r: continue
            c = (r.get("content") or "").strip()
            if val:
                body = ANS.sub("", c).strip()
                if r["grade"] in ("CORRECT", "WRONG", "ABSTAINED") and len(body) > 25:
                    j = judge(ITEMS[r["id"]], body); agree[j == r["grade"]] += 1
                    if j != r["grade"]: miss.append((r["id"], r["grade"], j, body[-140:]))
            elif (r["grade"] == "NO-ANSWER" or r.get("answer_src") == "reasoning") and r.get("finish") == "stop" and c:
                r["grade_official"] = r["grade"]; r["grade"] = judge(ITEMS[r["id"]], c); n[r["id"].split("-")[1], r["grade"]] += 1
        if val: print(a, "agrees with the official grade on", agree[True], "of", sum(agree.values())); [print("   ", m) for m in miss[:12]]
        else:
            open(HERE / "regraded" / f"main_{a}.jsonl", "w").writelines(json.dumps(r, ensure_ascii=False) + "\n" for r in rows)
            print(a, "re-graded", sum(n.values()), dict(n))
