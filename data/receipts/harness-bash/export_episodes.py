#!/usr/bin/env python3
"""Compact, scrubbed export of every harness-bash episode from the local state.db copies (kept out of git: ~1 GB, and they
hold the host's home path). Per episode: id, seed, verdict, and each assistant turn's reasoning (<= 1,500 chars) and tool
calls (name, arguments <= 1,500 chars, output <= 800 chars). Home paths become ~.
Usage: export_episodes.py RUN_DIR OUT_DIR"""
import glob, json, re, sqlite3, sys
from pathlib import Path
RUN, OUT = Path(sys.argv[1]), Path(sys.argv[2]); OUT.mkdir(parents=True, exist_ok=True)
scrub = lambda s: re.sub(r"/home/[a-z_][a-z0-9_-]*", "~", s or "")
for arm in ("FULL", "BASH"):
    verdict = {}
    for f in sorted(RUN.glob(f"{arm}_s?.jsonl")):
        s = int(f.stem[-1])
        for r in map(json.loads, open(f)):
            verdict[(r["id"], s)] = r["verdict"]
    with open(OUT / f"episodes_{arm}.jsonl", "w") as o:
        for db in sorted(glob.glob(str(RUN / "statedb" / f"{arm}_s*_*.state.db"))):
            m = re.search(rf"{arm}_s(\d+)_(.+)\.state\.db$", db); s, i = int(m.group(1)), m.group(2)
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
            rows = list(con.execute("select role, tool_calls, tool_call_id, content, reasoning_content from messages order by id"))
            con.close()
            outs = {r[2]: r[3] for r in rows if r[0] == "tool" and r[2]}
            turns = []
            for role, tc, _, content, reas in rows:
                if role != "assistant":
                    continue
                calls = []
                for c in json.loads(tc or "[]"):
                    fn = c.get("function") or {}
                    calls.append({"tool": fn.get("name"), "args": scrub(fn.get("arguments"))[:1500],
                                  "output": scrub(outs.get(c.get("id") or c.get("call_id"), ""))[:800]})
                turns.append({"reasoning": scrub(reas)[:1500], "content": scrub(content)[:800], "calls": calls})
            o.write(json.dumps({"id": i, "seed": s, "verdict": verdict.get((i, s)), "turns": turns}) + "\n")
    print(arm, sum(1 for _ in open(OUT / f"episodes_{arm}.jsonl")), "episodes")
