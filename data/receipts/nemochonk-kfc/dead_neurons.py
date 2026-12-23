"""Read-only: HTTP range reads of sampled expert matrices from mistralai/NemoChonk-Nano-95B-A7B-Preview (MXFP4, as released); size of every neuron on both sides of the squared ReLU. Nothing is saved but one name list."""
# read-only: range reads of a few expert matrices from mistralai's original weights; nothing is saved
import json,struct,urllib.request,re,random,sys
import numpy as np
from concurrent.futures import ThreadPoolExecutor
R='https://huggingface.co/mistralai/NemoChonk-Nano-95B-A7B-Preview/resolve/main/'
def get(u,a=None,b=None): return urllib.request.urlopen(urllib.request.Request(u,headers={} if a is None else {'Range':f'bytes={a}-{b}'}),timeout=60).read()
T=[f['path'] for f in json.load(urllib.request.urlopen('https://huggingface.co/api/models/mistralai/NemoChonk-Nano-95B-A7B-Preview/tree/main',timeout=30)) if f['path'].endswith('.json')]; print(T)
W=json.loads(get(R+'consolidated.safetensors.index.json'))['weight_map']; ex=[k for k in W if 'experts' in k]; print(len(W),ex[:4], sorted({re.sub(r'\d+','N',k) for k in ex}))
H={}
def head(f):
    if f not in H:
        n=struct.unpack('<Q',get(R+f,0,7))[0]; H[f]=(json.loads(get(R+f,8,7+n)),8+n)
    return H[f]
k=ex[0]; h,b=head(W[k]); print(k,h[k])
print('----')
L=sorted({int(m[1]) for k in W if (m:=re.match(r'layers\.(\d+)\.experts\.\d+\.w1\.weight$',k))}); NE=len({k for k in W if re.match(rf'layers\.{L[0]}\.experts\.\d+\.w1\.weight$',k)}); print('MoE layers',len(L),L[:3],L[-1],'experts',NE)
rng=random.Random(7); jobs=[(l,e) for l in L for e in sorted(rng.sample(range(NE),5))]
with ThreadPoolExecutor(8) as ex_: list(ex_.map(head,sorted({W[f'layers.{l}.experts.{e}.{w}.weight'] for l,e in jobs for w in('w1','w2')})))
def ten(k):
    h,b=head(W[k]); i=h[k]; a,z=i['data_offsets']; return np.frombuffer(get(R+W[k],b+a,b+z-1),dtype={'U8':np.uint8,'I8':np.uint8,'F32':np.float32,'BF16':np.uint16,'F16':np.float16}[i['dtype']]).reshape(i['shape']),i
k=f'layers.{L[0]}.experts.0.'; print({n:head(W[k+n])[0][k+n] for n in ('w1.weight','w1.weight_scale','w2.weight','w2.weight_scale')})
V=np.array([0,.5,1,1.5,2,3,4,6]*2)
def one(j):
    l,e=j; p=f'layers.{l}.experts.{e}.'; o={}
    for w in('w1','w2'):
        q,_=ten(p+w+'.weight'); s,si=ten(p+w+'.weight_scale'); s=s.reshape(q.shape[0],-1); s=(s.astype(np.uint32)<<16).view(np.float32) if si['dtype']=='BF16' else np.ldexp(1.0,s.astype(int)-127) if si['dtype'] in('U8','I8') else s.astype(np.float64)
        v=np.stack([V[q&7],V[(q>>4)&7]],-1).reshape(q.shape[0],-1)*np.repeat(s,2*q.shape[1]//s.shape[1],1); o[w]=v
    n1=np.sqrt((o['w1']**2).mean(1)); n2=np.sqrt((o['w2']**2).mean(0)); assert len(n1)==len(n2),(o['w1'].shape,o['w2'].shape); return l,n1,n2
with ThreadPoolExecutor(10) as ex_: Rr=list(ex_.map(one,jobs))
f=lambda x:round(100*float(np.mean(x)),1); a=np.concatenate([r[1] for r in Rr]); b=np.concatenate([r[2] for r in Rr]); print('neurons sampled',len(a),'| w1 (in) below 1e-4:',f(a<1e-4),'% | w2 (out) below 1e-4:',f(b<1e-4),'% | exact 0: w1',f(a==0),'w2',f(b==0),'| both',f((a<1e-4)&(b<1e-4)),'| typical live size w1',round(float(np.median(a)),4),'w2',round(float(np.median(b)),4))
print('w2 size percentiles 1,5,10,16,20,25,50:',[float(f'{x:.2g}') for x in np.percentile(b,[1,5,10,16,20,25,50])]); print('of the neurons with dead w2, w1 still alive:',f(a[b<1e-4]>=1e-4) if (b<1e-4).any() else None)
print('dead w2 % by layer:',{l:f(np.concatenate([r[2] for r in Rr if r[0]==l])<1e-4) for l in L})
