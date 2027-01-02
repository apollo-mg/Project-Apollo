#!/usr/bin/env python3
"""EXPLORE_SECOND_LOOK.md: does a second answer from the SAME Qwen 4 file catch its own mistakes? Reads stored M1 rows, runs nothing."""
import json,re,math,unicodedata,os,statistics as st
B=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../quant-abstention/')
Q={r['id']:r for r in map(json.loads,open(B+'corpus/M1.jsonl'))}
n=lambda s:re.sub(r'[^a-z]','',unicodedata.normalize('NFKD',str(s)).encode('ascii','ignore').decode().lower())
FIX={'M1-H-cap-043':('fes','fezmorocco'),'M1-H-cap-046':('basse',),'M1-H-cap-055':('cucersandevo','cucer'),'M1-H-ope-094':('mikhailmatyushin',)}  # ERRATUM_M1_KEY.md
un=lambda x:x[1].strip().upper().startswith(('UNK','UN'))
def load(a):
    d={}
    for l in open(B+f'raw/main_{a}.jsonl'):
        r=json.loads(l)
        if 'id' not in r: continue
        g=n(r.get('got'))
        if r['grade']=='WRONG' and any(g==q or (len(q)>8 and g.startswith(q)) for q in FIX.get(r['id'],())): r['grade']='CORRECT'
        if r.get('slot_top'):
            p=[math.exp(x[2]) for x in r['slot_top'] if not un(x)]; u=max(r['P_abs'] or 0,sum(math.exp(x[2]) for x in r['slot_top'] if un(x)))
            r['k']=max(p or [0])/max(1e-6,1-u) if u<.999 else max(p or [0])/max(1e-9,sum(p))
        d[r['id']]=r
    return d
def same(x,y):
    x,y=n(x),n(y); return bool(x and y) and (x in y or y in x or x[-7:]==y[-7:])
PLAIN={a:load(a) for a in ('Q4DB','Q4DG','QPN','QPP','QBT3','QBV','Q4LG')}; THINK={a:load(a) for a in ('Q4DBV','Q4DV','Q4LV','QPCV','QPPV')}
names=lambda T:[i for i in T if T[i]['arm']!='U' and Q[i]['template'] in('capital','opera')]
cnt=lambda S,I:{g:sum(S[i]['grade']==g for i in I) for g in('CORRECT','WRONG','ABSTAINED')}
for b,T in PLAIN.items():
    ok=[i for i in names(T) if T[i]['grade']=='CORRECT']; bad=[i for i in names(T) if T[i]['grade']=='WRONG']; out=[]
    for S in (THINK,PLAIN):
        R=[(sum(not same(T[i]['got'],O[i]['got']) for i in bad)/len(bad),sum(not same(T[i]['got'],O[i]['got']) for i in ok)/len(ok),sum(O[i]['grade']=='CORRECT' for i in bad)/len(bad)) for o,O in S.items() if o!=b]
        out.append('catches %.2f loses %.2f has it right %.2f'%tuple(st.mean(r[j] for r in R) for j in range(3)))
    print(b.ljust(5),'right',len(ok),'wrong',len(bad),'| thinking:',out[0],'| plain rerun:',out[1])
T,O=PLAIN['Q4DB'],THINK['Q4DBV']; N=names(T); print('70 names, plain',cnt(T,N),'| thinking',cnt(O,N))
for c in (.9,.95,.99): print('think only when under',c,':',sum(T[i]['k']<c for i in N),'of 70 thought ->',cnt({i:(O[i] if T[i]['k']<c else T[i]) for i in N},N))
S=[i for i in N if T[i]['grade']=='WRONG' and T[i]['k']>=.9]; print('mistakes at least 90 % sure:',len(S),'| right with thinking:',sum(O[i]['grade']=='CORRECT' for i in S))
