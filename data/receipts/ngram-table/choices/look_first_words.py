#!/usr/bin/env python3
"""RESULT_CHOICES.md, exploratory part: for names lost without the right table entries, is the right answer still among the 50 likeliest first pieces, more often
than the three wrong options of the same question? Reads stored M1 rows (slot_top), runs nothing."""
import itertools, json, math, os, random, statistics as st, unicodedata
H = os.path.dirname(os.path.abspath(__file__)); D = H + '/../../quant-abstention/'
C = json.load(open(H + '/choices.json')); Q = {r['id']: r for r in map(json.loads, open(D + 'corpus/M1.jsonl'))}
L = lambda a: {r['id']: r for r in map(json.loads, open(D + f'raw/main_{a}.jsonl')) if 'id' in r}
R = {a: L(a) for a in ('T1', 'TA', 'TN', 'TW')}
nz = lambda s: unicodedata.normalize('NFKD', s).encode('ascii', 'ignore').decode().lower()
def best(r, ans):
    t = nz(ans); b = [x[2] for x in r['slot_top'] if len(nz(x[1]).strip()) >= 2 and t.startswith(nz(x[1]).strip())]
    return max(b) if b else None
def test(pairs):                                   # right listed more often than wrong? shuffle which of the four is "right", 20,000 times
    rng = random.Random(1); obs = sum(p[0] for p in pairs); hit = 0
    for _ in range(20000): hit += sum(rng.choice(p) for p in pairs) >= obs
    return (hit + 1) / 20001
for a in ('TA', 'TN', 'TW'):
    lost = [c for c in C if R['T1'][c['id']]['grade'] == 'CORRECT' and R[a][c['id']]['grade'] != 'CORRECT' and Q[c['id']]['template'] in ('capital', 'opera')]
    for src in (a, 'T1'):
        P, first, rk = [], 0, []
        for c in lost:
            r = R[src][c['id']]; gold = Q[c['id']]['gold']; o = [gold] + [x for x in c['options'] if x != c['gold']]; assert len(o) == 4, c['id']
            v = [best(r, x) for x in o]; P.append([x is not None for x in v])
            if v[0] is not None: rk.append(1 + sum(x[2] > v[0] for x in r['slot_top'])); first += v[0] > max([x for x in v[1:] if x is not None] or [-999])
        n = len(lost); print(f"{a}: {n} lost names, list of {src}: right answer listed {sum(p[0] for p in P)} ({100*sum(p[0] for p in P)/n:.0f} %), a wrong option {100*sum(sum(p[1:]) for p in P)/(3*n):.0f} % of the time, p {test(P):.4f}; median place {st.median(rk)}; listed and ahead of all three wrong ones {first}")
