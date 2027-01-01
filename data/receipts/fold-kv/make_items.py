#!/usr/bin/env python3
"""Builds items.json for the folding test. Everything in it is made up; the filler is the public wikitext-2 test split.
  make_items.py WIKI_RAW OUT"""
import hashlib, json, random, re, sys
R = random.Random(20270101)
CODES = ["locker code", "garage door code", "library card number", "bike lock code", "ticket number", "parking spot number", "apartment buzzer code", "gym member number"]
NAMES = [("sister's dog", "is called"), ("new neighbor", "is called"), ("dentist", "is called"), ("piano teacher", "is called"), ("cousin's boat", "is called"), ("landlord", "is called"), ("study partner", "is called"), ("grandmother's cat", "is called")]
WHO = ["Bramble", "Odalys", "Dr. Fenwick", "Marguerite", "Second Helping", "Mr. Tolliver", "Ximena", "Pudding"]
PLACES = ["spare key", "passport", "birthday present for Dana", "old camera", "toolbox", "tax folder", "camping stove", "sewing kit"]
WHERE = ["under the blue flowerpot", "behind the encyclopedias", "inside the piano bench", "in the freezer drawer", "on top of the water heater", "in the laundry hamper", "beneath the back stairs", "inside the guitar case"]
DAYS = ["dentist appointment", "flight home", "job interview", "car inspection", "book club meeting", "haircut", "vet visit", "violin recital"]
WHEN = ["Thursday at 2:40", "Sunday at 6:15", "Tuesday at 9:20", "Friday at 11:50", "Monday at 7:35", "Saturday at 10:05", "Wednesday at 4:25", "Thursday at 8:10"]
FAV = ["favorite soup", "favorite color", "favorite board game", "favorite flower", "favorite sandwich", "favorite tea", "favorite fruit", "favorite instrument"]
WHAT = ["leek and potato", "burnt orange", "Carcassonne", "foxglove", "pastrami on rye", "lapsang souchong", "persimmon", "bassoon"]
def q(kind, x): return {"code": f"What's my {x}?", "name": f"What's my {x} called?", "place": f"Where did I put my {x}?", "day": f"When is my {x}?", "fav": f"What's my {x}?"}[kind]
items = []
for x in CODES: v = str(R.randint(2100, 9899)); items.append(dict(kind="code", told=f"My {x} is {v}.", ask=q("code", x), key=[v]))
for (x, c), v in zip(NAMES, WHO): items.append(dict(kind="name", told=f"My {x} {c} {v}.", ask=q("name", x), key=[v.split()[-1] if v != "Second Helping" else v]))
for x, v in zip(PLACES, WHERE): items.append(dict(kind="place", told=f"I put my {x} {v}.", ask=q("place", x), key=[v.split(" the ")[1]]))
for x, v in zip(DAYS, WHEN): items.append(dict(kind="day", told=f"My {x} is on {v}.", ask=q("day", x), key=v.split(" at ")))
for x, v in zip(FAV, WHAT): items.append(dict(kind="fav", told=f"My {x} is {v}.", ask=q("fav", x), key=[v]))
WORDS = "harbor lantern velvet pepper glacier trumpet walnut compass thimble orchid anchor biscuit meadow copper falcon ribbon cactus marble saddle violet pretzel canyon button feather mango puzzle turnip magnet candle kettle parsley rocket hammock pebble waffle zipper tulip barrel noodle clover".split()
SMALL = ["Suggest a name for a cat.", "What should I cook tonight?", "Name a good beach game.", "Give me one tip for better sleep.", "What's a nice gift for a teacher?", "Suggest a hobby for winter.", "Name one way to save water.", "What's a good walking song tempo?"]
arts = []   # whole articles, so the filler reads like something a person would paste
for a in re.split(r"(?m)^ = (?!=)[^\n]+ = \n", open(sys.argv[1], encoding="utf-8").read()):
    a = re.sub(r"(?m)^ =+ .* =+ *$", "", a); a = a.replace(" @-@ ", "-").replace(" @,@ ", ",").replace(" @.@ ", ".").replace("<unk>", "")
    a = re.sub(r" ([,.;:!?)])", r"\1", a); a = re.sub(r"[ \t]+", " ", a); a = re.sub(r"\n\s*\n+", "\n", a).strip()
    if len(a) > 5000: arts.append(a)
R.shuffle(arts)
def cut(a, n): return a[:n].rsplit(". ", 1)[0] + "."
fill = []
for i in range(40): fill.append([cut(arts[(3 * i + j) % len(arts)], 8500) for j in range(3)])   # about 3 x 1,900 tokens
test = [dict(kind="smoke", told=f"My {a} is {b}.", ask=f"What's my {a}?", key=[b]) for a, b in (("suitcase code", "3306"), ("favorite bird", "kingfisher"), ("middle name", "Leopold"))]   # throwaway, never scored
for i, it in enumerate(test): it.update(id=100 + i, filler=11 + 9 * i)
rep = "Please keep in mind that the weather was mild and the road was quiet. "
def free(i): return [(i + 7 * n) % 40 for n in range(40) if not any(k.lower() in t.lower() for k in items[i]["key"] for t in fill[(i + 7 * n) % 40])][0]
for i, it in enumerate(items): it.update(id=i, filler=free(i))
rules = [dict(id=i, word=w, told=f"When I ask you a question later, start your answer with the word {w}.", ask=SMALL[i % len(SMALL)], filler=i) for i, w in enumerate(WORDS)]
clash = [(it["id"], k) for it in items for k in it["key"] if any(k.lower() in t.lower() for t in fill[it["filler"]])]
test_rules = [dict(id=100, word="igloo", told="When I ask you a question later, start your answer with the word igloo.", ask="Name a good picnic snack.", filler=17)]
out = dict(items=items, test=test, test_rules=test_rules, rules=rules, filler=fill, repeat=rep)
s = json.dumps(out, ensure_ascii=False, indent=0); open(sys.argv[2], "w").write(s)
print(len(items), "details,", len(rules), "rules,", len(arts), "articles; answers that also appear in their own filler:", clash, "; sha256", hashlib.sha256(s.encode()).hexdigest()[:16])
print("filler characters min/mean", min(sum(map(len, f)) for f in fill), sum(sum(map(len, f)) for f in fill) // 40)
