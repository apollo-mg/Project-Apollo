import re
from scipy.stats import spearmanr
import numpy as np
rows=[]
for l in open('/mnt/TG_2TB/Projects/Apollo/data/receipts/file-rounds/bits_by_layer.txt'):
    m=re.match(r'(\S+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([+-][\d.]+)\s+([+-]\d+)\s+(\S+)\s+(\d+)',l)
    if m: rows.append((m[1],float(m[2]),float(m[7]),int(m[8]),int(m[10])))
low=[r for r in rows if r[1]<5]
f=lambda rs:(len(rs),round(spearmanr([r[1] for r in rs],[r[2] for r in rs])[0],2),round(spearmanr([r[1] for r in rs],[r[2] for r in rs])[1],3))
print('all <5',f(low)); print('3.3-4.2',f([r for r in low if r[1]>=3.3]),[ (r[0],r[1],r[2]) for r in low if r[1]>=3.3]); print('2.9-3.7',f([r for r in low if 2.9<=r[1]<=3.7])); print('<3.2',f([r for r in low if r[1]<3.2]))
print('chunks vs facts',spearmanr([r[4] for r in low],[r[2] for r in low])); print('bits vs invented-declined',spearmanr([r[1] for r in low],[r[3] for r in low])); print('chunks vs declined',spearmanr([r[4] for r in low],[r[3] for r in low]))
x=np.array([r[1] for r in low]);y=np.array([r[2] for r in low]); b=np.polyfit(np.log(x),y,2); res=y-np.polyval(b,np.log(x)); print('residual sd around smooth curve',res.std(ddof=3).round(2)); 
for r,e in sorted(zip(low,res),key=lambda t:t[1]): print(r[0],r[1],r[2],'resid',round(e,1),'chunks',r[4])
