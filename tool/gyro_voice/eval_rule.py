import numpy as np, glob, os, warnings
warnings.filterwarnings('ignore')
import ref_pipeline as R
P={k:R.f16(v) for k,v in R.load_model().items()}
W={os.path.basename(f)[:-4]: R.preprocess(R.read_wav(f)) for f in sorted(glob.glob('samples/*.wav'))}
spk=lambda n:n.split('_')[0]; SR=16000
def prof_embs(w):
    CH=int(2.5*SR); es=[R.embed(P,w)]
    if len(w)>CH*1.2: es+= [R.embed(P,w[s:s+CH]) for s in range(0,max(1,len(w)-CH+1),CH//2)]
    return es
def score(e,set_):
    c=np.mean(set_,0); c/=np.linalg.norm(c); return 0.5*float(e@c)+0.5*max(float(e@s) for s in set_)
res=[]
for TL in [2.0,3.0]:
    CH=int(TL*SR); same=[];diff=[];ok=tot=0;conf=0;wrongconf=0
    for n,w in W.items():
        for s in range(0,max(1,len(w)-CH+1),CH//2):
            e=R.embed(P,w[s:s+CH]); sp=spk(n)
            prof={}
            for m,wm in W.items():
                if m==n:
                    parts=[p for p in (wm[:s],wm[s+CH:]) if len(p)>SR*1.6]
                    es=sum([prof_embs(p) for p in parts],[])
                else: es=prof_embs(wm)
                if es: prof.setdefault(spk(m),[]).extend(es)
            if sp not in prof: continue
            sc={k:score(e,v) for k,v in prof.items()}
            srt=sorted(sc.items(),key=lambda x:-x[1]); best,bs=srt[0]; mg=bs-srt[1][1]
            tot+=1; ok+=best==sp
            if bs>=0.75 and mg>=0.04: conf+=1; wrongconf+= best!=sp
            for k,v in sc.items(): (same if k==sp else diff).append(v)
    same=np.array(same);diff=np.array(diff)
    print(f'chunk {TL}s: top1 {ok}/{tot}; confident {conf}/{tot} (salah {wrongconf})')
    for T in [0.70,0.72,0.74,0.75,0.76,0.78]: print('  ',T,'FRR %.2f FAR %.3f'%((same<T).mean(),(diff>=T).mean()))
