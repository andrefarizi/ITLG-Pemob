"""Referensi numpy pipeline pengenal suara Gyro (dipindah 1:1 ke Dart)."""
import numpy as np, torch, librosa, os, json, struct
SR=16000; NFFT=400; HOP=160; NMEL=40; PART=160
def load_model():
    ck=torch.load(os.path.join(os.path.dirname(__import__('resemblyzer').__file__),'pretrained.pt'),map_location='cpu')['model_state']
    return {k:v.numpy().astype(np.float32) for k,v in ck.items()}
def f16(a): return a.astype(np.float16).astype(np.float32)
MEL=librosa.filters.mel(sr=SR,n_fft=NFFT,n_mels=NMEL).astype(np.float32)  # (40,201)
n=np.arange(NFFT); HANN=(0.5-0.5*np.cos(2*np.pi*n/NFFT)).astype(np.float64)  # periodic hann
k=np.arange(NFFT//2+1)[:,None]; COS=np.cos(2*np.pi*k*n/NFFT); SIN=np.sin(2*np.pi*k*n/NFFT)
def normalize_volume(w, target=-30.0):
    rms=np.sqrt(np.mean((w*32767.0)**2)); 
    if rms<=0: return w
    db=20*np.log10(rms/32767.0); ch=target-db
    return w if ch<0 else w*(10**(ch/20))
def energy_vad_trim(w):
    win=480; w=w[:len(w)-len(w)%win]
    if len(w)==0: return w
    fr=w.reshape(-1,win); rms=np.sqrt(np.mean(fr.astype(np.float64)**2,axis=1))+1e-9
    db=20*np.log10(rms)
    floor=np.percentile(db,10); thr=max(floor+10.0,-55.0)
    flags=(db>thr).astype(np.float64)
    width=8; pad=np.concatenate((np.zeros((width-1)//2),flags,np.zeros(width//2)))
    c=np.cumsum(pad); c[width:]=c[width:]-c[:-width]; avg=c[width-1:]/width
    mask=avg>0.5  # == np.round (half-to-even) untuk kelipatan 1/8
    # dilation width 7 (centered), sama dengan scipy binary_dilation(ones(7))
    d=np.zeros_like(mask)
    for i in range(len(mask)):
        lo=max(0,i-3); hi=min(len(mask),i+4); d[i]=mask[lo:hi].any()
    out=fr[d].reshape(-1)
    return out if len(out)>=SR//2 else w  # terlalu sedikit suara → pakai apa adanya
def preprocess(w):
    return energy_vad_trim(normalize_volume(w))
def mel_spec(w):
    # librosa center=True pad_mode='constant': pad NFFT//2 nol kiri-kanan
    x=np.concatenate((np.zeros(NFFT//2),w.astype(np.float64),np.zeros(NFFT//2)))
    nfr=1+(len(x)-NFFT)//HOP
    out=np.zeros((nfr,NMEL),np.float32)
    for t in range(nfr):
        seg=x[t*HOP:t*HOP+NFFT]*HANN
        re=COS@seg; im=SIN@seg; p=re*re+im*im
        out[t]=MEL@p
    return out
def partial_slices(n_samples, rate=1.3, min_cov=0.75):
    spf=HOP; n_frames=int(np.ceil((n_samples+1)/spf)); step=int(np.round((SR/rate)/spf))
    steps=max(1,n_frames-PART+step+1); sl=list(range(0,steps,step))
    last=sl[-1]; cov=(n_samples-last*spf)/(PART*spf)
    if cov<min_cov and len(sl)>1: sl=sl[:-1]
    return sl
def lstm_embed(P, mel):  # mel (160,40)
    x=mel.astype(np.float32)
    for l in range(3):
        Wi=P[f'lstm.weight_ih_l{l}']; Wh=P[f'lstm.weight_hh_l{l}']; b=P[f'lstm.bias_ih_l{l}']+P[f'lstm.bias_hh_l{l}']
        h=np.zeros(256,np.float32); c=np.zeros(256,np.float32); outs=[]
        for t in range(x.shape[0]):
            g=Wi@x[t]+Wh@h+b
            i=1/(1+np.exp(-g[:256])); f=1/(1+np.exp(-g[256:512])); gg=np.tanh(g[512:768]); o=1/(1+np.exp(-g[768:]))
            c=f*c+i*gg; h=o*np.tanh(c); outs.append(h)
        x=np.array(outs)
    e=np.maximum(P['linear.weight']@h+P['linear.bias'],0)
    return e/ (np.linalg.norm(e)+1e-12)
def embed(P, w):
    sl=partial_slices(len(w)); need=(sl[-1]+PART)*HOP
    if need>=len(w): w=np.pad(w,(0,need-len(w)))
    mel=mel_spec(w); es=np.array([lstm_embed(P,mel[s:s+PART]) for s in sl])
    m=es.mean(0); return m/np.linalg.norm(m)
def read_wav(path):
    w,_=librosa.load(path,sr=SR); return w.astype(np.float32)
if __name__=='__main__':
    import glob, warnings; warnings.filterwarnings('ignore')
    from resemblyzer import VoiceEncoder, preprocess_wav
    enc=VoiceEncoder(device='cpu',verbose=False)
    P=load_model(); P16={k:f16(v) for k,v in P.items()}
    w=preprocess_wav('wav/daniele.wav')
    m_ref=librosa.feature.melspectrogram(y=w,sr=SR,n_fft=NFFT,hop_length=HOP,n_mels=NMEL).T
    m_me=mel_spec(w); print('mel max rel err', np.abs(m_ref-m_me).max()/np.abs(m_ref).max(), m_ref.shape, m_me.shape)
    e_ref=enc.embed_utterance(w); e_me=embed(P,w); e16=embed(P16,w)
    print('embed cos ref vs numpy32', float(e_ref@e_me), ' vs numpy16', float(e_ref@e16))
