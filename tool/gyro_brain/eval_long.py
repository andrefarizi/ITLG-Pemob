import os, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import json, base64, math, sys, numpy as np
from featurize import features
from long_test import LONG, STT, MULTI
def load(path=os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'gyro', 'brain', 'intent_model.json')):
    m=json.load(open(path))
    V={k:i for i,k in enumerate(m['vocab'])}
    W=np.frombuffer(base64.b64decode(m['weightsF16']),dtype='<f2').astype(np.float32).reshape(len(m['labels']),len(V))
    return m, V, np.array(m['idf']), W, np.array(m['bias'])
def rank(model, text, role=None):
    m,V,idf,W,b=model
    idx=[V[f] for f in features(text) if f in V]
    v=np.zeros(len(V)); 
    for j in idx: v[j]=idf[j]
    n=np.linalg.norm(v); z=b.copy()
    if n>0: z+=W@(v/n)
    allowed=[i for i,l in enumerate(m['labels']) if role is None or m['roles'][l] in ('all',role)]
    zz=np.array([z[i] for i in allowed]); p=np.exp(zz-zz.max()); p/=p.sum()
    order=np.argsort(-p)
    return [(m['labels'][allowed[i]], float(p[i])) for i in order[:3]]
if __name__=='__main__':
    model=load(sys.argv[1] if len(sys.argv)>1 else os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'gyro', 'brain', 'intent_model.json'))
    for name,data in [('PANJANG',LONG),('STT',STT)]:
        ok=0
        for role,t,want in data:
            r=rank(model,t,role)
            ok+= r[0][0]==want
            if r[0][0]!=want and '-v' in sys.argv: print(f'  x [{role}] {t[:70]}... -> {r[0][0]} {r[0][1]:.2f} (mau {want})')
        print(f'{name}: {ok}/{len(data)} = {100*ok/len(data):.1f}%')
