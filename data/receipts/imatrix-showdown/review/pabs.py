import json,itertools,numpy as np
R='/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_'
M={a:{r['id']:r for r in map(json.loads,open(R+a+'.jsonl')) if not r.get('header')} for a in ('UD3XXS','AD3XXS','AP3S','GSQ3S','AD3S','AP2S','GSQ2S')}
k=[x for x in next(iter(M['AP3S'].values())) ]; print(k)
key=next((x for x in k if x.lower() in('p_abs','pabs')),None); print(key)
if key:
  for arm in 'HU':
    s=[]
    for x,y in itertools.combinations(('UD3XXS','AD3XXS','AP3S','GSQ3S','AD3S'),2):
        d=np.array([M[y][i][key]-M[x][i][key] for i in M[x] if M[x][i]['arm']==arm and M[x][i][key] is not None and M[y][i][key] is not None]); s.append(d.std(ddof=1)/np.sqrt(len(d)))
    print(arm,'mean paired SE',np.mean(s).round(4),'MDD80',(2.8*np.mean(s)).round(3))
    d=np.array([M['GSQ2S'][i][key]-M['AP2S'][i][key] for i in M['AP2S'] if M['AP2S'][i]['arm']==arm]); print('  AP2S->GSQ2S',d.mean().round(3),'+/-',(1.96*d.std(ddof=1)/np.sqrt(len(d))).round(3))
