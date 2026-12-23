import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py')
sys.path.insert(0,'SCRATCH/imx_review')
from gguf import GGUFReader
import os,json,itertools,collections
from math import comb
M="/mnt/TG_2TB/AI/Models"
F={"AP2S":f"{M}/ap/Qwen3.8-27B-AP-IQ2_S.gguf","GSQ2S":f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ2_S-mtp.gguf","AP3S":f"{M}/ap/Qwen3.8-27B-AP-IQ3_S.gguf","GSQ3S":f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ3_S-mtp.gguf","AP3XXS":f"{M}/ap/Qwen3.8-27B-AP-IQ3_XXS.gguf","GSQ3XXS":f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ3_XXS-mtp.gguf"}
ty={}
for a,f in F.items():
    if not os.path.exists(f): print('absent',f); continue
    r=GGUFReader(f); ty[a]={t.name:t.tensor_type.name for t in r.tensors}
    print(a,len(ty[a]),{k:v.contents() for k,v in r.fields.items() if 'imatrix' in k}, r.fields['general.name'].contents() if 'general.name' in r.fields else '')
for x,y in (("AP2S","GSQ2S"),("AP3S","GSQ3S"),("AP3XXS","GSQ3XXS")):
    if x in ty and y in ty:
        k=set(ty[x])&set(ty[y]); d=[n for n in k if ty[x][n]!=ty[y][n]]
        print(x,y,'common',len(k),'only one side',len(set(ty[x])^set(ty[y])),'type differs',len(d),d[:6])
R='/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/raw/main_'
def mc(b,c):
    n=b+c;k=min(b,c); return min(1,2*sum(comb(n,i) for i in range(k+1))/2**n) if n else 1
for x,y in (("AP2S","GSQ2S"),("AP3S","GSQ3S")):
    A={r['id']:r for r in map(json.loads,open(R+x+'.jsonl')) if not r.get('header')}
    B={r['id']:r for r in map(json.loads,open(R+y+'.jsonl')) if not r.get('header')}
    for arm,g in (('H','CORRECT'),('U','ABSTAINED')):
        ids=[i for i in A if A[i]['arm']==arm]
        b=sum(A[i]['grade']==g and B[i]['grade']!=g for i in ids); c=sum(A[i]['grade']!=g and B[i]['grade']==g for i in ids)
        print(x,y,arm,'only first',b,'only second',c,'p',round(mc(b,c),3))
