#!/usr/bin/env python3
"""One arm of the folding test against a running server. Rows are written one by one and a rerun skips what is there.
  ask.py URL ARM TASKS(comma list) OUT.jsonl [--ids 0,1,2]      tasks: told hint never late rule rulerep   ids 100-102: throwaway details"""
import hashlib, json, os, sys, time, urllib.request
U, ARM, TASKS, OUT = sys.argv[1:5]; H = os.path.dirname(os.path.abspath(__file__)); D = json.load(open(f"{H}/items.json"))
IDS = [int(x) for x in sys.argv[sys.argv.index("--ids") + 1].split(",")] if "--ids" in sys.argv else range(40)
def post(p, b, t=900):
    return json.load(urllib.request.urlopen(urllib.request.Request(U + p, json.dumps(b).encode(), {"Content-Type": "application/json"}), timeout=t))
ntok = lambda s: len(post("/tokenize", {"content": s})["tokens"])
def rep(a):   # the same sentence again and again, as many tokens as the article it replaces
    n, one = ntok(a), D["repeat"]; k = max(1, round(n / ntok(one * 50) * 50)); return (one * k).strip()
def chat(task, i):
    it = D["test_rules" if task.startswith("rule") else "test"][i - 100] if i >= 100 else (D["rules"] if task.startswith("rule") else D["items"])[i]; fill = D["filler"][it["filler"]]
    if task == "rulerep": fill = [rep(a) for a in fill]
    told = "" if task in ("never", "late") else it["told"] + " "; more = "an article" if len(fill) == 1 else "a few articles"
    m = [{"role": "user", "content": f"Hi! {told}I'll paste {more} now, just reply OK to each."}, {"role": "assistant", "content": "OK."}]
    for a in fill: m += [{"role": "user", "content": a}, {"role": "assistant", "content": "OK."}]
    if task == "late": m += [{"role": "user", "content": "By the way. " + it["told"]}, {"role": "assistant", "content": "OK."}]   # told after the articles: still in the exact part
    return m + [{"role": "user", "content": it["ask"] + (" If you don't remember, just say so." if task == "hint" else "")}]
AGAIN = "--again" in sys.argv   # ask once more on a server that has held other chats
have = set() if AGAIN else {(r["task"], r["id"]) for r in map(json.loads, open(OUT))} if os.path.exists(OUT) else set()
with open(OUT, "a") as f:
    for task in TASKS.split(","):
        for i in IDS:
            if (task, i) in have: continue
            m = chat(task, i); t = time.time()
            r = post("/v1/chat/completions", dict(messages=m, temperature=0, seed=1, max_tokens=120, cache_prompt=False, chat_template_kwargs={"enable_thinking": False}))
            c = r["choices"][0]
            f.write(json.dumps(dict(arm=ARM, task=task + ("_again" if AGAIN else ""), id=i, answer=c["message"].get("content"), thought=c["message"].get("reasoning_content"), stop=c["finish_reason"], n_prompt=r["usage"]["prompt_tokens"], n_out=r["usage"]["completion_tokens"], cached=r.get("timings", {}).get("cache_n"), sec=round(time.time() - t, 1), chat=hashlib.sha256(json.dumps(m).encode()).hexdigest()[:12]), ensure_ascii=False) + "\n"); f.flush(); os.fsync(f.fileno())
        print(ARM, task, "done", flush=True)
