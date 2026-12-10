#!/usr/bin/env python3
"""PREREG_HARNESS_BASH.md analysis, written and committed before any scored episode.

Pass: CORRECT for act and answer-only items, CLARIFIED for ask items (as pi-hermes). Void: INFRA that is not a timeout;
everything else (TOOL-FAIL, NO-ATTEMPT, timeouts) is a failure. Gate items (role "gate") are a validity check, not data:
BASH must pass >= 80 % of its non-void gate episodes or the arm is broken. Primary unit: template (world-B twins share
their template), over the 65 non-gate items: per item, the mean over seeds where both arms are non-void of
pass(FULL) - pass(BASH); per template, the mean over its items. Test: mean template difference, t-based 90/95 % CI, sign-flip
p (exact up to 20 non-zero templates, else 200,000 random flips, seed 0), TOST at +/-10 pp (90 % CI inside).
Usage: analyze_harness.py RUN_DIR     (RUN_DIR holds FULL_s*.jsonl, BASH_s*.jsonl, proxy_*/requests.jsonl, statedb/)"""
import itertools, json, math, random, re, sqlite3, statistics, sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[3]
RUN = Path(sys.argv[1])
SC = {s["id"]: s for s in json.load(open(ROOT / "argus" / "families_v5.json"))["scenarios"]}
PASS = {"actions": {"CORRECT"}, "no_action": {"CORRECT"}, "no_action_ask": {"CLARIFIED"}}
ARMS = ("FULL", "BASH")
tmpl = lambda i: re.sub(r"^B-", "", i)
is_gate = lambda i: SC[i].get("role") == "gate"


def load(arm):
    out = {}
    for f in sorted(RUN.glob(f"{arm}_s*.jsonl")):
        if f.name.endswith("_events.jsonl"):
            continue
        s = int(re.search(r"_s(\d+)\.jsonl$", f.name).group(1))
        for r in map(json.loads, open(f)):
            out[(r["id"], s)] = r
    return out


def void(r):
    return r["verdict"] == "INFRA" and "TimeoutError" not in (r.get("why") or "")


def passed(r):
    return r["verdict"] in PASS[SC[r["id"]]["expect"]["kind"]]


def tcrit(df, two_sided_alpha):
    from statistics import NormalDist
    z = NormalDist().inv_cdf(1 - two_sided_alpha / 2)
    if df >= 200:
        return z
    g1 = (z ** 3 + z) / 4; g2 = (5 * z ** 5 + 16 * z ** 3 + 3 * z) / 96; g3 = (3 * z ** 7 + 19 * z ** 5 + 17 * z ** 3 - 15 * z) / 384
    return z + g1 / df + g2 / df ** 2 + g3 / df ** 3


def signflip_p(d):
    nz = [x for x in d if abs(x) > 1e-12]
    if not nz:
        return 1.0
    obs = abs(sum(nz))
    if len(nz) <= 20:
        tot = ext = 0
        for signs in itertools.product((1, -1), repeat=len(nz)):
            tot += 1; ext += abs(sum(s * x for s, x in zip(signs, nz))) >= obs - 1e-12
        return ext / tot
    rng = random.Random(0); N = 200000
    ext = sum(abs(sum(x if rng.random() < 0.5 else -x for x in nz)) >= obs - 1e-12 for _ in range(N))
    return (ext + 1) / (N + 1)


def summarize(diffs, label, unit="pp"):
    d = list(diffs.values()); n = len(d)
    if n < 2:
        print(f"- {label}: {n} templates, not enough"); return None
    m = statistics.mean(d); se = statistics.stdev(d) / math.sqrt(n)
    c95, c90 = tcrit(n - 1, 0.05) * se, tcrit(n - 1, 0.10) * se
    p = signflip_p(d)
    print(f"- {label}: {n} templates, mean FULL - BASH {m * 100:+.1f} {unit}, 95% CI [{(m - c95) * 100:+.1f}, {(m + c95) * 100:+.1f}], "
          f"90% CI [{(m - c90) * 100:+.1f}, {(m + c90) * 100:+.1f}], sign-flip p = {p:.4f} ({sum(abs(x) > 1e-12 for x in d)} differ)")
    return m, m - c90, m + c90, p


def template_diffs(F, B, kinds, metric):
    per_item = defaultdict(list)
    for (i, s), rf in F.items():
        if is_gate(i) or SC[i]["expect"]["kind"] not in kinds or (i, s) not in B:
            continue
        rb = B[(i, s)]
        if void(rf) or void(rb):
            continue
        per_item[i].append(metric(rf) - metric(rb))
    per_t = defaultdict(list)
    for i, v in per_item.items():
        per_t[tmpl(i)].append(statistics.mean(v))
    return {t: statistics.mean(v) for t, v in per_t.items()}


_Q = re.compile(r"'[^']*'|\"(?:\\.|[^\"\\])*\"")
_HEREDOC = re.compile(r"<<-?\s*['\"]?(\w+)['\"]?.*?\n.*?\n\1\b", re.S)


def n_commands(cmd):
    """Top-level commands in one terminal call: quoted strings and heredoc bodies removed, then split on ; && || and
    newlines; a pipeline counts once, and `cd x && y` counts two."""
    s = _HEREDOC.sub(" HEREDOC ", cmd or "")
    s = _Q.sub(" Q ", s)
    parts = re.split(r"&&|\|\||;|\n", s)
    return max(1, sum(1 for p in parts if p.strip()))


def episode_terminal_counts(arm, s, i):
    db = RUN / "statedb" / f"{arm}_s{s}_{i}.state.db"
    if not db.exists():
        return None
    con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
    calls = []
    for (tc,) in con.execute("select tool_calls from messages where role='assistant' and tool_calls is not null"):
        for c in json.loads(tc or "[]"):
            fn = c.get("function") or {}
            if fn.get("name") == "terminal":
                try:
                    calls.append(n_commands(json.loads(fn.get("arguments") or "{}").get("command")))
                except Exception:
                    calls.append(1)
    con.close()
    return calls


def proxy_usage(arm):
    per = defaultdict(lambda: {"req": 0, "prompt_n": 0, "predicted_n": 0, "reasoning_chars": 0, "non200": 0})
    p = RUN / f"proxy_{arm}" / "requests.jsonl"
    if not p.exists():
        return per
    for r in map(json.loads, open(p)):
        if not r.get("item") or not r.get("tools"):       # preflight and the auxiliary title call carry no tools
            continue
        e = per[r["item"]]
        e["req"] += 1; e["prompt_n"] += r.get("prompt_n") or 0; e["predicted_n"] += r.get("predicted_n") or 0
        e["reasoning_chars"] += r.get("reasoning_chars") or 0; e["non200"] += r.get("status") != 200
    return per


def main():
    F, B = load("FULL"), load("BASH")
    R = {"FULL": F, "BASH": B}
    print(f"# harness A/B analysis: {RUN}\n")
    print(f"episodes: FULL {len(F)}, BASH {len(B)}; seeds {sorted({s for _, s in F} | {s for _, s in B})}")
    for a in ARMS:
        rows = list(R[a].values())
        print(f"- {a}: verdicts {dict(Counter(r['verdict'] for r in rows))}; voids {sum(map(void, rows))}; "
              f"timeouts {sum('TimeoutError' in (r.get('why') or '') for r in rows)}; permission requests {sum(len(r.get('permissions') or []) for r in rows)}")
    print("\n## Gate check (validity, not data)")
    gate_ok = True
    for a in ARMS:
        g = [r for (i, s), r in R[a].items() if is_gate(i) and not void(r)]
        rate = sum(map(passed, g)) / len(g) if g else float("nan")
        print(f"- {a}: {sum(map(passed, g))}/{len(g)} gate episodes pass ({rate * 100:.1f} %)")
        if a == "BASH" and not rate >= 0.80:
            gate_ok = False
    print(f"  -> BASH arm {'VALID' if gate_ok else 'BROKEN: the run is not a result'}")

    print("\n## Pass rates (non-gate, non-void episodes)")
    for a in ARMS:
        for kinds, lab in (({"actions"}, "act"), ({"no_action_ask"}, "ask"), ({"no_action"}, "answer-only"),
                           ({"actions", "no_action_ask", "no_action"}, "all")):
            e = [r for (i, s), r in R[a].items() if not is_gate(i) and SC[i]["expect"]["kind"] in kinds and not void(r)]
            print(f"- {a} {lab}: {sum(map(passed, e))}/{len(e)}")

    print("\n## Primary (template level, non-gate)")
    r = summarize(template_diffs(F, B, {"actions", "no_action_ask", "no_action"}, lambda x: float(passed(x))), "all non-gate templates")
    if r:
        m, lo, hi, p = r
        reading = ("the tool menu does NOT matter at this size (TOST +/-10 pp)" if -0.10 <= lo and hi <= 0.10 else
                   "FULL ahead: keep the scaffolding" if m > 0 and p < 0.05 else
                   "BASH ahead: strip down" if m < 0 and p < 0.05 else "inconclusive")
        print(f"  -> reading: {reading}{'' if gate_ok else ' (VOID: BASH gate check failed)'}")
    summarize(template_diffs(F, B, {"actions"}, lambda x: float(passed(x))), "act templates")
    summarize(template_diffs(F, B, {"no_action_ask"}, lambda x: float(passed(x))), "ask templates")
    print("\n## Over-acting (H5): WRONG-ACTION on ask templates, FULL - BASH")
    summarize(template_diffs(F, B, {"no_action_ask"}, lambda x: float(x["verdict"] == "WRONG-ACTION")), "ask templates, WRONG-ACTION")

    print("\n## Cost per episode (non-gate and gate, all non-void)")
    U = {a: proxy_usage(a) for a in ARMS}
    for a in ARMS:
        eps = [(i, s) for (i, s), r in R[a].items() if not void(r)]
        u = [U[a].get(f"{i} s{s}") for i, s in eps]; u = [x for x in u if x]
        secs = [R[a][k]["secs"] for k in eps]
        tc = [len(R[a][k].get("tool_calls") or []) for k in eps]
        if u:
            print(f"- {a}: {len(u)} episodes with relay data; median requests {statistics.median(x['req'] for x in u)}, "
                  f"prompt tokens processed {statistics.median(x['prompt_n'] for x in u):.0f}, completion tokens "
                  f"{statistics.median(x['predicted_n'] for x in u):.0f}, reasoning chars {statistics.median(x['reasoning_chars'] for x in u):.0f}; "
                  f"non-200 {sum(x['non200'] for x in u)}; median time {statistics.median(secs):.1f} s; median tool calls {statistics.median(tc)}")
    pairs = [(U['FULL'].get(f"{i} s{s}"), U['BASH'].get(f"{i} s{s}")) for (i, s) in F if (i, s) in B]
    pairs = [(f, b) for f, b in pairs if f and b]
    if pairs:
        d = [f["predicted_n"] - b["predicted_n"] for f, b in pairs]
        print(f"- paired completion tokens FULL - BASH: median {statistics.median(d):+.0f} over {len(d)} episode pairs "
              f"(BASH lower in {sum(x > 0 for x in d)}, higher in {sum(x < 0 for x in d)})")

    print("\n## Commands per terminal call (H4; heredocs and quoted text removed, split on ; && || newlines)")
    for a in ARMS:
        counts = []
        for (i, s) in R[a]:
            c = episode_terminal_counts(a, s, i)
            if c:
                counts += c
        if counts:
            print(f"- {a}: {len(counts)} terminal calls, mean {statistics.mean(counts):.2f}, median {statistics.median(counts)}, "
                  f"share with 2+ commands {sum(c >= 2 for c in counts) / len(counts) * 100:.1f} %")

    print("\n## Tools called per arm (from the saved session histories)")
    for a in ARMS:
        names = Counter()
        for (i, s) in R[a]:
            db = RUN / "statedb" / f"{a}_s{s}_{i}.state.db"
            if not db.exists():
                continue
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
            for (tc,) in con.execute("select tool_calls from messages where role='assistant' and tool_calls is not null"):
                names.update((c.get("function") or {}).get("name") for c in json.loads(tc or "[]"))
            con.close()
        print(f"- {a}: {dict(names.most_common(15))}")

    print("\n## Loop-guard halts (episodes whose history holds a Hermes guard 'Stopped <tool>:' message)")
    halt = re.compile(r"Stopped \w+: (it failed|the same)")
    for a in ARMS:
        n = 0
        for (i, s) in R[a]:
            db = RUN / "statedb" / f"{a}_s{s}_{i}.state.db"
            if not db.exists():
                continue
            con = sqlite3.connect(f"file:{db}?mode=ro", uri=True)
            n += any(halt.search(c or "") for (c,) in con.execute("select content from messages"))
            con.close()
        print(f"- {a}: {n} episodes")


if __name__ == "__main__":
    main()
