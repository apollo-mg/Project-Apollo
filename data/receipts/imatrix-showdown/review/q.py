import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py')
import numpy as np, ctypes as C, time
from gguf import GGUFReader
G=C.CDLL('/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/build_cpu/bin/libggml-base.so')
FP=C.POINTER(C.c_float)
G.ggml_quantize_chunk.restype=C.c_size_t
G.ggml_quantize_chunk.argtypes=[C.c_int,FP,C.c_void_p,C.c_int64,C.c_int64,C.c_int64,FP]
G.ggml_row_size.restype=C.c_size_t; G.ggml_row_size.argtypes=[C.c_int,C.c_int64]
TY={'IQ3_S':(26,'dequantize_row_iq3_s'),'Q3_K':(11,'dequantize_row_q3_K'),'Q2_K':(10,'dequantize_row_q2_K'),'IQ4_XS':(30,'dequantize_row_iq4_xs'),'IQ3_XXS':(18,'dequantize_row_iq3_xxs'),'Q8_0':(8,'dequantize_row_q8_0')}
import gguf
for k in TY: TY[k]=(int(getattr(gguf.GGMLQuantizationType,k)),TY[k][1])
def qdq(x,ty,imp=None):
    t,dn=TY[ty]; nr,nc=x.shape; x=np.ascontiguousarray(x,np.float32)
    buf=C.create_string_buffer(G.ggml_row_size(t,nc)*nr)
    p=None if imp is None else np.ascontiguousarray(imp,np.float32).ctypes.data_as(FP)
    G.ggml_quantize_chunk(t,x.ctypes.data_as(FP),buf,0,nr,nc,p)
    out=np.empty_like(x); f=getattr(G,dn); f.argtypes=[C.c_void_p,FP,C.c_int64]; f.restype=None
    f(buf,out.ctypes.data_as(FP),nr*nc); return out
D='/mnt/TG_2TB/AI/Models/Qwen 3.8/27B/bf16/'
im={t.name:t for t in GGUFReader(D+'bartowski-Qwen3.8-27B-imatrix.gguf').tensors}
T={}
for s in ('00001','00002'):
    for t in GGUFReader(D+f'Qwen3.8-27B-bf16-{s}-of-00002.gguf').tensors: T[t.name]=t
def rows(name,n,seed=0):
    t=T[name]; nc,nr=int(t.shape[0]),int(t.shape[1])
    raw=t.data.reshape(nr,nc*2).view(np.uint16) if t.data.dtype==np.uint8 else t.data.reshape(nr,nc)
    idx=np.sort(np.random.default_rng(seed).choice(nr,min(n,nr),replace=False))
    return (raw[idx].astype(np.uint32)<<16).view(np.float32).reshape(len(idx),nc)
def imp(name):
    v=np.array(im[name+'.in_sum2'].data,dtype=np.float64).ravel(); c=float(np.array(im[name+'.counts'].data).ravel()[0]); return v/c
if __name__=='__main__':
    TYS=('IQ3_XXS',)
    kinds=['ffn_down','ffn_gate','ffn_up','attn_output','attn_q','attn_k','attn_v','attn_qkv','ssm_out','attn_gate','ssm_alpha','ssm_beta']
    rng=np.random.default_rng(1); acc={}
    print('tensor | top1% share of importance, max/median || rel. importance-weighted err: N FLAT IMX SHUF  || plain rel err: N FLAT IMX SHUF')
    for ty in TYS:
        for k in kinds:
            for L in (3,7,16,30,45,60):
                n=f'blk.{L}.{k}.weight'
                if n not in T: continue
                x=rows(n,48); w=imp(n); s=rng.permutation(w)
                e0=(w*(x**2)).sum(); p0=(x**2).sum()
                r=[]
                for q in (None,np.ones_like(w),w,s):
                    d=(qdq(x,ty,q)-x).astype(np.float64)**2
                    r+= [(w*d).sum()/e0, d.sum()/p0]
                acc.setdefault((ty,k),[]).append(r)
                if ty=='IQ3_S' and L in(7,16,30):
                    so=np.sort(w)[::-1]; 
                    print(f'{n:28s} top1%={so[:max(1,len(so)//100)].sum()/so.sum():.2f} max/med={so[0]/np.median(so):.0f} || '+' '.join(f'{v:.4f}' for v in r[0::2])+' || '+' '.join(f'{v:.4f}' for v in r[1::2]))
    print('\nmean over layers, ratio to FLAT: weighted err N/FLAT, IMX/FLAT, SHUF/FLAT | plain N/FLAT, IMX/FLAT, SHUF/FLAT | abs weighted FLAT')
    for (ty,k),v in acc.items():
        a=np.array(v); g=lambda i,j: np.exp(np.mean(np.log(a[:,i]/a[:,j])))
        print(f'{ty:7s}{k:12s} {g(0,2):.3f} {g(4,2):.3f} {g(6,2):.3f} | {g(1,3):.3f} {g(5,3):.3f} {g(7,3):.3f} | {a[:,2].mean():.4f}')
    for ty in TYS:
        a=np.array([np.array(v) for (t,k),v in acc.items() if t==ty for v in [v]],dtype=object)
        a=np.vstack([np.array(v) for (t,k),v in acc.items() if t==ty]); g=lambda i,j: np.exp(np.mean(np.log(a[:,i]/a[:,j])))
        print(f'ALL {ty:7s} weighted N/FLAT {g(0,2):.3f} IMX/FLAT {g(4,2):.3f} SHUF/FLAT {g(6,2):.3f} N/IMX {g(0,4):.3f} | plain N/FLAT {g(1,3):.3f} IMX/FLAT {g(5,3):.3f} SHUF/FLAT {g(7,3):.3f} | geo-mean weighted err: N {np.exp(np.log(a[:,0]).mean()):.4f} FLAT {np.exp(np.log(a[:,2]).mean()):.4f} IMX {np.exp(np.log(a[:,4]).mean()):.4f} SHUF {np.exp(np.log(a[:,6]).mean()):.4f}')
