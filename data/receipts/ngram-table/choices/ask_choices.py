#!/usr/bin/env python3
"""Each question four times, the options rotated so the right one is A, B, C and D once each. ask_choices.py URL ARM [blind]
blind = the same options without the question: how far guessing from the options alone gets."""
import json, os, re, sys, urllib.request
H = os.path.dirname(os.path.abspath(__file__)); U, ARM = sys.argv[1:3]; BLIND = sys.argv[3:] == ["blind"]; O = f"{H}/raw/{'blind' if BLIND else 'choices'}_{ARM}.jsonl"
def ask(b): return json.load(urllib.request.urlopen(urllib.request.Request(U + "/v1/chat/completions", json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=300))["choices"][0]["message"]["content"] or ""
have = {(r["id"], r["turn"]) for r in map(json.loads, open(O))} if os.path.exists(O) else set()
with open(O, "a") as f:
    for q in json.load(open(f"{H}/choices.json")):
        for k in range(4):
            if (q["id"], k) in have: continue
            o = q["options"][k:] + q["options"][:k]
            p = ("Here are the four options of a quiz question that you cannot see. Which one is most likely the right answer?" if BLIND else q["question"]) + "\n\n" + "\n".join(f"{c}) {x}" for c, x in zip("ABCD", o)) + "\n\nAnswer with the letter only. If you are not sure, pick the most likely one."
            B = dict(messages=[{"role": "user", "content": p}], temperature=0, max_tokens=12, cache_prompt=False, chat_template_kwargs={"enable_thinking": False})
            a = ask(B); m = re.match(r"\W*([ABCD])\b", a); forced = None
            if not m:                                                # no letter first: the same question again, and only a letter is allowed
                try: forced = ask(dict(B, grammar="root ::= [ABCD]", max_tokens=2)); m = re.match(r"([ABCD])", forced)
                except Exception as e: forced = f"ERROR {e}"[:80]
            got = o["ABCD".index(m[1])] if m else None
            f.write(json.dumps(dict(id=q["id"], arm=q["arm"], kind=q["kind"], turn=k, right_letter="ABCD"[o.index(q["gold"])], answer=a, forced=forced, got=got, ok=got == q["gold"]), ensure_ascii=False) + "\n"); f.flush(); os.fsync(f.fileno())
