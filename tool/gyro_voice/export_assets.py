import numpy as np, glob, os, json, sys, warnings
warnings.filterwarnings('ignore')
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ref_pipeline as R
HERE=os.path.dirname(os.path.abspath(__file__))
OUT=os.path.join(HERE,'..','..','assets','gyro','voice'); os.makedirs(OUT,exist_ok=True)
SAMPLES=os.path.join(HERE,'samples')  # rekaman tim (TIDAK di-commit)
P=R.load_model()
order=[]
for l in range(3): order+= [f'lstm.weight_ih_l{l}',f'lstm.weight_hh_l{l}',f'lstm.bias_ih_l{l}',f'lstm.bias_hh_l{l}']
order+=['linear.weight','linear.bias']
blob=bytearray(); tensors=[]
for k in order:
    a=P[k].astype('<f2'); tensors.append({'name':k,'shape':list(P[k].shape),'offset':len(blob)//2,'count':int(a.size)}); blob+=a.tobytes()
open(f'{OUT}/ge2e_f16.bin','wb').write(blob)
meta={'format':'ge2e-f16-v1','sampleRate':16000,'nFft':400,'hop':160,'nMels':40,'partialFrames':160,
 'partialRate':1.3,'minCoverage':0.75,'normTargetDbfs':-30.0,'vad':{'windowMs':30,'floorPercentile':10,'floorMarginDb':10.0,'minDb':-55.0,'avgWidth':8,'dilation':7},
 'melFilterbank':[[float('%.7g'%v) for v in row] for row in R.MEL],'tensors':tensors}
json.dump(meta,open(f'{OUT}/voice_model.json','w'),separators=(',',':'))
P16={k:R.f16(v) for k,v in P.items()}
people={
 'andre':{'name':'Andre Al Farizi Sebayang','call':'Andre','role':'praktikan','accounts':['241402105'],'files':['andre']},
 'abbil':{'name':'Abbil Rizki','call':'Abbil','role':'aslab','accounts':['211402001','241402033'],'files':['abbil']},
 'daniele':{'name':'Dr. Eng. Daniele Christian, M.Kom.','call':'Pak Daniele','role':'dosen','accounts':['198705122015041002','241402060'],'files':['daniele']},
 'reagan':{'name':'Reagan Brian','call':'Reagan','role':'laboran','accounts':['198501012010011001','241402099'],'files':['reagan']},
 'yeremia':{'name':'Yeremia','call':'Yeremia','role':None,'accounts':['241402140'],'files':['yeremia_1','yeremia_2']},
}
SR=16000; CH=int(2.5*SR)
persons=[]; allE=[]
for pid,info in people.items():
    embs=[]
    for f in info['files']:
        w=R.preprocess(R.read_wav(os.path.join(SAMPLES,f'{f}.wav')))
        embs.append(R.embed(P16,w))
        for s in range(0,max(1,len(w)-CH+1),CH//2):
            if len(w)>CH*1.2: embs.append(R.embed(P16,w[s:s+CH]))
    E=np.array(embs); c=E.mean(0); c/=np.linalg.norm(c); allE+=embs
    persons.append({'id':pid,**{k:v for k,v in info.items() if k!='files'},'source':'sampel tim',
        'centroid':[round(float(v),6) for v in c],'embeddings':[[round(float(v),6) for v in e] for e in E]})
    print(pid,len(embs),'embeddings')
vp={'version':1,'model':'ge2e-f16-v1','thresholds':{'accept':0.75,'maybe':0.68,'margin':0.04,'adapt':0.82},'persons':persons}
json.dump(vp,open(f'{OUT}/voiceprints.json','w'),separators=(',',':'))
# self-check: centroid scores matrix
C={p['id']:np.array(p['centroid']) for p in persons}
for a in C: print(a.ljust(8),' '.join('%.3f'%(C[a]@C[b]) for b in C))
for f in ['ge2e_f16.bin','voice_model.json','voiceprints.json']: print(f, os.path.getsize(f'{OUT}/{f}')//1024,'KB')
