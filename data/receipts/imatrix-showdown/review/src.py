import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'SCRATCH/imx_review')
from q import *
kinds=['ffn_down','ffn_gate','ffn_up','attn_output','attn_q','attn_qkv','ssm_out','attn_gate']
A=[]
for k in kinds:
    for L in (3,16,30,45,60):
        n=f'blk.{L}.{k}.weight'
        if n not in T: continue
        x=rows(n,48,3); w=imp(n); x8=qdq(x,'Q8_0'); e0=(w*x**2).sum(); p0=(x**2).sum()
        f=lambda y:((w*(y-x).astype(float)**2).sum()/e0,((y-x).astype(float)**2).sum()/p0)
        A.append([*f(x8),*f(qdq(x,'IQ3_S',w)),*f(qdq(x8,'IQ3_S',w)),*f(qdq(x8,'IQ3_S',None)),*f(qdq(x,'IQ3_S',None))])
        # fraction of differing reconstructed weights between arms
A=np.array(A); g=lambda c:np.exp(np.log(A[:,c]).mean())
print('Q8_0 err (weighted, plain)',g(0),g(1)); print('IQ3_S+imx from BF16',g(2),g(3),' from Q8_0',g(4),g(5)); print('IQ3_S none from Q8_0',g(6),g(7),' from BF16',g(8),g(9))
print('added by Q8 source, weighted: imx %.2f%%, none %.2f%%'%(100*(g(4)/g(2)-1),100*(g(6)/g(8)-1)))
