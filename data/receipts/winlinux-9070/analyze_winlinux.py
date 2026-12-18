#!/usr/bin/env python3
"""Analyze PREREG_WINLINUX_9070.md: raw/L1, raw/W1, raw/L2 -> raw/analysis.json + raw/analysis.md.

Cell value per leg = median of all per-repetition tokens/s samples (samples_ts) across the bench passes.
Primary cells: {M1,M2} x {vk,hip} x {pp512,tg128} at depth 0. Secondary: the same at depth 8192.
Drift D = |L2-L1|/mean(L1,L2); VOID if D > 5%. R = W1/mean(L1,L2); resolved if |R-1| > max(3%, 2D).
Spill: Windows typeperf Shared Usage (busiest adapter) or Linux GTT used, > 512 MiB above the level before the leg's
first arm, during any arm -> every cell that arm feeds is SPILLED.
"""
import csv, json, re, statistics, sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

RAW = Path(__file__).resolve().parent / 'raw'
LEGS = ['L1', 'W1', 'L2']
MODELS, BACKENDS = ['M1', 'M2'], ['vk', 'hip']
TESTS = [('pp512', 512, 0), ('tg128', 0, 128)]
DEPTHS = [0, 8192]
SPILL_MIB = 512


def parse_ts(s):
    s = s.strip()
    for fmt in ('%Y-%m-%dT%H:%M:%S.%fZ', '%Y-%m-%dT%H:%M:%SZ'):
        try:
            return datetime.strptime(s, fmt).replace(tzinfo=timezone.utc)
        except ValueError:
            pass
    return None


def events(leg):
    p = RAW / leg / 'events.tsv'
    out = []
    if p.exists():
        for line in p.read_text(encoding='utf-8', errors='replace').splitlines():
            if '\t' in line:
                t, msg = line.split('\t', 1)
                out.append((parse_ts(t), msg))
    return out


def arm_windows(leg):
    """{tag: (start, end)} from 'arm start <tag>' / 'arm end <tag>' events."""
    start, span = {}, {}
    for t, msg in events(leg):
        m = re.match(r'arm start (\S+)', msg)
        if m:
            start[m.group(1)] = t
        m = re.match(r'(?:arm end|ARM FAIL) (\S+)', msg)
        if m and m.group(1) in start:
            span[m.group(1)] = (start[m.group(1)], t)
    return span


def failed_arms(leg):
    return sorted({re.match(r'ARM FAIL (\S+)', m).group(1) for _, m in events(leg) if m.startswith('ARM FAIL')})


def bench_rows(leg, model, backend):
    rows = []
    for p in sorted((RAW / leg).glob(f'bench_{model}_{backend}_p*.jsonl')):
        tag = p.stem.replace('bench_', '')
        for line in p.read_text(encoding='utf-8', errors='replace').splitlines():
            line = line.strip()
            if line.startswith('{'):
                r = json.loads(line)
                r['_tag'] = tag
                rows.append(r)
    return rows


def _series_windows(leg):
    """[(utc, shared MiB)] for the busiest adapter, from typeperf's local-time CSV."""
    p = RAW / leg / 'gpumem_1hz.csv'
    if not p.exists():
        return []
    with p.open(encoding='utf-8', errors='replace', newline='') as f:
        rd = list(csv.reader(f))
    if len(rd) < 3:
        return []
    hdr = rd[0]
    ded = [i for i, h in enumerate(hdr) if h.endswith('\\Dedicated Usage')]
    sha = [i for i, h in enumerate(hdr) if h.endswith('\\Shared Usage')]

    def num(x):
        try:
            return float(x)
        except ValueError:
            return 0.0
    best = max(ded, key=lambda i: max(num(r[i]) for r in rd[1:] if len(r) > i))
    inst = hdr[best].rsplit('\\', 1)[0]
    shcol = next(i for i in sha if hdr[i].rsplit('\\', 1)[0] == inst)
    offset = None
    for line in (RAW / leg / 'env.txt').read_text(encoding='utf-8', errors='replace').splitlines():
        if line.startswith('utc_offset_minutes:'):
            offset = float(line.split(':', 1)[1].split()[0])
    if offset is None:
        return []
    out = []
    for r in rd[1:]:
        if len(r) <= shcol:
            continue
        try:
            loc = datetime.strptime(r[0], '%m/%d/%Y %H:%M:%S.%f')
        except ValueError:
            continue
        out.append(((loc - timedelta(minutes=offset)).replace(tzinfo=timezone.utc), num(r[shcol]) / 1048576.0))
    return out


def _series_linux(leg):
    """[(utc, GTT used MiB)] from the 1 Hz sysfs sampler."""
    p = RAW / leg / 'gpu_1hz.csv'
    if not p.exists():
        return []
    out = []
    with p.open(encoding='utf-8', errors='replace', newline='') as f:
        for r in csv.DictReader(f):
            t = parse_ts(r.get('utc', ''))
            try:
                out.append((t, float(r['gtt_used_mib'])))
            except (KeyError, TypeError, ValueError):
                pass
    return [x for x in out if x[0] is not None]


def spill(leg):
    """{tag: MiB above the pre-leg baseline at the arm's peak}. Baseline = median level before the FIRST arm
    starts, so an arm that begins while memory is already spilled is still caught (a per-arm baseline would not)."""
    series = _series_windows(leg) if leg.startswith('W') else _series_linux(leg)
    arms = arm_windows(leg)
    if not series or not arms:
        return {}
    first = min(a for a, _ in arms.values() if a is not None)
    pre = [v for t, v in series if t < first]
    base = statistics.median(pre) if pre else series[0][1]
    out = {}
    for tag, (a, b) in arms.items():
        during = [v for t, v in series if a <= t <= b + timedelta(seconds=2)]
        if during:
            out[tag] = round(max(during) - base, 1)
    return out


def median_ts(rows, n_prompt, n_gen, depth):
    xs = []
    for r in rows:
        if r.get('n_prompt') == n_prompt and r.get('n_gen') == n_gen and r.get('n_depth', 0) == depth:
            xs.extend(r.get('samples_ts') or [r.get('avg_ts')])
    return (statistics.median(xs), len(xs)) if xs else (None, 0)


def ppl(leg, model, backend):
    for name in (f'ppl_{model}_{backend}_ppl.log', f'ppl_{model}_{backend}_ppl.out.txt'):
        p = RAW / leg / name
        if p.exists():
            m = re.findall(r'Final estimate: PPL = ([0-9.]+)', p.read_text(encoding='utf-8', errors='replace'))
            if m:
                return float(m[-1])
    return None


def main():
    legs = [l for l in LEGS if (RAW / l).exists()]
    spills = {l: spill(l) for l in legs}  # Windows: shared usage; Linux: GTT used
    res = {'legs': legs, 'failed_arms': {l: failed_arms(l) for l in legs}, 'spill_mib': spills, 'cells': [], 'ppl': []}
    for m in MODELS:
        for b in BACKENDS:
            rows = {l: bench_rows(l, m, b) for l in legs}
            spilled = [f'{l}:{t}' for l in legs for t, v in spills[l].items() if re.fullmatch(f'{m}_{b}_p[0-9]+', t) and v > SPILL_MIB]  # bench passes only; *_ppl arms feed no speed cell
            for depth in DEPTHS:
                for name, n_prompt, n_gen in TESTS:
                    v = {l: median_ts(rows[l], n_prompt, n_gen, depth) for l in legs}
                    cell = {'model': m, 'backend': b, 'test': name, 'depth': depth,
                            'primary': depth == 0, **{l: v[l][0] for l in legs}, 'n': {l: v[l][1] for l in legs}}
                    L1, W1, L2 = v.get('L1', (None,))[0], v.get('W1', (None,))[0], v.get('L2', (None,))[0]
                    if L1 and L2:
                        lm = (L1 + L2) / 2
                        cell['drift'] = abs(L2 - L1) / lm
                        if W1:
                            cell['ratio'] = W1 / lm
                            band = max(0.03, 2 * cell['drift'])
                            if cell['drift'] > 0.05:
                                cell['verdict'] = 'VOID (Linux drift > 5%)'
                            elif spilled:
                                cell['verdict'] = 'SPILLED: ' + ','.join(spilled)
                            elif abs(cell['ratio'] - 1) > band:
                                cell['verdict'] = 'Windows faster' if cell['ratio'] > 1 else 'Windows slower'
                            else:
                                cell['verdict'] = 'no difference resolved'
                            cell['band'] = band
                    res['cells'].append(cell)
            p = {l: ppl(l, m, b) for l in legs}
            res['ppl'].append({'model': m, 'backend': b, **p})
    # PPL comparisons. Tolerance (Addendum 1): max(0.5%, that model's Linux VK-vs-HIP gap), because on Gemma 4
    # an ordinary numeric-path change moves raw-text PPL by several percent. The original 0.5% rule is reported too.
    for m in MODELS:
        pv = {(r['backend'], l): r.get(l) for r in res['ppl'] if r['model'] == m for l in legs}
        gaps = [abs(pv[('vk', l)] - pv[('hip', l)]) / pv[('hip', l)] for l in ('L1', 'L2')
                if pv.get(('vk', l)) and pv.get(('hip', l))]
        tol = max(0.005, statistics.mean(gaps)) if gaps else 0.005
        for b in BACKENDS:
            lx = [pv.get((b, l)) for l in ('L1', 'L2') if pv.get((b, l))]
            w = pv.get((b, 'W1'))
            if lx and w:
                lm = sum(lx) / len(lx)
                d = abs(w - lm) / lm
                res.setdefault('ppl_cross_os', []).append({'model': m, 'backend': b, 'rel_diff': (w - lm) / lm,
                                                           'tolerance': tol, 'agree': d <= tol,
                                                           'agree_original_0.5pct': d <= 0.005})
        for l in legs:
            a, c = pv.get(('vk', l)), pv.get(('hip', l))
            if a and c:
                res.setdefault('ppl_cross_backend', []).append({'model': m, 'leg': l, 'rel_diff_vk_vs_hip': (a - c) / c})
    (RAW / 'analysis.json').write_text(json.dumps(res, indent=1, default=str))
    # markdown table
    lines = ['| model | backend | test | depth | L1 | W1 | L2 | drift | W/L | verdict |', '|---|---|---|---|---|---|---|---|---|---|']
    for c in res['cells']:
        f = lambda x: f'{x:.1f}' if isinstance(x, float) else '-'
        lines.append(f"| {c['model']} | {c['backend']} | {c['test']} | {c['depth']} | {f(c.get('L1'))} | {f(c.get('W1'))} | "
                     f"{f(c.get('L2'))} | {c['drift']*100:.1f}% | {c['ratio']:.3f} | {c.get('verdict','-')} |"
                     if 'ratio' in c else
                     f"| {c['model']} | {c['backend']} | {c['test']} | {c['depth']} | {f(c.get('L1'))} | {f(c.get('W1'))} | {f(c.get('L2'))} | - | - | incomplete |")
    (RAW / 'analysis.md').write_text('\n'.join(lines) + '\n')
    print('\n'.join(lines))
    print('failed arms:', res['failed_arms'])
    print('spill (MiB above pre-leg baseline, per arm):', spills)
    print('ppl:', json.dumps(res['ppl']))
    print('ppl cross-OS:', json.dumps(res.get('ppl_cross_os', [])))


if __name__ == '__main__':
    sys.exit(main())
