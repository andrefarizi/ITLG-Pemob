// Pencocokan judul dari ucapan bebas: "cari tugas implementasi state
// manajemen" → tugas berjudul "Implementasi State Management".
//
// Dipakai adapter peran untuk menemukan tugas, materi, kuis, modul, nilai,
// atau laporan yang disebut pengguna, bukan sekadar membuka yang terbaru.
// Toleran terhadap ejaan campuran Indonesia/Inggris, imbuhan, dan salah
// dengar ringan dari pengenal suara.
import 'gyro_text.dart';

class GyroMatchHit<T> {
  final T item;

  /// 0..1: seberapa banyak kata judul yang disebut di ucapan.
  final double score;

  /// Jumlah kata khas (bukan kata umum) judul yang cocok.
  final int strong;

  /// Judul yang paling cocok dari item ini.
  final String title;

  const GyroMatchHit(this.item, this.score, this.strong, this.title);
}

class GyroMatchResult<T> {
  /// Item yang jelas dimaksud, atau null.
  final GyroMatchHit<T>? best;

  /// Bila lebih dari satu item sama-sama cocok: kandidat untuk ditanyakan.
  final List<GyroMatchHit<T>> ambiguous;

  const GyroMatchResult(this.best, this.ambiguous);

  bool get isAmbiguous => best == null && ambiguous.length > 1;
}

class GyroMatch {
  GyroMatch._();

  /// Kata yang terlalu umum di judul praktikum: tetap dihitung tapi ringan,
  /// dan tidak cukup sendirian untuk dianggap cocok.
  static const Set<String> _generic = {
    'tugas',
    'praktikum',
    'pertemuan',
    'modul',
    'materi',
    'kuis',
    'quiz',
    'laporan',
    'implementasi',
    'pengenalan',
    'dasar',
    'membuat',
    'pembuatan',
    'buat',
    'aplikasi',
    'sederhana',
    'menggunakan',
    'dengan',
    'dan',
    'pada',
    'untuk',
    'yang',
    'dari',
    'ke',
    'di',
    'the',
    'and',
    'of',
    'with',
    'to',
    'in',
    'on',
    'for',
    'studi',
    'kasus',
    'latihan',
    'pre',
    'post',
    'test',
    'tes',
    'project',
    'proyek',
    'mini',
    'bagian',
    'part',
    'lanjutan',
    'lanjut',
    'praktik',
    'analisis',
    'perancangan',
    'desain',
    'sistem',
    'data',
    'program',
    'pemrograman',
    'konsep',
    'penerapan',
    'pemahaman',
    'teori',
    'rusak',
    'kerusakan',
    'tidak',
    'bisa',
    'lab',
    'meja',
    'pc',
    'nomor',
  };

  /// Kata perintah/percakapan di ucapan yang tidak pernah jadi bagian judul.
  static const Set<String> _queryStop = {
    'cari',
    'carikan',
    'buka',
    'bukakan',
    'tolong',
    'kumpul',
    'kumpulkan',
    'mengumpulkan',
    'dikumpulkan',
    'dikumpul',
    'ngumpulin',
    'belum',
    'sudah',
    'udah',
    'sedang',
    'lagi',
    'berjalan',
    'sekarang',
    'aku',
    'kamu',
    'saya',
    'gue',
    'mau',
    'ingin',
    'pengen',
    'dong',
    'ya',
    'yaa',
    'oke',
    'ok',
    'coba',
    'lihat',
    'liat',
    'cek',
    'kerjakan',
    'kerja',
    'kapan',
    'deadline',
    'nilai',
    'berapa',
    'ada',
    'apa',
    'gyro',
    'hari',
    'ini',
    'besok',
    'yang',
    'itu',
    'nih',
    'sih',
    'deh',
    'kok',
    'tampilkan',
    'tunjukkan',
    'kasih',
    'tahu',
    'mana',
    'dimana',
    'tentang',
    'soal',
    'judul',
    'namanya',
    'judulnya',
    'upload',
    'unggah',
    'kirim',
    'submit',
    'selesaikan',
    'mulai',
    'open',
    'search',
    'find',
    'please',
    'tolongin',
    'bantu',
    'bantuin',
    'gimana',
    'bagaimana',
    'jadi',
    'terus',
    'lalu',
    'juga',
    'aja',
    'saja',
  };

  /// Padanan Inggris/Indonesia dan ejaan umum → satu bentuk.
  static const Map<String, String> _canon = {
    'management': 'manajemen',
    'manajement': 'manajemen',
    'managemen': 'manajemen',
    'implementation': 'implementasi',
    'application': 'aplikasi',
    'app': 'aplikasi',
    'apps': 'aplikasi',
    'regression': 'regresi',
    'classification': 'klasifikasi',
    'clustering': 'klaster',
    'cluster': 'klaster',
    'network': 'jaringan',
    'networking': 'jaringan',
    'algorithm': 'algoritma',
    'algoritme': 'algoritma',
    'analysis': 'analisis',
    'analisa': 'analisis',
    'design': 'desain',
    'system': 'sistem',
    'component': 'komponen',
    'navigation': 'navigasi',
    'authentication': 'autentikasi',
    'otentikasi': 'autentikasi',
    'auth': 'autentikasi',
    'integration': 'integrasi',
    'validation': 'validasi',
    'introduction': 'pengenalan',
    'intro': 'pengenalan',
    'basic': 'dasar',
    'basics': 'dasar',
    'structure': 'struktur',
    'function': 'fungsi',
    'functions': 'fungsi',
    'variable': 'variabel',
    'variables': 'variabel',
    'database': 'basisdata',
    'normalization': 'normalisasi',
    'query': 'kueri',
    'queries': 'kueri',
    'stet': 'state',
    'steit': 'state',
    'widgets': 'widget',
    'layouts': 'layout',
    'models': 'model',
    'testing': 'pengujian',
    'routing': 'rute',
    'route': 'rute',
    'storage': 'penyimpanan',
    'notification': 'notifikasi',
    'notifications': 'notifikasi',
    'animation': 'animasi',
    'animations': 'animasi',
  };

  static List<String> tokens(String s, {Set<String> drop = const {}}) {
    final out = <String>[];
    final raw = gyroNormalize(s).split(' ');
    for (var i = 0; i < raw.length; i++) {
      var t = raw[i];
      if (t.isEmpty) continue;
      // "basis data" → satu kata, sama dengan "database"
      if (t == 'basis' && i + 1 < raw.length && raw[i + 1] == 'data') {
        t = 'basisdata';
        i++;
      }
      t = _canon[t] ?? t;
      if (drop.contains(t)) continue;
      out.add(t);
    }
    return out;
  }

  static int _lev(String a, String b, int cap) {
    if ((a.length - b.length).abs() > cap) return cap + 1;
    var prev = List<int>.generate(b.length + 1, (j) => j);
    for (var i = 1; i <= a.length; i++) {
      final cur = List<int>.filled(b.length + 1, 0);
      cur[0] = i;
      var rowMin = cur[0];
      for (var j = 1; j <= b.length; j++) {
        final cost = a.codeUnitAt(i - 1) == b.codeUnitAt(j - 1) ? 0 : 1;
        final v = [
          prev[j] + 1,
          cur[j - 1] + 1,
          prev[j - 1] + cost,
        ].reduce((x, y) => x < y ? x : y);
        cur[j] = v;
        if (v < rowMin) rowMin = v;
      }
      if (rowMin > cap) return cap + 1;
      prev = cur;
    }
    return prev[b.length];
  }

  /// Kemiripan dua kata: 1 sama, 0.85 mirip (imbuhan/salah ketik), 0 beda.
  static double similarity(String a, String b) {
    if (a == b) return 1;
    if (gyroStem(a) == gyroStem(b)) return 1;
    final n = a.length < b.length ? a.length : b.length;
    if (n < 5) return 0; // kata pendek harus persis
    if (a.startsWith(b) || b.startsWith(a)) return 0.85;
    final cap = n >= 8 ? 2 : 1;
    return _lev(a, b, cap) <= cap ? 0.85 : 0;
  }

  /// (skor, jumlah kata khas cocok) judul terhadap kata-kata ucapan.
  static (double, int) score(List<String> query, String title) {
    final t = tokens(title);
    if (t.isEmpty || query.isEmpty) return (0, 0);
    var got = 0.0, total = 0.0;
    var strong = 0;
    for (final w in t) {
      final isNum = int.tryParse(w) != null;
      final generic = _generic.contains(w) || w.length < 2;
      final weight = generic ? 0.25 : (isNum ? 0.5 : 1.0);
      var best = 0.0;
      for (final q in query) {
        final s = isNum ? (q == w ? 1.0 : 0.0) : similarity(q, w);
        if (s > best) best = s;
        if (best == 1) break;
      }
      total += weight;
      got += weight * best;
      if (!generic && !isNum && best >= 0.8) strong++;
    }
    return (total == 0 ? 0 : got / total, strong);
  }

  /// Urutkan [items] menurut kecocokan judulnya dengan [text]. Kata pada
  /// [ignore] (mis. nama praktikum yang sudah dikenali) tidak ikut dihitung.
  static List<GyroMatchHit<T>> rank<T>(
    String text,
    Iterable<T> items,
    List<String> Function(T item) titlesOf, {
    String? ignore,
  }) {
    final drop = {..._queryStop, if (ignore != null) ...tokens(ignore)};
    final q = tokens(text, drop: drop);
    if (q.isEmpty) return const [];
    final hits = <GyroMatchHit<T>>[];
    for (final it in items) {
      GyroMatchHit<T>? top;
      for (final title in titlesOf(it)) {
        if (title.trim().isEmpty) continue;
        final (s, strong) = score(q, title);
        if (strong == 0) continue;
        if (top == null ||
            strong > top.strong ||
            (strong == top.strong && s > top.score)) {
          top = GyroMatchHit(it, s, strong, title);
        }
      }
      if (top != null) hits.add(top);
    }
    hits.sort((a, b) {
      final c = b.strong.compareTo(a.strong);
      return c != 0 ? c : b.score.compareTo(a.score);
    });
    return hits;
  }

  /// Item yang judulnya jelas disebut, atau kandidat bila masih ambigu.
  static GyroMatchResult<T> find<T>(
    String text,
    Iterable<T> items,
    List<String> Function(T item) titlesOf, {
    String? ignore,
  }) {
    final hits = rank(text, items, titlesOf, ignore: ignore);
    if (hits.isEmpty) return GyroMatchResult<T>(null, const []);
    final top = hits.first;
    final accepted =
        top.score >= 0.5 ||
        top.strong >= 2 ||
        (hits.length == 1 && top.score >= 0.3);
    if (!accepted) return GyroMatchResult<T>(null, const []);
    final rivals = hits
        .where(
          (h) => h.strong == top.strong && (top.score - h.score).abs() < 0.12,
        )
        .toList();
    if (rivals.length > 1) return GyroMatchResult<T>(null, rivals);
    return GyroMatchResult<T>(top, const []);
  }
}
