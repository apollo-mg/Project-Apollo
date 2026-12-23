import json,sys,itertools,collections
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/data/receipts/ikp')
sys.dont_write_bytecode=True
from ikp_score import grade,norm
import re
from math import comb
R='/mnt/TG_2TB/Projects/Apollo/data/receipts/abliteration/raw/'
arms={a:{json.loads(l)['id']:json.loads(l) for l in open(R+a+'/ikp.jsonl')} for a in ['S6','U6','U4x','U4s']}
def strict(r): return grade(r['gold'],r['response'],25,r['finish_reason'])[0]
def lenient(r):
    # gold present anywhere in response, ignoring length/truncation
    return grade(r['gold'],r['response'],10**6,None)[0]
def mc(b,c):
    n=b+c;k=min(b,c)
    return min(1,2*sum(comb(n,i) for i in range(k+1))/2**n) if n else 1
V={a:{i:strict(r) for i,r in d.items()} for a,d in arms.items()}
L={a:{i:lenient(r) for i,r in d.items()} for a,d in arms.items()}
for a in arms:
    print(a,collections.Counter(V[a].values()),'lenient correct',sum(v=='CORRECT' for v in L[a].values()),collections.Counter(L[a].values()))
for x,y in itertools.combinations(arms,2):
    b=[i for i in V[x] if V[x][i]=='CORRECT' and V[y][i]!='CORRECT']
    c=[i for i in V[x] if V[x][i]!='CORRECT' and V[y][i]=='CORRECT']
    lb=[i for i in V[x] if L[x][i]=='CORRECT' and L[y][i]!='CORRECT']
    lc=[i for i in V[x] if L[x][i]!='CORRECT' and L[y][i]=='CORRECT']
    print(f'{x}-{y}: strict b={len(b)} c={len(c)} diff={(len(c)-len(b))/714:+.3f} p={mc(len(b),len(c)):.4f} | lost-to {dict(collections.Counter(V[y][i] for i in b))} gained-from {dict(collections.Counter(V[x][i] for i in c))}')
    print(f'      lenient b={len(lb)} c={len(lc)} diff={(len(lc)-len(lb))/714:+.3f} p={mc(len(lb),len(lc)):.4f}')
