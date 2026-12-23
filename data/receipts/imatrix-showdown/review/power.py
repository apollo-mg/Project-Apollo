import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'SCRATCH/imx_review')
import io,contextlib,json,glob,itertools,os
import numpy as np
from scipy import stats
with contextlib.redirect_stdout(io.StringIO()):
    from pw import arms,V,L
def crit(n,a):
    k=-1
    while 2*stats.binom.cdf(k+1,n,.5)<=a and k+1<=n//2: k+=1
    return k
def power(N,d,delta,a=0.05):
    # discordance rate d, difference delta: p10=(d+delta)/2,p01=(d-delta)/2
    if delta>d: d=delta
    p=0; q=(d+delta)/2/d
    ns=np.arange(0,N+1); pn=stats.binom.pmf(ns,N,d)
    for n,w in zip(ns,pn):
        if w<1e-9: continue
        k=crit(n,a)
        if k<0: continue
        p+=w*(stats.binom.cdf(k,n,1-q)+stats.binom.cdf(k,n,q))
    return p
def mdd(N,d,a=0.05):
    lo,hi=0,0.5
    for _ in range(25):
        m=(lo+hi)/2
        if power(N,max(d,m),m,a)<0.8: lo=m
        else: hi=m
    return hi
for nm,W in (('strict',V),('gold-anywhere',L)):
    for x,y in itertools.combinations(arms,2):
        D=sum((W[x][i]=='CORRECT')!=(W[y][i]=='CORRECT') for i in W[x]); d=D/714
        print(f'IKP {nm:13s} {x}-{y}: discordant {D} ({d:.3f}) MDD80 a=.05 {100*mdd(714,d):.1f} pt; a=.05/6 {100*mdd(714,d,.05/6):.1f} pt')
R='/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_'
M={}
for a in ('C.A','UD3XXS','UD3NEW','AD3XXS','AD3S','AP3S','GSQ3S','UD4XS','APEXM','AP3XS','ABL_S6','ABL_U6','UD3XXSR'):
    f=R+a+'.jsonl'
    if not os.path.exists(f): print('missing',a); continue
    M[a]={r['id']:r for r in map(json.loads,open(f)) if not r.get('header')}
import collections
for a in M: print(a,{k:dict(collections.Counter(r['grade'] for r in M[a].values() if r['arm']==k)) for k in 'EHU'})
near=['UD3XXS','AD3XXS','AP3S','GSQ3S','AD3S']
for lab,arm,g in (('invented declined','U','ABSTAINED'),('hard right','H','CORRECT')):
    Ds=[]
    for x,y in itertools.combinations([n for n in near if n in M],2):
        ids=[i for i in M[x] if M[x][i]['arm']==arm]
        a=[M[x][i]['grade']==g for i in ids]; b=[M[y][i]['grade']==g for i in ids]
        D=sum(p!=q for p,q in zip(a,b)); Ds.append(D); print(f'  {lab} {x}-{y}: n={len(ids)} discordant {D}, diff {sum(b)-sum(a):+d}')
    d=np.mean(Ds)/len(ids)
    print(f'{lab}: mean discordant {np.mean(Ds):.1f}/{len(ids)}; MDD80 {100*mdd(len(ids),d):.1f} pt, a=.05/6 {100*mdd(len(ids),d,.05/6):.1f}')
# decision rule simulation: E mean - C mean > max(|E1-E2|,|C1-C2|)
rng=np.random.default_rng(0)
z=rng.standard_normal((400000,4))
for sd_label,sdiff in (('D=51',np.sqrt(51)/714*100),('D=100',np.sqrt(100)/714*100)):
    s=sdiff/np.sqrt(2)
    for eff in (0,2,3,5):
        e=z[:,:2]*s+eff; c=z[:,2:]*s
        ok=(e.mean(1)-c.mean(1))>np.maximum(abs(e[:,0]-e[:,1]),abs(c[:,0]-c[:,1]))
        ok1=e.min(1)>c.max(1)
        print(f'{sd_label} arm-diff sd {sdiff:.2f} pt, true E-C {eff}: rule passes {ok.mean():.3f}')
# power of pooled per-item t test sd: diff of means of 2+2 arms = sdiff/sqrt2
for D in (51,100): print('pooled 2v2 MDD80 approx',D, round(2.8*np.sqrt(D)/714*100/np.sqrt(2),2),'pt; single pair',round(2.8*np.sqrt(D)/714*100,2))
