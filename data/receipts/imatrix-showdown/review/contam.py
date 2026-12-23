import json,re,sys
sys.dont_write_bytecode=True
sys.path.insert(0,'/mnt/TG_2TB/Projects/Apollo/data/receipts/ikp')
from ikp_score import norm
P=[p for p in json.load(open('/mnt/TG_2TB/Projects/Apollo/data/receipts/ikp/ikp_probes.json')) if p['tier'] in('T1','T2','T3','T4') and p['source_type']!='researcher']
M=[json.loads(l) for l in open('/mnt/TG_2TB/Projects/Apollo/data/receipts/quant-abstention/corpus/M1.jsonl')]
txt=open('/mnt/TG_2TB/AI/kld/wikitext-2-raw/wiki.train.raw').read()[:1_700_000]
paras=[' '+norm(p)+' ' for p in txt.split('\n') if len(p)>200]
print('paragraphs',len(paras),'chars',len(txt)); print('ikp fields',sorted({k for p in P for k in p})); print('M1 fields',sorted({k for p in M for k in p}))
STOP={'what','which','who','in','the','when','where','how','name','for','is','did'}
def subj(q):
    c=re.findall(r"(?:[A-Z][\w'’.-]+(?:\s+(?:of|the|de|and|von|van)?\s*[A-Z][\w'’.-]+)*)",q); c=[x for x in c if x.lower() not in STOP]
    c=[re.sub(r'^(What|Which|Who|In|The|When|Where|How)\s+','',x) for x in c]; return max(c,key=len) if c else None
def run(items,g,lab):
    ans=both=ns=0
    for p in items:
        al=[norm(a) for a in g(p) if norm(a)]; s=subj(p['question']); 
        if s is None: ns+=1
        a=[t for t in paras if any(f' {x} ' in t for x in al)]
        ans+=bool(a); both+=bool(s and any(f' {norm(s)} ' in t for t in a))
    print(lab,'items',len(items),'| no capitalised subject found',ns,'| answer string appears in text',ans,'| answer+subject same paragraph',both)
run(P,lambda p:str(p['answer']).split(';'),'IKP')
run([m for m in M if m['arm']!='U'],lambda p:p.get('gold_aliases') or [p['gold']],'M1 E+H')
print([m for m in M if m['arm']=='U'][:2])
