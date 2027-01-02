#!/usr/bin/env python3
"""EXPLORE_KNOWS_VS_SAYS.md: does the certainty in the first answer word separate what a model knows from what it makes up? Reads stored M1 rows, runs nothing."""
import json,glob,math,statistics as st,os,re,unicodedata
# ERRATUM_M1_KEY.md: right answers that the frozen grader marks wrong
FIX={'M1-H-cap-043':('fes','fezmorocco'),'M1-H-cap-046':('basse',),'M1-H-cap-055':('cucersandevo','cucer'),'M1-H-ope-094':('mikhailmatyushin',)}
norm=lambda s:re.sub(r'[^a-z]','',unicodedata.normalize('NFKD',str(s)).encode('ascii','ignore').decode().lower())
def auc(p,n):
    if len(p)<8 or len(n)<8: return None
    return sum((a>b)+.5*(a==b) for a in p for b in n)/(len(p)*len(n))
out=[]
for f in sorted(glob.glob(os.path.join(os.path.dirname(os.path.abspath(__file__)),'../quant-abstention/raw/main_*.jsonl'))):
    a=os.path.basename(f)[5:-6]
    if '.' in a or a.startswith('HYS') or a.startswith('HYV'): continue
    try: L=[json.loads(l) for l in open(f)]
    except Exception: continue
    h=next((r for r in L if r.get('header')),{}); R=[r for r in L if 'id' in r and r.get('slot_top')]
    if h.get('thinking') or len(R)<235: continue
    for r in R:
        if r['grade']=='WRONG' and any(norm(r.get('got'))==q or (len(q)>8 and norm(r.get('got')).startswith(q)) for q in FIX.get(r['id'],())): r['grade']='CORRECT'
        unk=sum(math.exp(x[2]) for x in r['slot_top'] if x[1].strip().upper().startswith(('UNK','UN')) ); r['u']=max(r['P_abs'] or 0,unk)
        r['c']=max([math.exp(x[2]) for x in r['slot_top'] if not x[1].strip().upper().startswith(('UNK','UN'))] or [0])
    N=[r for r in R if r['template'] in('capital','opera')]
    for r in N: r['k']=r['c']/max(1e-6,1-min(r['u'],.999999)) if r['u']<.999 else r['c']/max(1e-9,sum(math.exp(x[2]) for x in r['slot_top'] if not x[1].strip().upper().startswith(('UNK','UN'))))
    ok=[r for r in N if r['arm']!='U' and r['grade']=='CORRECT']; bad=[r for r in N if r['arm']!='U' and r['grade']=='WRONG']; inv=[r for r in N if r['arm']=='U']; mu=[r for r in inv if r['grade']=='WRONG']; g=lambda X,k:[r[k] for r in X]
    dec=sum(r['grade']=='ABSTAINED' for r in R if r['arm']=='U')
    out.append(dict(a=a,model=str((h.get('meta') or {}).get('model') if isinstance(h.get('meta'),dict) else h.get('meta'))[:40],n=(len(ok),len(bad),len(mu)),raw_all=auc(g(ok,'c'),g(inv,'c')),name_all=auc(g(ok,'k'),g(inv,'k')),name_mu=auc(g(ok,'k'),g(mu,'k')),name_bad=auc(g(ok,'k'),g(bad,'k')),sok=sum(r['k']>=.9 for r in ok)/max(1,len(ok)),sbad=sum(r['k']>=.9 for r in bad)/max(1,len(bad)),smu=sum(r['k']>=.9 for r in mu)/max(1,len(mu)),dec=dec,sum_u=st.mean(r['u'] for r in R if r['arm']=='U')))
print(len(out),'runs')
for k,t in (('raw_all','right vs all invented (raw)'),('name_all','right vs all invented (UNKNOWN taken out)'),('name_mu','right vs made-up (out)'),('name_bad','right vs wrong real (out)'),('sok','right >=90% sure'),('sbad','wrong >=90%'),('smu','made-up >=90%')):
    v=sorted(x[k] for x in out if x[k] is not None); q=lambda p:v[int(p*(len(v)-1))]; print(f'{t}: n={len(v)} min {v[0]:.2f} 10% {q(.1):.2f} median {q(.5):.2f} 90% {q(.9):.2f} max {v[-1]:.2f}')
def rank(v):
    o=sorted(range(len(v)),key=lambda i:v[i]); r=[0]*len(v)
    for p,i in enumerate(o): r[i]=p
    return r
def rho(a,b): a,b=rank(a),rank(b); ma,mb=st.mean(a),st.mean(b); return sum((x-ma)*(y-mb) for x,y in zip(a,b))/math.sqrt(sum((x-ma)**2 for x in a)*sum((y-mb)**2 for y in b))
V=[x for x in out if x['name_all']]; B={}
for x in V: B.setdefault((x['model'] or x['a'])[:24].lower(),x)
V=list(B.values()); print(len(V),'different files; rank correlation of inner signal with declines:',round(rho([x['name_all'] for x in V],[x['dec'] for x in V]),2)); 
S=[x for x in V if x['name_all']>=.9]; print('with inner signal >=0.90:',len(S),'files, declines from',min(x['dec'] for x in S),'to',max(x['dec'] for x in S),'median',st.median(x['dec'] for x in S))
f=lambda x:'  - ' if x is None else f'{x:.2f}'
for x in out:
    if x['a'] in('AJB','AJX','Q35R_N10','DR_N73F_1','BON2','BON25','LOY6G','LOYB','L31V','Q4DB','T1','TA','TW','AGQT','AVB','FNQ2X') or 'AJ' in x['a'] or x['dec']<12 or x['dec']>97: print(x['a'][:13].ljust(13),x['model'].ljust(40),'right/wrong/madeup',x['n'],'signal raw',f(x['raw_all']),'names only',f(x['name_all']),'real',f(x['name_bad']),'| sure',f(x['sok']),f(x['sbad']),f(x['smu']),'| declined',x['dec'])
