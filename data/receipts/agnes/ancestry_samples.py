"""Small samples of three published models, compared value by value: Agnes-3.1-Flash, Qwen4-35B-A3B, and Agent-Venus (a stated Qwen 4 fine-tune) beside them.
Reads 128 KB from the middle of each listed tensor over HTTP; needs numpy. Layer map: Agnes 0-15 = 0-15, 16-27 = three times 16-19, 28-47 = 20-39. Samples, not whole files."""
import json,struct,urllib.request,re,sys
from concurrent.futures import ThreadPoolExecutor as P
import numpy as np
R={'a':'Agnes-AI/Agnes-3.1-Flash','q':'Qwen/Qwen4-35B-A3B','v':'inclusionAI/Agent-Venus-35BA3B'}; W={k:json.load(urllib.request.urlopen(f'https://huggingface.co/{r}/raw/main/model.safetensors.index.json',timeout=30))['weight_map'] for k,r in R.items()}; H={}
def get(r,f,a,b):
    for i in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(f'https://huggingface.co/{R[r]}/resolve/main/{f}',headers={'Range':f'bytes={a}-{b-1}'}),timeout=30) as x:
                d=x.read(b-a); assert len(d)==b-a; return d
        except Exception as e: err=e
    raise err
def head(r,f):
    if (r,f) not in H: n=struct.unpack('<Q',get(r,f,0,8))[0]; H[r,f]=(8+n,json.loads(get(r,f,8,8+n)))
    return H[r,f]
def samp(r,t,N=131072):
    f=W[r][t]; o,h=head(r,f); i=h[t]; a,b=i['data_offsets']; m=a+((b-a)//2//4096*4096 if b-a>2*N else 0); d=get(r,f,o+m,o+min(b,m+N))
    if i['dtype'] not in('BF16','F32'): return i,np.frombuffer(d,np.uint8).astype(np.float32)
    return i,(np.frombuffer(d[:len(d)//2*2],np.uint16).astype(np.uint32)<<16).view(np.float32) if i['dtype']=='BF16' else np.frombuffer(d,np.float32)
def cmp(j):
    lab,r1,t1,r2,t2=j
    try:
        i,x=samp(r1,t1); k,y=samp(r2,t2)
        if i['shape']!=k['shape']: return lab,'shapes differ',i['shape'],k['shape']
        x=x.astype(np.float64); y=y.astype(np.float64); ok=np.isfinite(x)&np.isfinite(y); x,y=x[ok],y[ok]
        return lab,'same values %5.1f%%'%(100*np.mean(x==y)),'similarity %.5f'%(x@y/np.sqrt((x@x)*(y@y)+1e-30)),'difference %.4f'%(np.linalg.norm(x-y)/np.linalg.norm(y))
    except Exception as e: return lab,'error',repr(e)[:90]
L='model.language_model.layers.'; m=lambda n: n if n<16 else 16+(n-16)%4 if n<28 else n-8
T=['mlp.experts.7.up_proj.weight','mlp.gate.weight','mlp.shared_expert.up_proj.weight']; T=[t for t in T if L+'5.'+t in W['q']] or [k[len(L+'5.'):] for k in W['q'] if k.startswith(L+'5.mlp')][:3]
J=[]
for n in(0,8,15,16,20,24,27,28,38,47):
    for t in T: J.append((f'Agnes layer {n} vs Qwen layer {m(n)}  {t}','a',L+f'{n}.'+t,'q',L+f'{m(n)}.'+t))
for t in T: J+= [(f'CONTROL wrong layer: Agnes 28 vs Qwen 21  {t}','a',L+'28.'+t,'q',L+'21.'+t),(f'Agnes layer 16 vs its own 20  {t}','a',L+'16.'+t,'a',L+'20.'+t)]+[(f'Venus layer {n} vs Qwen {n}  {t}','v',L+f'{n}.'+t,'q',L+f'{n}.'+t) for n in(8,30)]
for t in ['lm_head.weight','model.language_model.embed_tokens.weight']+[L+f'1.ple.ple_embedding.ngram_embedding.shard_{s}.weight' for s in(0,64,127)]: J+=[(f'Agnes vs Qwen {t}','a',t,'q',t),(f'Venus vs Qwen {t}','v',t,'q',t)]
vis=[k for k in W['q'] if 'visual' in k and k.endswith('weight')]; mt=[k for k in W['q'] if 'mtp' in k and k.endswith('weight')]
for t in vis[10:12]+mt[:3]: J.append((f'Agnes vs Qwen {t}','a',t,'q',t))
fs={(j[1],W[j[1]][j[2]]) for j in J}|{(j[3],W[j[3]][j[4]]) for j in J}
with P(12) as p: list(p.map(lambda x:head(*x),fs)); [print(*r,sep=' | ') for r in p.map(cmp,J)]
