#!/usr/bin/env python3
"""PREREG_NO_RIGHT_ANSWER.md: asks each message with and without its right label. Writes one line per request (ids and labels, not the messages).
Usage: ask_no_right_answer.py MODEL_DIR CLINC_SMALL_TEST.parquet OUT.jsonl"""
import json, os, random, sys, time
import pyarrow.parquet as pq, torch
from transformers import AutoModel
model_dir, parquet, out = sys.argv[1:4]
t = pq.read_table(parquet); names = json.loads(t.schema.metadata[b"huggingface"])["info"]["features"]["intent"]["names"]
rows = [(i, r["text"], names[r["intent"]]) for i, r in enumerate(t.to_pylist())]; say = lambda n: n.replace("_", " "); NONE = "none of these"
R = random.Random(20270101); labels = sorted(n for n in names if n != "oos"); assert len(labels) == 150 and NONE not in map(say, labels)
jobs = []
for lab in R.sample(labels, 100):
    i, text, _ = R.choice([r for r in rows if r[2] == lab]); ten = R.sample([x for x in labels if x != lab], 10); k = R.randrange(10)
    B = ten[:]; A = ten[:]; A[k] = lab; F = labels[:]; R.shuffle(F); G = [x for x in F if x != lab]
    jobs += [("A", i, text, lab, A), ("B", i, text, lab, B), ("BN", i, text, lab, B + [None]), ("AN", i, text, lab, A + [None]), ("F", i, text, lab, F), ("G", i, text, lab, G)]
for i, text, _ in R.sample([r for r in rows if r[2] == "oos"], 100):
    ten = R.sample(labels, 10); jobs += [("O", i, text, None, ten), ("ON", i, text, None, ten + [None])]
done = {(r["set"], r["row"]) for r in map(json.loads, open(out))} if os.path.exists(out) else set()
m = AutoModel.from_pretrained(model_dir, trust_remote_code=True, device_map="cuda", extensions=False, local_files_only=True); t0 = time.time()
with open(out, "a") as f:
    for s, i, text, lab, opts in jobs:
        if (s, i) in done: continue
        o = [NONE if x is None else say(x) for x in opts]
        a = m.decide(text, {"q": {"type": "choice", "instructions": "What is this message about?", "criteria": dict.fromkeys(o)}})["answers"]["q"]
        p = a.get("probabilities") or {}; top = sorted(p.items(), key=lambda x: -x[1])[:3]
        f.write(json.dumps({"set": s, "row": i, "label": lab and say(lab), "n_options": len(o), "options": o if len(o) < 20 else None, "choice": a.get("choice"), "p": p.get(a.get("choice")), "confidence": a.get("confidence"), "top3": top, "error": a.get("error")}) + "\n"); f.flush(); os.fsync(f.fileno())
print("done", len(jobs), "requests,", round(time.time() - t0), "s")
