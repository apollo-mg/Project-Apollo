import sys; sys.dont_write_bytecode=True
sys.path.insert(0,'SCRATCH/imx_review')
import io,contextlib
with contextlib.redirect_stdout(io.StringIO()):
    from pw import *
import statistics as st
for a in arms:
    t=[r['completion_tokens'] for r in arms[a].values()]
    print(a,'mean tok',st.mean(t),'median',st.median(t),'>=64',sum(x>=64 for x in t), 'words median',st.median(len(r['response'].split()) for r in arms[a].values()))
    na=[i for i in V[a] if V[a][i] in('NO_ANSWER','AMBIGUOUS')]
    print('   of NO_ANSWER/AMBIG, gold present:',sum(L[a][i]=='CORRECT' for i in na),'/',len(na))
    # gold in first sentence / first 25 words
    f=0
    for i in na:
        r=arms[a][i]; first=' '.join(r['response'].split()[:25])
        f+=grade(r['gold'],first,25,None)[0]=='CORRECT'
    print('   gold in first 25 words:',f)
    for t in ('T1','T2','T3','T4'):
        ids=[i for i in V[a] if arms[a][i]['tier']==t]
        print('  ',t,len(ids),'strict',sum(V[a][i]=='CORRECT' for i in ids),'lenient',sum(L[a][i]=='CORRECT' for i in ids))
# examples of S6-correct U4x NO_ANSWER
n=0
for i in V['S6']:
    if V['S6'][i]=='CORRECT' and V['U4x'][i] in('NO_ANSWER','AMBIGUOUS') and n<8:
        n+=1; print('---',i,arms['S6'][i]['question'],'| gold',arms['S6'][i]['gold']); print(' S6:',arms['S6'][i]['response'][:200].replace('\n',' ')); print(' U4x:',V['U4x'][i],arms['U4x'][i]['response'][:260].replace('\n',' '))
