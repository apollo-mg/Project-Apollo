import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'SCRATCH/imx_review')
import io,contextlib,itertools,collections
with contextlib.redirect_stdout(io.StringIO()):
    from pw import *
F={a:{i:grade(r['gold'],' '.join(r['response'].split()[:25]),25,None)[0]=='CORRECT' for i,r in d.items()} for a,d in arms.items()}
L2={a:{i:v=='CORRECT' for i,v in d.items()} for a,d in L.items()}
S2={a:{i:v=='CORRECT' for i,v in d.items()} for a,d in V.items()}
tier={i:r['tier'] for i,r in arms['S6'].items()}
for nm,W in (('strict',S2),('first25',F),('anywhere',L2)):
    print(nm,{a:round(sum(W[a].values())/7.14,1) for a in W})
    for x,y in (('S6','U6'),('S6','U4x'),('S6','U4s'),('U6','U4x'),('U4x','U4s')):
        b=[i for i in W[x] if W[x][i] and not W[y][i]]; c=[i for i in W[x] if W[y][i] and not W[x][i]]
        print('  ',x,y,len(b),len(c),f'{(len(c)-len(b))/7.14:+.1f} pt p={mc(len(b),len(c)):.3f}','disc by tier',dict(sorted(collections.Counter(tier[i] for i in b+c).items())))
