#!/usr/bin/env python3
"""Score PREREG_KV_SWAP_BY_LENGTH.md from the per-position KLD dumps (TURBO_KLD_DUMP layout: int32 n_pos, int32 n_chunk, float32 chunk-major)."""
import itertools, json, re, sys
from pathlib import Path
import numpy as np
H = Path(__file__).resolve().parent; RAW = H / 'raw'; OLD = H.parent / 'kv-depth' / 'raw'; LOGS = Path('/mnt/TG_2TB/AI/kld/kvswap/logs')
B, N = 32768, 294912
SMALL = {'S27'}                                                     # addendum 1: nine blocks of 16,384
SHORT = {'L3': (289024, 289279)}                                    # addendum 3: its tokenizer makes fewer tokens of the same text; last block short
LENS = {'Q9': [256, 1024, 8192, 32768], 'L3': [256, 1024, 8192, 16384], 'F4': [256, 1024, 8192, 16384],
        'Q25': [256, 1024, 8192, 16384], 'S27': [256, 8192], 'E21': [256, 1024, 8192, 16384]}
SIGNS = np.array(list(itertools.product([1, -1], repeat=9)))

def path(m, L, a): return OLD / f'{a}.kld.bin' if (m, L) == ('Q9', 32768) else RAW / f'{m}_{L}_{a}.kld.bin'
def load(m, L, a):
    """values and the absolute token index of each scored position"""
    f = path(m, L, a)
    if not f.exists(): return None
    b = f.read_bytes(); n_pos, n_chunk = np.frombuffer(b[:8], dtype=np.int32)
    v = np.frombuffer(b[8:], dtype=np.float32).astype(float)
    T = SHORT.get(m, (N // 2 if m in SMALL else N,) * 2)
    assert n_pos == L - 1 - L // 2 and n_chunk in {x // L for x in T} and v.size == n_pos * n_chunk, (f.name, n_pos, n_chunk)
    t = (np.arange(n_chunk)[:, None] * L + L // 2 + np.arange(n_pos)[None, :]).ravel()
    return v, t
def shared(t, lens, m=None):
    ok = t < min((SHORT[m][0] if m in SHORT else t.max() + 1) // L * L for L in lens) if m in SHORT else np.ones(t.size, bool)
    for L in lens: r = t % L; ok &= (r >= L // 2) & (r != L - 1)
    return ok
def perm(d): S = SIGNS[:2 ** d.size, -d.size:]; return float((np.abs(S @ d) >= abs(d.sum()) - 1e-12).mean())
def blocks(v, t, f=np.mean, m=None):
    b = B // 2 if m in SMALL else B
    return np.array([f(v[t // b == k]) for k in range(9)])
def same_top(m, L, a):
    p = LOGS / f'{m}_{L}_{a}.log'
    g = re.findall(r'Same top p:\s*([0-9.]+)', p.read_text(errors='ignore')) if p.exists() else []
    return float(g[-1]) if g else None

out = {}
for m, lens in LENS.items():
    got = [L for L in lens if load(m, L, 'KR') and load(m, L, 'VR')]
    if not got: continue
    rows, tr = {}, {}
    for L in got:
        A = {a: load(m, L, a) for a in ('C0', 'Q8', 'Q4', 'KR', 'VR', 'T84', 'T48')}
        r = {'mean': {a: float(x[0].mean()) for a, x in A.items() if x}, 'median': {a: float(np.median(x[0])) for a, x in A.items() if x},
             'p99': {a: float(np.quantile(x[0], .99)) for a, x in A.items() if x}, 'same_top': {a: same_top(m, L, a) for a in A}}
        for tag, k, v in (('q', 'KR', 'VR'), ('turbo', 'T84', 'T48')):
            if not (A[k] and A[v]): continue
            d = np.log(blocks(*A[v], m=m) / blocks(*A[k], m=m)); dm = np.log(blocks(*A[v], np.median, m) / blocks(*A[k], np.median, m))
            r[tag] = {'S_mean': float(d.mean()), 'p': perm(d), 'blocks_keys': int((d > 0).sum()), 'S_median': float(dm.mean()), 'p_median': perm(dm)}
            if m in SHORT: r[tag] |= {'S_mean_8_full_blocks': float(d[:8].mean()), 'p_8_full_blocks': perm(d[:8])}
            s = shared(A[v][1], lens, m); tr.setdefault(tag, {})[L] = np.log(blocks(A[v][0][s], A[v][1][s], m=m) / blocks(A[k][0][s], A[k][1][s], m=m))
        M = r['mean']; lo = min(M[a] for a in M if a != 'C0')
        r['gates'] = {'floor': M['C0'] < .1 * lo, 'between': all(M['Q8'] <= M[a] <= M['Q4'] for a in ('KR', 'VR'))}
        rows[L] = r
    for tag in ('q', 'turbo'):                                     # Holm within a model and a pair family
        ps = sorted((rows[L][tag]['p'], L) for L in got if tag in rows[L]); run = 0
        for i, (p, L) in enumerate(ps):
            run = max(run, min(1, p * (len(ps) - i))); rows[L][tag]['p_holm'] = run
            rows[L][tag]['verdict'] = ('keys' if rows[L][tag]['S_mean'] > 0 else 'values') if run < .05 else 'undecided'
    slope = {}
    for tag, q in tr.items():
        if len(q) < 3: continue
        x = np.log2(sorted(q)); Y = np.array([q[L] for L in sorted(q)]); sl = np.array([np.polyfit(x, Y[:, k], 1)[0] for k in range(9)])
        slope[tag] = {'per_doubling': float(sl.mean()), 'p': perm(sl), 'shared_S': {L: float(q[L].mean()) for L in sorted(q)}}
    out[m] = {'lengths': rows, 'slope_shared_tokens': slope}
    print(f'\n== {m}   S = ln(KLD values-rich / KLD keys-rich); above 0 = bits belong on keys')
    for L in got:
        r = rows[L]; print(f"{L:6d}", ' '.join(f"{a}={x:.5f}" for a, x in r['mean'].items()), '| gates', r['gates'])
        for tag in ('q', 'turbo'):
            if tag in r: z = r[tag]; print(f"        {tag:5s} S={z['S_mean']:+.3f} ({(np.exp(abs(z['S_mean']))-1)*100:.0f}%) blocks for keys {z['blocks_keys']}/9 p={z['p']:.4f} holm={z['p_holm']:.4f} -> {z['verdict']}; median S={z['S_median']:+.3f} p={z['p_median']:.4f}")
    print('  slope', json.dumps(slope))
if out: (H / 'RESULT_kvswap.json').write_text(json.dumps(out, indent=1))
