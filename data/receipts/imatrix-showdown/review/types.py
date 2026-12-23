import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/engines/llama_cpp_67107ac/gguf-py')
import collections,re
from gguf import GGUFReader
for f in sys.argv[1:]:
    r=GGUFReader(f); print('==',f)
    c=collections.defaultdict(collections.Counter)
    for t in r.tensors: c[re.sub(r'blk\.\d+','blk.N',t.name)][t.tensor_type.name]+=1
    for k in sorted(c):
        if len(r.tensors[0].shape)>=0 and any(x in k for x in('weight','ssm_a')) and 'norm' not in k: print('  ',k,dict(c[k]))
    for k,fl in r.fields.items():
        if 'imatrix' in k or k in('general.file_type','general.architecture','general.name'): print('  ',k,fl.contents())
