# -*- coding: utf-8 -*-
"""Latih model intent Gyro (TF-IDF biner + regresi logistik multinomial).

Hasil: assets/gyro/brain/intent_model.json (vocab, idf, bobot float16 base64, bias, label, peran)
       tool/gyro_brain/brain_test_vectors.json (contoh prediksi untuk uji paritas Dart)
Jalankan: python3 train_brain.py
"""
import base64, json, math, os, random, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from sklearn.linear_model import LogisticRegression
from intents import (INTENTS, SLOTS, PREFIX, SUFFIX, OPENERS, CONTEXT, FRAMES, TAILS, FILLER_INTENTS,
                     SEQ_CONNECTORS, SUB_CONNECTORS, DISPLAY, EXTRA, EXTRA2, EXTRA3, EXTRA4, EXTRA5, SYNONYMS)
from featurize import features, normalize

random.seed(7)
np.random.seed(7)
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '..', '..', 'assets', 'gyro', 'brain')
os.makedirs(OUT, exist_ok=True)

SLOT_RE = re.compile(r'\{(\w+)\}')


_SYN = [(re.compile(r'(?<![a-z])' + re.escape(w) + r'(?![a-z])'), g) for g in SYNONYMS for w in sorted(g, key=len, reverse=True)]


def synonymize(s, p=0.35):
    """Ganti kata/frasa dengan sinonimnya (acak) supaya variasi ucapan lebih luas."""
    for rx, group in _SYN:
        if random.random() < p and rx.search(s):
            s = rx.sub(lambda m: random.choice(group), s, count=1)
    return s


def fill(t):
    return synonymize(SLOT_RE.sub(lambda m: random.choice(SLOTS[m.group(1)]), t))


def typo(s, p=0.10):
    if random.random() > p or len(s) < 6:
        return s
    i = random.randrange(1, len(s) - 1)
    op = random.random()
    if s[i] == ' ':
        return s
    if op < 0.4:
        return s[:i] + s[i + 1:]                       # huruf hilang
    if op < 0.7:
        return s[:i] + s[i + 1] + s[i] + s[i + 2:]     # tertukar
    return s[:i] + s[i] + s[i:]                        # dobel


def stt_noise(s, p=0.12):
    """Salah dengar ala speech-to-text: kata terpecah atau dua kata menyatu."""
    if random.random() > p:
        return s
    w = s.split(' ')
    if len(w) < 2:
        return s
    i = random.randrange(len(w))
    if random.random() < 0.6 and len(w[i]) >= 6:
        k = random.randrange(2, len(w[i]) - 2)
        w[i] = w[i][:k] + ' ' + w[i][k:]
    elif i + 1 < len(w):
        w[i] = w[i] + w[i + 1]
        del w[i + 1]
    return ' '.join(w)


# Gaya ucapan (perintah suara): ragu-ragu, kata terulang, dan salah dengar
# khas pengenal suara bahasa Indonesia. Membuat Gyro tahan terhadap hasil
# speech-to-text yang tidak rapi.
FILLERS = ['eh', 'ehm', 'emm', 'eee', 'hmm', 'anu', 'apa ya', 'itu', 'gini', 'eh bentar', 'em apa', 'oh iya']
STT_SWAP = {
    'absen': ['apsen', 'absent', 'ab sen', 'absenn'], 'gyro': ['giro', 'jairo', 'jiro', 'gairo', 'gyroo'],
    'kuis': ['quiz', 'kuiz', 'kwis'], 'presensi': ['pre sensi', 'presensinya', 'presense'],
    'pemob': ['pemop', 'pe mob', 'pemobb'], 'praktikum': ['pratikum', 'praktekum', 'praktikumnya'],
    'basdat': ['bas dat', 'basdad'], 'jarkom': ['jar kom'], 'izin': ['ijin'], 'jadwal': ['jadual', 'jadwalnya'],
    'deadline': ['dedlen', 'dead line', 'dedline'], 'upload': ['aplot', 'uplot', 'apload'], 'scan': ['sken', 'skan'],
    'qr': ['kyu ar', 'kiu ar', 'qr code'], 'kumpulkan': ['kumpulin', 'kumpul kan'], 'tugas': ['tugasnya', 'tugas tugas'],
    'sanggah': ['sangga', 'sanggahan'], 'nilai': ['nilainya', 'nilay'], 'materi': ['materinya', 'meteri'],
    'laporan': ['lapor an', 'laporannya'], 'lihat': ['liat', 'lihatin'], 'buka': ['bukain', 'bukak'],
}


def spoken(s, p=0.3):
    if random.random() > p:
        return s
    w = s.split(' ')
    for _ in range(random.choice([1, 1, 2])):
        op = random.random()
        if op < 0.35:
            w.insert(random.randrange(len(w) + 1), random.choice(FILLERS))
        elif op < 0.55 and len(w) >= 2:
            i = random.randrange(len(w))
            w.insert(i, w[i])  # gagap: "buka buka kuis"
        else:
            idx = [i for i, x in enumerate(w) if x in STT_SWAP]
            if idx:
                i = random.choice(idx)
                w[i] = random.choice(STT_SWAP[w[i]])
    return ' '.join(x for x in w if x)


def augment(t, n):
    out = set()
    tries = 0
    while len(out) < n and tries < n * 30:
        tries += 1
        base = fill(t)
        s = random.choice(PREFIX) + base + random.choice(SUFFIX)
        s = spoken(stt_noise(typo(s)))
        out.add(s.strip())
    return list(out)


def longify(t, n, filler=False):
    """Bungkus perintah dalam kalimat panjang: pembuka + konteks + bingkai + perintah + ekor."""
    out = set()
    tries = 0
    while len(out) < n and tries < n * 30:
        tries += 1
        core = fill(t)
        parts = []
        if random.random() < 0.65:
            parts.append(random.choice(OPENERS))
        if random.random() < 0.55:
            parts.append(random.choice(CONTEXT))
        if random.random() < 0.25:
            parts.append(random.choice(CONTEXT))
        parts.append(core if filler else random.choice(FRAMES).replace('{x}', core))
        tail = random.choice(TAILS)
        if tail:
            parts.append(tail)
        if random.random() < 0.15:
            parts.append(random.choice(CONTEXT))
        s = ' '.join(parts)
        out.add(spoken(stt_noise(typo(s, 0.15)), 0.2).strip())
    return list(out)


def build_dataset():
    X, y = [], []
    for intent, (_, templates) in INTENTS.items():
        templates = (list(templates) + EXTRA.get(intent, []) + EXTRA2.get(intent, []) + EXTRA3.get(intent, [])
                     + EXTRA4.get(intent, []) + EXTRA5.get(intent, []))
        per = max(6, int(420 / max(1, len(templates))))
        filler = intent in FILLER_INTENTS
        per_long = max(3, int((140 if filler else 380) / max(1, len(templates))))
        for t in templates:
            for s in augment(t, per if SLOT_RE.search(t) else max(4, per // 2)):
                X.append(s)
                y.append(intent)
            for s in longify(t, per_long, filler=filler):
                X.append(s)
                y.append(intent)
            X.append(t if not SLOT_RE.search(t) else fill(t))
            y.append(intent)
    return X, y


# Uji realistis: kalimat tulisan tangan yang TIDAK ada di template.
HELDOUT = [
    ('halo gyro apa kabar hari ini', 'sapa'), ('gyro aku ada praktikum apa besok pagi', 'p_jadwal'),
    ('kapan sih deadline tugas pemob', 'p_deadline'), ('tolong bukain kuis basis data dong', 'p_kuis'),
    ('aku pengen absen sekarang', 'p_presensi'), ('nilai rata rata aku berapa ya', 'p_nilai'),
    ('meja nomor 12 masih kosong gak', 'p_pilih_meja'), ('mouse di pc 7 rusak nih', 'p_lapor_rusak'),
    ('ada pengumuman baru dari asisten nggak', 'p_pengumuman'), ('aku mau izin sakit minggu ini', 'p_izin'),
    ('berapa kali aku udah alpa', 'p_rekap_hadir'), ('laporan kerusakan yang aku kirim gimana', 'p_status_laporan'),
    ('nilai modul 3 ku kok kecil mau protes', 'p_sanggah'), ('download modul pertemuan 5', 'p_materi'),
    ('kirim tugas flutter ku', 'p_kumpul_tugas'), ('scan qr buat absen', 'p_scan_qr'),
    ('kapan aku ngajar minggu ini', 'a_jadwal_mengajar'), ('ada izin praktikan yang belum aku setujui', 'a_persetujuan_izin'),
    ('mulai presensi buat kelas pemob pertemuan 6', 'a_buat_sesi'), ('tutup sesi absensinya', 'a_akhiri_sesi'),
    ('berapa tugas yang belum aku koreksi', 'a_evaluasi_tugas'), ('aku mau tukeran jadwal ngajar hari kamis', 'a_tukar_jadwal'),
    ('bikin pengumuman jadwal diundur', 'a_buat_pengumuman'), ('scan kode qr dari laboran', 'a_presensi_mengajar'),
    ('ada berapa laporan kerusakan yang masuk hari ini', 'l_laporan_kerusakan'), ('buka laporan lk 0012', 'l_buka_laporan'),
    ('ada permintaan pinjam ruangan gak', 'l_ruangan'), ('lihat denah meja lab jaringan 2', 'l_denah'),
    ('berapa pc rusak di lab jaringan 1', 'l_meja_rusak'), ('bikin kode akses buat asisten', 'l_presensi_asisten'),
    ('rekap nilai pemrograman mobile yang belum divalidasi', 'd_validasi'), ('siapa mahasiswa yang nilainya rendah', 'd_peringatan'),
    ('unduh laporan kehadiran dalam pdf', 'd_laporan'), ('ada sanggahan yang harus saya putuskan', 'd_sanggahan'),
    ('makasih banyak gyro', 'terima_kasih'), ('kamu bisa ngapain aja', 'bantuan'), ('siapa yang lagi ngomong', 'siapa_aku'),
    ('iya lanjut aja', 'ya'), ('gak usah deh', 'tidak'), ('udah stop', 'batal'), ('tandai semua notif udah dibaca', 'tandai_dibaca'),
    ('ada notif baru gak', 'cek_notifikasi'), ('ganti pw aku', 'ubah_sandi'), ('sekarang jam berapa ya', 'waktu'),
    ('daftarin suara aku dong', 'latih_suara'),
    # gaya ucapan suara (tidak ada di template)
    ('eh gyro lihat absen yang sedang terbuka', 'p_presensi'), ('emm buka buka kuis basdat', 'p_kuis'),
    ('giro jadwal aku besok apa', 'p_jadwal'), ('cari tugas state manajemen yang belum dikumpulin', 'p_deadline'),
    ('anu tolong kumpulin tugas pemop', 'p_kumpul_tugas'), ('apsen sekarang dong', 'p_presensi'),
    ('liat rekap absen aku', 'p_rekap_hadir'), ('buka laporan monitor mati meja lima', 'l_buka_laporan'),
    ('absennya udah dibuka belum sih', 'p_presensi'), ('hmm nilai aku di pemob berapa ya', 'p_nilai'),
    ('jairo ada pengumuman baru gak', 'p_pengumuman'), ('ijin sakit besok', 'p_izin'), ('balik ke beranda', 'buka_beranda'), ('aku capek banget', 'obrolan'),
]


def main():
    X, y = build_dataset()
    labels = sorted(INTENTS)
    lab_idx = {l: i for i, l in enumerate(labels)}
    feats = [features(s) for s in X]
    df = {}
    for f in feats:
        for k in f:
            df[k] = df.get(k, 0) + 1
    vocab = sorted(k for k, c in df.items() if c >= 3)
    vidx = {k: i for i, k in enumerate(vocab)}
    N = len(X)
    idf = np.array([math.log((1 + N) / (1 + df[k])) + 1 for k in vocab], dtype=np.float64)

    def vec(fs):
        v = np.zeros(len(vocab))
        for k in fs:
            j = vidx.get(k)
            if j is not None:
                v[j] = idf[j]
        n = np.linalg.norm(v)
        return v / n if n > 0 else v

    from scipy.sparse import csr_matrix
    rows, cols, vals = [], [], []
    for r, fs in enumerate(feats):
        js = [vidx[k] for k in fs if k in vidx]
        if not js:
            continue
        norm = math.sqrt(sum(idf[j] * idf[j] for j in js))
        for j in js:
            rows.append(r)
            cols.append(j)
            vals.append(idf[j] / norm)
    M = csr_matrix((np.array(vals, dtype=np.float32), (rows, cols)), shape=(len(feats), len(vocab)))
    Y = np.array([lab_idx[l] for l in y])
    print(f'contoh {N}, intent {len(labels)}, fitur {len(vocab)}')
    clf = LogisticRegression(C=12.0, max_iter=3000)
    clf.fit(M, Y)
    W = clf.coef_.astype(np.float32)
    b = clf.intercept_.astype(np.float32)

    def predict(text):
        v = vec(features(text)).astype(np.float32)
        z = W.astype(np.float16).astype(np.float32) @ v + b
        p = np.exp(z - z.max())
        p /= p.sum()
        i = int(p.argmax())
        return labels[i], float(p[i]), z

    ok = 0
    for s, want in HELDOUT:
        got, pr, _ = predict(s)
        ok += got == want
        if got != want:
            print(f'  SALAH: "{s}" -> {got} ({pr:.2f}), seharusnya {want}')
    print(f'uji realistis: {ok}/{len(HELDOUT)} benar')

    # Ekspor
    w16 = W.astype('<f2')
    model = {
        'format': 'gyro-intent-v1',
        'labels': labels,
        'roles': {l: INTENTS[l][0] for l in labels},
        'vocab': vocab,
        'idf': [float('%.6g' % v) for v in idf],
        'bias': [float('%.6g' % v) for v in b],
        'weightsF16': base64.b64encode(w16.tobytes()).decode('ascii'),
        'display': {l: DISPLAY[l][0] for l in labels},
        'examples': {l: DISPLAY[l][1] for l in labels},
        'filler': sorted(FILLER_INTENTS),
        'weak': ['bantuan'],
        'seqConnectors': SEQ_CONNECTORS,
        'subConnectors': SUB_CONNECTORS,
    }
    with open(f'{OUT}/intent_model.json', 'w') as f:
        json.dump(model, f, separators=(',', ':'), ensure_ascii=False)
    print('intent_model.json', os.path.getsize(f'{OUT}/intent_model.json') // 1024, 'KB')

    tv = []
    for s, _ in HELDOUT[:25] + [('Gyro!! Tolong, buka NILAI saya...', ''), ('', '')]:
        got, pr, z = predict(s)
        tv.append({'text': s, 'norm': normalize(s), 'nFeat': len(features(s)), 'label': got, 'p': pr,
                   'z0': float(z[0]), 'zMax': float(z.max())})
    with open(os.path.join(HERE, 'brain_test_vectors.json'), 'w') as f:
        json.dump(tv, f, ensure_ascii=False)


if __name__ == '__main__':
    main()
