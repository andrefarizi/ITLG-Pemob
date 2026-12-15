import numpy as np, json, warnings, wave
warnings.filterwarnings('ignore')
import ref_pipeline as R
P16={k:R.f16(v) for k,v in R.load_model().items()}
out={}
for name in ['daniele','abbil']:
    with wave.open(f'samples/{name}.wav') as wf: pcm=np.frombuffer(wf.readframes(wf.getnframes()),dtype='<i2')
    w=pcm.astype(np.float32)/32768.0
    nv=R.normalize_volume(w); pre=R.energy_vad_trim(nv)
    sl=R.partial_slices(len(pre)); need=(sl[-1]+R.PART)*R.HOP
    wp=np.pad(pre,(0,max(0,need-len(pre))))
    mel=R.mel_spec(wp)
    e=R.embed(P16,pre)
    out[name]={'preLen':len(pre),'slices':sl,'melShape':list(mel.shape),'mel0':[float(v) for v in mel[0]],'mel50':[float(v) for v in mel[50]],
               'melSum':float(mel.astype(np.float64).sum()),'embed':[float(v) for v in e]}
    print(name,len(pcm),len(pre),sl,mel.shape)
json.dump(out,open('test_vectors.json','w'))
