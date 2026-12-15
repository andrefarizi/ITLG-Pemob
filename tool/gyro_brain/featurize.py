# -*- coding: utf-8 -*-
"""Featurizer teks Gyro. HARUS identik dengan lib/features/gyro/brain/gyro_text.dart."""
import re

SLANG = {
    'gak': 'tidak', 'ga': 'tidak', 'nggak': 'tidak', 'enggak': 'tidak', 'ngga': 'tidak', 'gk': 'tidak', 'tdk': 'tidak',
    'aja': 'saja', 'udah': 'sudah', 'udh': 'sudah', 'sdh': 'sudah', 'blm': 'belum', 'gimana': 'bagaimana',
    'gmn': 'bagaimana', 'pake': 'pakai', 'yg': 'yang', 'sy': 'saya', 'gw': 'aku', 'gue': 'aku', 'ane': 'aku',
    'tgl': 'tanggal', 'jdwl': 'jadwal', 'pengen': 'mau', 'pingin': 'mau', 'ingin': 'mau',
    'liat': 'lihat', 'dmn': 'dimana', 'kpn': 'kapan', 'brp': 'berapa',
    'tolongin': 'tolong', 'bikin': 'buat', 'bkin': 'buat', 'ngajar': 'mengajar', 'absenin': 'absen',
    'download': 'unduh', 'upload': 'unggah', 'password': 'sandi', 'pw': 'sandi', 'notif': 'notifikasi',
    'makasi': 'makasih', 'trims': 'makasih', 'thx': 'makasih', 'nilaiku': 'nilai saya', 'jadwalku': 'jadwal saya',
    'tugasku': 'tugas saya', 'mejaku': 'meja saya', 'suaraku': 'suara saya', 'profilku': 'profil saya',
    'kehadiranku': 'kehadiran saya', 'laporanku': 'laporan saya', 'pcku': 'pc saya', 'ku': 'saya',
    'kalo': 'kalau', 'klo': 'kalau', 'krn': 'karena', 'dgn': 'dengan', 'utk': 'untuk', 'sm': 'sama',
    'tp': 'tapi', 'jg': 'juga', 'lg': 'lagi', 'bs': 'bisa', 'bsa': 'bisa', 'dlu': 'dulu', 'dl': 'dulu',
    'bukain': 'buka', 'bukakan': 'buka', 'tuker': 'tukar', 'tukeran': 'tukar', 'ngecek': 'cek', 'nyari': 'cari',
    'ngumpulin': 'kumpulkan', 'ngumpul': 'kumpul', 'ngerjain': 'kerjakan', 'daftarin': 'daftarkan',
    'liatin': 'lihat', 'ngabsen': 'absen', 'ngasih': 'kasih', 'nyetujui': 'setujui', 'nolak': 'tolak',
    'ngajarnya': 'mengajar', 'jadwalnya': 'jadwal', 'nilainya': 'nilai', 'tugasnya': 'tugas',
    # Singkatan chat yang umum (putaran latih 4)
    'mw': 'mau', 'mo': 'mau', 'mauu': 'mau', 'absn': 'absen', 'abs': 'absen', 'presnsi': 'presensi',
    'prsnsi': 'presensi', 'lprn': 'laporan', 'lpr': 'lapor', 'lpran': 'laporan', 'tgs': 'tugas', 'tgas': 'tugas',
    'prktkm': 'praktikum', 'prak': 'praktikum', 'praktkm': 'praktikum', 'nli': 'nilai', 'nlai': 'nilai',
    'ssi': 'sesi', 'validsi': 'validasi', 'vldsi': 'validasi', 'quiz': 'kuis', 'kuiz': 'kuis', 'qz': 'kuis',
    'pngumuman': 'pengumuman', 'pngmn': 'pengumuman', 'mtri': 'materi', 'jdwal': 'jadwal', 'izn': 'izin',
    'kmrn': 'kemarin', 'bsk': 'besok', 'skrg': 'sekarang', 'skrng': 'sekarang', 'hr': 'hari',
    'nganggur': 'kosong', 'lowong': 'kosong', 'gabisa': 'tidak bisa', 'gbs': 'tidak bisa', 'gakbisa': 'tidak bisa',
    # Salah dengar pengenal suara (perintah suara)
    'giro': 'gyro', 'jairo': 'gyro', 'jiro': 'gyro', 'gairo': 'gyro', 'gyroo': 'gyro', 'jayro': 'gyro', 'jero': 'gyro', 'jerro': 'gyro', 'gero': 'gyro', 'jairoh': 'gyro',
    'apsen': 'absen', 'absent': 'absen', 'absenn': 'absen', 'ijin': 'izin', 'jadual': 'jadwal',
    'dedlen': 'deadline', 'dedline': 'deadline', 'pratikum': 'praktikum', 'praktekum': 'praktikum',
    'aplot': 'unggah', 'uplot': 'unggah', 'apload': 'unggah', 'sken': 'scan', 'skan': 'scan',
    'kumpulin': 'kumpulkan', 'meteri': 'materi', 'nilay': 'nilai', 'lihatin': 'lihat', 'bukak': 'buka',
    'resensi': 'presensi', 'jodoh': 'gyro', 'zero': 'gyro', 'bikinkan': 'buat', 'bikinin': 'buat', 'buatin': 'buat',
    'presense': 'presensi', 'kwis': 'kuis', 'basdad': 'basdat', 'pemop': 'pemob', 'manajement': 'manajemen',
}

_non_alnum = re.compile(r'[^a-z0-9]+')


def normalize(text: str) -> str:
    t = text.lower()
    t = _non_alnum.sub(' ', t)
    words = [w for w in t.split(' ') if w]
    out = []
    for w in words:
        out.extend(SLANG.get(w, w).split(' '))
    return ' '.join(out)


_SUF1 = ['nya', 'lah', 'kah', 'pun', 'ku', 'mu']
_SUF2 = ['kan', 'in', 'an', 'i']
_PRE = ['meng', 'meny', 'mem', 'men', 'me', 'peng', 'peny', 'pem', 'pen', 'pe', 'ber', 'be', 'ter', 'di', 'ke', 'se',
        'ng', 'ny']


def stem(w: str) -> str:
    """Pemotong imbuhan ringan (formal & gaul): kumpulin→kumpul, diliburkan→libur, pengumuman→umum."""
    if len(w) <= 4 or w.isdigit():
        return w
    for suf in _SUF1:
        if w.endswith(suf) and len(w) - len(suf) >= 4:
            w = w[:-len(suf)]
            break
    for suf in _SUF2:
        if w.endswith(suf) and len(w) - len(suf) >= 4:
            w = w[:-len(suf)]
            break
    for pre in _PRE:
        if w.startswith(pre) and len(w) - len(pre) >= 4:
            w = w[len(pre):]
            break
    return w


def features(text: str):
    """Fitur biner (set) dari teks yang sudah dinormalisasi."""
    toks = normalize(text).split(' ') if text.strip() else []
    toks = [t for t in toks if t]
    f = set()
    for t in toks:
        f.add('w|' + t)
        st = stem(t)
        if st != t:
            f.add('s|' + st)
        g = ' ' + t + ' '
        for n in (3, 4):
            for i in range(0, len(g) - n + 1):
                f.add('c|' + g[i:i + n])
    for i in range(len(toks) - 1):
        f.add('b|' + toks[i] + ' ' + toks[i + 1])
    return f
