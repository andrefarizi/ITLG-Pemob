// Featurizer teks Gyro — HARUS identik dengan tool/gyro_brain/featurize.py.
// (Peta slang dibuat otomatis dari featurize.py; ubah di sana lalu generate ulang.)

const Map<String, String> gyroSlang = {
  'abs': 'absen',
  'absenin': 'absen',
  'absenn': 'absen',
  'absent': 'absen',
  'absn': 'absen',
  'aja': 'saja',
  'ane': 'aku',
  'apload': 'unggah',
  'aplot': 'unggah',
  'apsen': 'absen',
  'basdad': 'basdat',
  'bikin': 'buat',
  'bikinin': 'buat',
  'bikinkan': 'buat',
  'bkin': 'buat',
  'blm': 'belum',
  'brp': 'berapa',
  'bs': 'bisa',
  'bsa': 'bisa',
  'bsk': 'besok',
  'buatin': 'buat',
  'bukain': 'buka',
  'bukak': 'buka',
  'bukakan': 'buka',
  'daftarin': 'daftarkan',
  'dedlen': 'deadline',
  'dedline': 'deadline',
  'dgn': 'dengan',
  'dl': 'dulu',
  'dlu': 'dulu',
  'dmn': 'dimana',
  'download': 'unduh',
  'enggak': 'tidak',
  'ga': 'tidak',
  'gabisa': 'tidak bisa',
  'gairo': 'gyro',
  'gak': 'tidak',
  'gakbisa': 'tidak bisa',
  'gbs': 'tidak bisa',
  'gero': 'gyro',
  'gimana': 'bagaimana',
  'giro': 'gyro',
  'gk': 'tidak',
  'gmn': 'bagaimana',
  'gue': 'aku',
  'gw': 'aku',
  'gyroo': 'gyro',
  'hr': 'hari',
  'ijin': 'izin',
  'ingin': 'mau',
  'izn': 'izin',
  'jadual': 'jadwal',
  'jadwalku': 'jadwal saya',
  'jadwalnya': 'jadwal',
  'jairo': 'gyro',
  'jairoh': 'gyro',
  'jayro': 'gyro',
  'jdwal': 'jadwal',
  'jdwl': 'jadwal',
  'jero': 'gyro',
  'jerro': 'gyro',
  'jg': 'juga',
  'jiro': 'gyro',
  'jodoh': 'gyro',
  'kalo': 'kalau',
  'kehadiranku': 'kehadiran saya',
  'klo': 'kalau',
  'kmrn': 'kemarin',
  'kpn': 'kapan',
  'krn': 'karena',
  'ku': 'saya',
  'kuiz': 'kuis',
  'kumpulin': 'kumpulkan',
  'kwis': 'kuis',
  'laporanku': 'laporan saya',
  'lg': 'lagi',
  'liat': 'lihat',
  'liatin': 'lihat',
  'lihatin': 'lihat',
  'lowong': 'kosong',
  'lpr': 'lapor',
  'lpran': 'laporan',
  'lprn': 'laporan',
  'makasi': 'makasih',
  'manajement': 'manajemen',
  'mauu': 'mau',
  'mejaku': 'meja saya',
  'meteri': 'materi',
  'mo': 'mau',
  'mtri': 'materi',
  'mw': 'mau',
  'ngabsen': 'absen',
  'ngajar': 'mengajar',
  'ngajarnya': 'mengajar',
  'nganggur': 'kosong',
  'ngasih': 'kasih',
  'ngecek': 'cek',
  'ngerjain': 'kerjakan',
  'ngga': 'tidak',
  'nggak': 'tidak',
  'ngumpul': 'kumpul',
  'ngumpulin': 'kumpulkan',
  'nilaiku': 'nilai saya',
  'nilainya': 'nilai',
  'nilay': 'nilai',
  'nlai': 'nilai',
  'nli': 'nilai',
  'nolak': 'tolak',
  'notif': 'notifikasi',
  'nyari': 'cari',
  'nyetujui': 'setujui',
  'pake': 'pakai',
  'password': 'sandi',
  'pcku': 'pc saya',
  'pemop': 'pemob',
  'pengen': 'mau',
  'pingin': 'mau',
  'pngmn': 'pengumuman',
  'pngumuman': 'pengumuman',
  'prak': 'praktikum',
  'praktekum': 'praktikum',
  'praktkm': 'praktikum',
  'pratikum': 'praktikum',
  'presense': 'presensi',
  'presnsi': 'presensi',
  'prktkm': 'praktikum',
  'profilku': 'profil saya',
  'prsnsi': 'presensi',
  'pw': 'sandi',
  'quiz': 'kuis',
  'qz': 'kuis',
  'resensi': 'presensi',
  'sdh': 'sudah',
  'skan': 'scan',
  'sken': 'scan',
  'skrg': 'sekarang',
  'skrng': 'sekarang',
  'sm': 'sama',
  'ssi': 'sesi',
  'suaraku': 'suara saya',
  'sy': 'saya',
  'tdk': 'tidak',
  'tgas': 'tugas',
  'tgl': 'tanggal',
  'tgs': 'tugas',
  'thx': 'makasih',
  'tolongin': 'tolong',
  'tp': 'tapi',
  'trims': 'makasih',
  'tugasku': 'tugas saya',
  'tugasnya': 'tugas',
  'tuker': 'tukar',
  'tukeran': 'tukar',
  'udah': 'sudah',
  'udh': 'sudah',
  'upload': 'unggah',
  'uplot': 'unggah',
  'utk': 'untuk',
  'validsi': 'validasi',
  'vldsi': 'validasi',
  'yg': 'yang',
  'zero': 'gyro',
};

final RegExp _nonAlnum = RegExp(r'[^a-z0-9]+');

/// Huruf kecil, buang tanda baca, ganti slang/singkatan ke bentuk baku.
String gyroNormalize(String text) {
  final t = text.toLowerCase().replaceAll(_nonAlnum, ' ');
  final out = <String>[];
  for (final w in t.split(' ')) {
    if (w.isEmpty) continue;
    final s = gyroSlang[w] ?? w;
    out.addAll(s.split(' '));
  }
  return out.join(' ');
}

const List<String> _suf1 = ['nya', 'lah', 'kah', 'pun', 'ku', 'mu'];
const List<String> _suf2 = ['kan', 'in', 'an', 'i'];
const List<String> _pre = [
  'meng',
  'meny',
  'mem',
  'men',
  'me',
  'peng',
  'peny',
  'pem',
  'pen',
  'pe',
  'ber',
  'be',
  'ter',
  'di',
  'ke',
  'se',
  'ng',
  'ny',
];
final RegExp _digits = RegExp(r'^[0-9]+$');

/// Pemotong imbuhan ringan (formal & gaul): kumpulin→kumpul, diliburkan→libur.
String gyroStem(String word) {
  var w = word;
  if (w.length <= 4 || _digits.hasMatch(w)) return w;
  for (final suf in _suf1) {
    if (w.endsWith(suf) && w.length - suf.length >= 4) {
      w = w.substring(0, w.length - suf.length);
      break;
    }
  }
  for (final suf in _suf2) {
    if (w.endsWith(suf) && w.length - suf.length >= 4) {
      w = w.substring(0, w.length - suf.length);
      break;
    }
  }
  for (final pre in _pre) {
    if (w.startsWith(pre) && w.length - pre.length >= 4) {
      w = w.substring(pre.length);
      break;
    }
  }
  return w;
}

/// Fitur biner: kata, akar kata, pasangan kata, dan potongan huruf 3–4.
Set<String> gyroFeatures(String text) {
  final f = <String>{};
  if (text.trim().isEmpty) return f;
  final toks = gyroNormalize(
    text,
  ).split(' ').where((t) => t.isNotEmpty).toList();
  for (final t in toks) {
    f.add('w|$t');
    final st = gyroStem(t);
    if (st != t) f.add('s|$st');
    final g = ' $t ';
    for (final n in const [3, 4]) {
      for (var i = 0; i + n <= g.length; i++) {
        f.add('c|${g.substring(i, i + n)}');
      }
    }
  }
  for (var i = 0; i + 1 < toks.length; i++) {
    f.add('b|${toks[i]} ${toks[i + 1]}');
  }
  return f;
}
