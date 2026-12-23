import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'SCRATCH/imx_review')
from q import *
M="/mnt/TG_2TB/AI/Models"
A={t.name:t for t in GGUFReader(f"{M}/ap/Qwen3.8-27B-AP-IQ2_S.gguf").tensors}
B={t.name:t for t in GGUFReader(f"{M}/gsq-rco/Qwen3.8-27B-GSQ-RCO-IQ2_S-mtp.gguf").tensors}
G2=G
def deq(t,ntake):
    ty=t.tensor_type.name; nc=int(t.shape[0]); fn={'IQ4_XS':'iq4_xs','IQ3_XXS':'iq3_xxs','IQ2_XS':'iq2_xs','IQ2_S':'iq2_s','IQ2_XXS':'iq2_xxs','IQ3_S':'iq3_s','Q4_K':'q4_K','Q5_K':'q5_K','Q6_K':'q6_K','Q2_K':'q2_K','Q3_K':'q3_K','IQ1_M':'iq1_m','IQ1_S':'iq1_s','Q8_0':'q8_0'}.get(ty)
    if fn is None: return None
    f=getattr(G2,'dequantize_row_'+fn); f.argtypes=[C.c_void_p,FP,C.c_int64]; f.restype=None
    d=np.ascontiguousarray(t.data[:ntake]); out=np.empty(ntake*nc,np.float32); f(d.ctypes.data_as(C.c_void_p),out.ctypes.data_as(FP),ntake*nc); return out.reshape(ntake,nc)
for n in ('blk.7.ffn_down.weight','blk.16.ffn_gate.weight','blk.30.ffn_up.weight','blk.16.attn_qkv.weight','blk.30.ssm_out.weight','blk.7.attn_q.weight','blk.45.attn_gate.weight'):
    a,b=A[n],B[n]; x=T[n]; nc=int(x.shape[0]); raw=x.data[:32].reshape(32,-1); 
    src=(raw.view(np.uint16).astype(np.uint32)<<16).view(np.float32).reshape(32,nc) if raw.dtype==np.uint8 else (raw.astype(np.uint32)<<16).view(np.float32).reshape(32,nc)
    da,db=deq(a,32),deq(b,32); w=imp(n)
    e=lambda y,ww:(ww*(y-src).astype(float)**2).sum()/(ww*src.astype(float)**2).sum()
    print(n,a.tensor_type.name,'bytes equal %.3f'%(np.asarray(a.data[:32])==np.asarray(b.data[:32])).mean(),'plain err AP %.4f GSQ %.4f'%(e(da,1.0),e(db,1.0)),'| weighted by bartowski AP %.4f GSQ %.4f'%(e(da,w),e(db,w)))
