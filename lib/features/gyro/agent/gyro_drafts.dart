// Gyro menyusun isian form dari ucapan pengguna (alasan izin, deskripsi
// kerusakan, isi pengumuman). Pengguna tetap bisa mengedit sebelum mengirim.
import '../brain/gyro_text.dart';

class GyroDrafts {
  GyroDrafts._();

  /// Kata perintah/basa-basi yang dibuang dari isi draf.
  static const Set<String> _noise = {
    'gyro',
    'tolong',
    'dong',
    'ya',
    'yah',
    'deh',
    'sih',
    'nih',
    'please',
    'mohon',
    'bantu',
    'bisa',
    'coba',
    'hei',
    'halo',
    'eh',
    'hmm',
    'anu',
    'oke',
    'aku',
    'saya',
    'mau',
    'ingin',
    'pengen',
    'minta',
    'buatkan',
    'buat',
    'bikin',
    'laporkan',
    'lapor',
    'laporan',
    'kerusakan',
    'umumkan',
    'umumin',
    'kabari',
    'kabarin',
    'informasikan',
    'sampaikan',
    'pengumuman',
    'ajukan',
    'izin',
    'catat',
    'dicatat',
    'sebagai',
    'kendala',
    'ke',
    'kepada',
    'semua',
    'praktikan',
    'mahasiswa',
    'laboran',
    'asisten',
    'kalau',
    'kalo',
    'bahwa',
    'jadi',
    'gini',
    'tadi',
    'sekarang',
    'juga',
    'tuh',
    'kok',
    'yang',
    'itu',
    'ini',
    'dan',
    'terus',
    'lalu',
    'habis',
  };

  static String _sentence(String s) {
    final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
    if (t.isEmpty) return t;
    final cap = t[0].toUpperCase() + t.substring(1);
    return RegExp(r'[.!?]$').hasMatch(cap) ? cap : '$cap.';
  }

  /// Ambil inti isi dari ucapan: bagian setelah "kalau/bahwa" bila ada,
  /// lalu buang kata perintah di awal kalimat.
  static String core(String utterance) {
    final norm = gyroNormalize(utterance);
    var toks = norm.split(' ').where((t) => t.isNotEmpty).toList();
    for (final key in const ['bahwa', 'kalau', 'kalo']) {
      final i = toks.indexOf(key);
      if (i >= 0 && i < toks.length - 2) {
        toks = toks.sublist(i + 1);
        break;
      }
    }
    // potong permintaan di ekor kalimat ("... tolong bantu bikin suratnya")
    for (var i = 3; i < toks.length; i++) {
      if (const {
        'tolong',
        'bantu',
        'mohon',
        'minta',
        'please',
      }.contains(toks[i])) {
        toks = toks.sublist(0, i);
        break;
      }
    }
    var start = 0;
    while (start < toks.length && _noise.contains(toks[start])) {
      start++;
    }
    var end = toks.length;
    while (end > start && _noise.contains(toks[end - 1])) {
      end--;
    }
    return toks
        .sublist(start, end)
        .map((w) => w == 'aku' ? 'saya' : w)
        .join(' ');
  }

  // ---------------------------------------------------------------------------
  // Praktikan — izin
  // ---------------------------------------------------------------------------

  /// Alasan izin (min. 10 huruf, sesuai validasi form).
  static String leaveReason(
    String utterance, {
    required bool sick,
    required String course,
    required int meeting,
  }) {
    final detail = core(utterance);
    final base = sick
        ? 'Saya sedang sakit sehingga tidak dapat mengikuti praktikum $course pertemuan $meeting.'
        : 'Saya berhalangan hadir pada praktikum $course pertemuan $meeting.';
    final words = detail.split(' ').where((w) => w.isNotEmpty).length;
    if (words >= 4) return '$base Keterangan: ${_sentence(detail)}';
    return base;
  }

  // ---------------------------------------------------------------------------
  // Kerusakan (praktikan): 0 PC/Monitor, 1 Keyboard & Mouse, 2 Jaringan, 3 Software
  // ---------------------------------------------------------------------------

  static int damageCategory(String utterance) {
    final t = ' ${gyroNormalize(utterance)} ';
    bool has(List<String> w) => w.any((x) => t.contains(' $x'));
    if (has(['keyboard', 'mouse', 'tombol', 'kibor', 'klik'])) return 1;
    if (has([
      'internet',
      'wifi',
      'jaringan',
      'koneksi',
      'lan',
      'kabel',
      'sinyal',
    ]))
      return 2;
    if (has([
      'software',
      'aplikasi',
      'android studio',
      'vscode',
      'vs code',
      'flutter',
      'install',
      'lisensi',
      'program',
    ])) {
      return 3;
    }
    return 0;
  }

  static String damageDescription(String utterance, {int? desk}) {
    final detail = core(utterance);
    if (detail.split(' ').where((w) => w.isNotEmpty).length >= 2)
      return _sentence(detail);
    const names = [
      'PC / monitor',
      'Keyboard atau mouse',
      'Jaringan',
      'Software',
    ];
    final where = desk != null
        ? ' di Meja ${desk.toString().padLeft(2, '0')}'
        : '';
    return '${names[damageCategory(utterance)]}$where bermasalah, mohon dicek.';
  }

  // ---------------------------------------------------------------------------
  // Kendala lab (aslab): 0 PC, 1 Proyektor, 2 AC, 3 Jaringan, 4 Software
  // ---------------------------------------------------------------------------

  static int labIssueCategory(String utterance) {
    final t = ' ${gyroNormalize(utterance)} ';
    bool has(List<String> w) => w.any((x) => t.contains(' $x'));
    if (has(['proyektor', 'projector', 'infocus', 'layar proyektor'])) return 1;
    if (has(['ac', 'pendingin', 'kipas', 'panas'])) return 2;
    if (has(['internet', 'wifi', 'jaringan', 'koneksi', 'lan', 'sinyal']))
      return 3;
    if (has([
      'software',
      'aplikasi',
      'install',
      'lisensi',
      'android studio',
      'vscode',
    ]))
      return 4;
    return 0;
  }

  // ---------------------------------------------------------------------------
  // Pengumuman (aslab): 0 Perubahan Jadwal, 1 Umum, 2 Penting
  // ---------------------------------------------------------------------------

  static ({int kategori, String judul, String isi}) announcement(
    String utterance,
  ) {
    final t = ' ${gyroNormalize(utterance)} ';
    bool has(List<String> w) => w.any((x) => t.contains(' $x'));
    final libur = has([
      'libur',
      'diliburkan',
      'ditiadakan',
      'dibatalkan',
      'batal',
      'tidak ada praktikum',
    ]);
    final jadwal =
        libur ||
        has([
          'diundur',
          'dimajukan',
          'dipindah',
          'pindah',
          'jadwal',
          'ruangan',
          'jam',
        ]);
    final penting = has(['penting', 'wajib', 'segera', 'darurat', 'harap']);
    final kategori = jadwal ? 0 : (penting ? 2 : 1);
    final judul = libur
        ? 'Praktikum Diliburkan'
        : jadwal
        ? 'Perubahan Jadwal Praktikum'
        : penting
        ? 'Informasi Penting Praktikum'
        : 'Informasi Praktikum';
    final detail = core(utterance);
    final isi = detail.split(' ').where((w) => w.isNotEmpty).length >= 2
        ? 'Halo semuanya, ${_sentence(detail)[0].toLowerCase()}${_sentence(detail).substring(1)} Terima kasih.'
        : '';
    return (kategori: kategori, judul: judul, isi: isi);
  }
}
