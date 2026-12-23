import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py')
import numpy as np, collections, re
from gguf import GGUFReader
D='/mnt/TG_2TB/AI/Models/Qwen 3.8/27B/'
im=GGUFReader(D+'bf16/bartowski-Qwen3.8-27B-imatrix.gguf')
for k,f in im.fields.items():
    if k.startswith('imatrix') or k.startswith('general'): print(k,f.contents() if hasattr(f,'contents') else '')
names={t.name for t in im.tensors}
ent={n[:-len('.in_sum2')] for n in names if n.endswith('.in_sum2')}
print('imatrix entries',len(ent))
T={}
for s in ('00001','00002'):
    r=GGUFReader(D+f'bf16/Qwen3.8-27B-bf16-{s}-of-00002.gguf')
    for t in r.tensors: T[t.name]=t
print('model tensors',len(T))
c=collections.Counter()
for n,t in T.items():
    m=re.sub(r'blk\.\d+','blk.N',n); c[(m,tuple(int(x) for x in t.shape),t.tensor_type.name)]+=1
for k,v in sorted(c.items(),key=lambda x:x[0][0]): 
    nm=k[0]; cov=sum(1 for n in T if re.sub(r'blk\.\d+','blk.N',n)==nm and n in ent)
    print(v,k,'imatrix covers',cov)
