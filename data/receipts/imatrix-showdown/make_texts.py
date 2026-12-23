#!/usr/bin/env python3
"""PREREG_IMATRIX.md texts. Encyclopedia: random English Wikipedia articles (wikimedia/wikipedia 20231101.en through Hugging Face's rows API, fixed
offsets from seed 20261222). Code: local llama.cpp sources (MIT, `engines/llama_cpp_67107ac`), files in a seeded order. Every article or file
goes to ONE of: sample 1, sample 2, held out. A paragraph that holds both a subject and the answer of an IKP or M1 item is dropped and
counted. Usage: make_texts.py OUT_DIR"""
import json, random, re, sys, time, unicodedata, urllib.request
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
R = Path(__file__).resolve().parents[1]; OUT = Path(sys.argv[1]); OUT.mkdir(parents=True, exist_ok=True); CH = {"s1": 2_300_000, "s2": 2_300_000, "held": 330_000}; HELD_UNIT = 1_200   # a held-out article or file gives one slice of this many characters, from a third of the way in
def norm(s):
    s = "".join(c for c in unicodedata.normalize("NFKD", str(s)) if not unicodedata.combining(c)).lower(); return " " + re.sub(r"[^a-z0-9]+", " ", s).strip() + " "
STOP = set("what which who when where was were is are the a an of in on by for to and did does do year first name country city capital composed composer wrote written author novel opera university founded located published located's has have had with from as at its it that this how many much state region administrative".split())
items = []
for d in json.load(open(R / "ikp" / "ikp_probes.json")): items.append((d["question"], str(d["answer"]).split(";")))
for l in open(R / "quant-abstention" / "corpus" / "M1.jsonl"):
    d = json.loads(l)
    if d["arm"] != "U": items.append((d["question"], d.get("gold_aliases") or [d["gold"]]))
pairs = []   # (subject words that must all be there, answers)
for q, g in items:
    caps = [w for w in re.findall(r"[^\W\d_][\w'’.-]*", q)[1:] if w[0].isupper()]; sub = [norm(w) for w in caps if norm(w).strip() and norm(w).strip() not in STOP]
    ans = [norm(x) for x in g if len(norm(x).strip()) > 2]
    if sub and ans: pairs.append((sub, ans))
index = {}
for k, (sub, _) in enumerate(pairs): index.setdefault(max(sub, key=len), []).append(k)
def dirty(p):
    t = norm(p); ws = {" " + w + " " for w in t.split()}
    return any(all(s in t for s in pairs[k][0]) and any(a in t for a in pairs[k][1]) for key in index for k in (index[key] if (key in ws or (" " in key.strip() and key in t)) else ()))
def fill(units, sep="\n\n"):
    out, used, drop, tot = {k: [] for k in CH}, {k: 0 for k in CH}, 0, 0; keys = list(CH)
    for i, u in enumerate(units):
        open_ = [k for k in keys if used[k] < CH[k]]
        if not open_: break
        k = open_[i % len(open_)]; ps = [p for p in u.split("\n") if p.strip()]; keep = [p for p in ps if not dirty(p)]; drop += len(ps) - len(keep); tot += len(ps)
        t = "\n".join(keep); t = (t[len(t) // 3:][:HELD_UNIT] if k == "held" else t) + sep; out[k].append(t); used[k] += len(t)
    return {k: "".join(v)[:CH[k]] for k, v in out.items()}, drop, tot
def rows(off):
    u = f"https://datasets-server.huggingface.co/rows?dataset=wikimedia%2Fwikipedia&config=20231101.en&split=train&offset={off}&length=100"
    for t in range(6):
        try: return [r["row"]["text"] for r in json.load(urllib.request.urlopen(u, timeout=60))["rows"]]
        except Exception as e: err = e; time.sleep(3 * (t + 1))
    print("rows failed", off, err); return []
rng = random.Random(20261222); offs = [rng.randrange(0, 6_400_000) for _ in range(48)]
with ThreadPoolExecutor(4) as ex: arts = [a for r in ex.map(rows, offs) for a in r if len(a) > 1500]
rng.shuffle(arts); W, d1, t1 = fill(arts)
src = [p for p in (R.parents[1] / "engines" / "llama_cpp_67107ac").rglob("*") if p.suffix in (".cpp", ".c", ".h", ".py", ".cu", ".cuh", ".hpp") and "vendor" not in p.parts and "build" not in str(p) and 2000 < p.stat().st_size < 400_000]
src = sorted(src); rng.shuffle(src); C, d2, t2 = fill([p.read_text(errors="replace")[:60_000] for p in src])
for tag, T in (("E", W), ("C", C)):
    for k, v in T.items(): (OUT / f"{tag}_{k}.txt").write_text(v)
print(json.dumps({"articles": len(arts), "code_files": len(src), "chars": {f"{t}_{k}": len(v) for t, T in (("E", W), ("C", C)) for k, v in T.items()}, "items_with_subject": len(pairs), "items": len(items),
      "paragraphs_dropped": {"E": [d1, t1], "C": [d2, t2]}}, indent=1))
