// Ekstraksi entitas dari perintah Gyro: hari, nomor pertemuan/meja/lab,
// mata praktikum, kode laporan, format file, jenis izin.
import 'gyro_match.dart';
import 'gyro_text.dart';

class GyroEntities {
  /// Indeks hari jadwal: 0 = Senin … 5 = Sabtu. Null bila tidak disebut.
  final int? dayIndex;

  /// Label hari yang diucapkan ("hari ini", "besok", "Kamis").
  final String? dayLabel;
  final bool weekScope; // "minggu ini"
  final int? meeting; // pertemuan / modul
  final int? desk; // meja / pc
  final int? labNumber; // Lab Jaringan N
  final int? number; // angka lain yang berdiri sendiri
  final String? courseId;
  final String? courseName;
  final String? ticketCode; // LK-0012
  final String? format; // pdf | xlsx
  final String? leaveType; // sakit | keluarga | lainnya

  const GyroEntities({
    this.dayIndex,
    this.dayLabel,
    this.weekScope = false,
    this.meeting,
    this.desk,
    this.labNumber,
    this.number,
    this.courseId,
    this.courseName,
    this.ticketCode,
    this.format,
    this.leaveType,
  });

  String? get labName => labNumber == null ? null : 'Lab Jaringan $labNumber';

  @override
  String toString() => [
    if (dayIndex != null) 'hari=$dayIndex($dayLabel)',
    if (weekScope) 'mingguIni',
    if (meeting != null) 'pertemuan=$meeting',
    if (desk != null) 'meja=$desk',
    if (labNumber != null) 'lab=$labNumber',
    if (number != null) 'angka=$number',
    if (courseId != null) 'kursus=$courseId',
    if (ticketCode != null) 'kode=$ticketCode',
    if (format != null) 'format=$format',
    if (leaveType != null) 'izin=$leaveType',
  ].join(' ');
}

/// Kandidat mata praktikum untuk dicocokkan (id + nama lengkap).
class GyroCourseRef {
  final String id;
  final String name;
  const GyroCourseRef(this.id, this.name);
}

class GyroEntityExtractor {
  static const Map<String, int> _numberWords = {
    'nol': 0,
    'satu': 1,
    'dua': 2,
    'tiga': 3,
    'empat': 4,
    'lima': 5,
    'enam': 6,
    'tujuh': 7,
    'delapan': 8,
    'sembilan': 9,
    'sepuluh': 10,
    'sebelas': 11,
    'pertama': 1,
    'kedua': 2,
    'ketiga': 3,
    'keempat': 4,
    'kelima': 5,
    'keenam': 6,
    'ketujuh': 7,
    'kedelapan': 8,
  };

  static const List<String> _dayNames = [
    'senin',
    'selasa',
    'rabu',
    'kamis',
    'jumat',
    'sabtu',
    'minggu',
  ];
  static const List<String> _dayLabels = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];

  /// Ubah kata bilangan ("dua belas", "dua puluh lima") menjadi angka.
  static List<String> _numerize(List<String> toks) {
    final out = <String>[];
    var i = 0;
    while (i < toks.length) {
      final t = toks[i];
      final base = _numberWords[t];
      if (base != null && !t.startsWith('ke')) {
        // "dua belas", "dua puluh", "dua puluh lima"
        if (i + 1 < toks.length && toks[i + 1] == 'belas') {
          out.add('${10 + base}');
          i += 2;
          continue;
        }
        if (i + 1 < toks.length && toks[i + 1] == 'puluh') {
          var v = base * 10;
          i += 2;
          if (i < toks.length &&
              _numberWords[toks[i]] != null &&
              !toks[i].startsWith('ke')) {
            v += _numberWords[toks[i]]!;
            i++;
          }
          out.add('$v');
          continue;
        }
        out.add('$base');
        i++;
        continue;
      }
      if (t == 'sebelas') {
        out.add('11');
        i++;
        continue;
      }
      if (base != null) {
        out.add('$base'); // pertama, kedua, ...
        i++;
        continue;
      }
      out.add(t);
      i++;
    }
    return out;
  }

  static int? _numAfter(List<String> toks, Set<String> keys) {
    for (var i = 0; i < toks.length - 1; i++) {
      if (keys.contains(toks[i])) {
        // lewati kata penghubung: "pertemuan ke 5", "meja nomor 12"
        var j = i + 1;
        while (j < toks.length &&
            (toks[j] == 'ke' || toks[j] == 'nomor' || toks[j] == 'no')) {
          j++;
        }
        if (j < toks.length) {
          final v = int.tryParse(toks[j]);
          if (v != null) return v;
        }
      }
    }
    return null;
  }

  /// Singkatan otomatis: "Pemrograman Mobile" → pemob, pm, "pemrograman mobile".
  static Set<String> aliasesFor(String name) {
    final words = gyroNormalize(
      name,
    ).split(' ').where((w) => w.isNotEmpty).toList();
    final a = <String>{words.join(' ')};
    if (words.length >= 2) {
      // suku kata awal: "pemmob", "basdat"; inisial 2 huruf sengaja tidak
      // dipakai karena mudah bentrok dengan kata biasa ("di", "pm").
      a.add(words.map((w) => w.length >= 3 ? w.substring(0, 3) : w).join());
    }
    a.addAll(words.where((w) => w.length >= 5 && !_genericWords.contains(w)));
    return a;
  }

  static const Set<String> _genericWords = {
    'pemrograman',
    'praktikum',
    'sistem',
    'dasar',
    'lanjut',
    'komputer',
    'teknologi',
    'informasi',
  };

  static const Map<String, List<String>> _knownAliases = {
    'pemrograman mobile': ['pemob', 'mobile', 'flutter', 'kom c'],
    'basis data': ['basdat', 'database', 'db', 'sql'],
    'desain interaksi': ['imk', 'desain', 'ui ux', 'interaksi'],
    'jaringan komputer': ['jarkom', 'jaringan'],
    'pemrograman web': ['pemweb', 'web'],
    'struktur data': ['strukdat'],
  };

  static GyroEntities extract(
    String text, {
    List<GyroCourseRef> courses = const [],
    DateTime? now,
  }) {
    final norm = gyroNormalize(text);
    final toks = _numerize(norm.split(' ').where((t) => t.isNotEmpty).toList());
    final joined = ' ${toks.join(' ')} ';
    final today = now ?? DateTime.now();

    // Hari
    int? dayIndex;
    String? dayLabel;
    var week = false;
    int weekdayToIndex(int weekday) => weekday - 1; // Senin=1 → 0, Minggu=7 → 6
    if (joined.contains(' hari ini ') ||
        joined.contains(' sekarang ') ||
        joined.contains(' nanti ')) {
      dayIndex = weekdayToIndex(today.weekday);
      dayLabel = 'hari ini';
    } else if (joined.contains(' lusa ')) {
      dayIndex = weekdayToIndex(today.add(const Duration(days: 2)).weekday);
      dayLabel = 'lusa';
    } else if (joined.contains(' besok ')) {
      dayIndex = weekdayToIndex(today.add(const Duration(days: 1)).weekday);
      dayLabel = 'besok';
    } else if (joined.contains(' kemarin ')) {
      dayIndex = weekdayToIndex(
        today.subtract(const Duration(days: 1)).weekday,
      );
      dayLabel = 'kemarin';
    }
    if (joined.contains(' minggu ini ') ||
        joined.contains(' seminggu ') ||
        joined.contains(' minggu depan ')) {
      week = true;
    }
    // "hari apa aja / kapan saja / semua jadwal" tanpa hari tertentu = seminggu
    if (dayIndex == null &&
        (joined.contains(' hari apa ') ||
            joined.contains(' kapan aja ') ||
            joined.contains(' kapan saja ') ||
            joined.contains(' semua jadwal ') ||
            joined.contains(' jadwal lengkap ') ||
            joined.contains(' tiap hari ') ||
            joined.contains(' setiap hari ') ||
            joined.contains(' sepekan '))) {
      week = true;
    }
    for (var d = 0; d < _dayNames.length; d++) {
      // "minggu" hanya dihitung hari bila tidak diikuti ini/depan
      if (_dayNames[d] == 'minggu' && week) continue;
      if (joined.contains(' ${_dayNames[d]} ')) {
        dayIndex = d;
        dayLabel = _dayLabels[d];
      }
    }

    // Nomor
    final meeting = _numAfter(toks, const {
      'pertemuan',
      'modul',
      'minggu',
      'pekan',
      'sesi',
    });
    final desk = _numAfter(toks, const {'meja', 'pc', 'komputer', 'kursi'});
    int? lab = _numAfter(toks, const {'lab', 'laboratorium'});
    lab ??= _numAfter(toks, const {'jaringan'});
    if (lab != null && (lab < 1 || lab > 4)) lab = null;

    // Kode laporan: "lk 0012", "lk-12", "laporan nomor 15"
    String? code;
    final lk =
        RegExp(r' lk (\d{1,4}) ').firstMatch(joined) ??
        RegExp(r' lk(\d{1,4}) ').firstMatch(joined);
    if (lk != null) {
      code = 'LK-${lk.group(1)!.padLeft(4, '0')}';
    } else {
      final n = _numAfter(toks, const {'laporan', 'tiket'});
      if (n != null) code = 'LK-${n.toString().padLeft(4, '0')}';
    }

    int? loose;
    for (final t in toks) {
      final v = int.tryParse(t);
      if (v != null) {
        loose = v;
        break;
      }
    }

    // Format
    String? fmt;
    if (joined.contains(' pdf ')) fmt = 'pdf';
    if (joined.contains(' excel ') ||
        joined.contains(' xlsx ') ||
        joined.contains(' spreadsheet '))
      fmt = 'xlsx';

    // Jenis izin
    String? leave;
    if (joined.contains(' sakit ') ||
        joined.contains(' dokter ') ||
        joined.contains(' demam ')) {
      leave = 'sakit';
    } else if (joined.contains(' keluarga ') ||
        joined.contains(' duka ') ||
        joined.contains(' nikah')) {
      leave = 'keluarga';
    } else if (joined.contains(' izin ')) {
      leave = 'lainnya';
    }

    // Mata praktikum: cocokkan nama lengkap / singkatan
    String? courseId;
    String? courseName;
    var bestLen = 0;
    final aliasOf = <GyroCourseRef, Set<String>>{};
    final owners = <String, int>{};
    for (final c in courses) {
      final aliases = aliasesFor(c.name);
      final known = _knownAliases[gyroNormalize(c.name)];
      if (known != null) aliases.addAll(known);
      aliases.add(gyroNormalize(c.id));
      aliasOf[c] = aliases;
      for (final a in aliases) {
        owners[a] = (owners[a] ?? 0) + 1;
      }
    }
    for (final c in courses) {
      for (final a in aliasOf[c]!) {
        if (a.length < 2) continue;
        // Kata yang dimiliki beberapa praktikum ("desain" di Desain Interaksi
        // dan Analisis Desain Jaringan) tidak cukup untuk memilih salah satu.
        if ((owners[a] ?? 0) > 1) continue;
        if (joined.contains(' $a ') && a.length > bestLen) {
          bestLen = a.length;
          courseId = c.id;
          courseName = c.name;
        }
      }
    }

    // Tidak ada nama/singkatan yang persis: coba cocokkan longgar (salah
    // dengar pengenal suara: "mesin lerning", "pemrograman mobil").
    if (courseId == null && courses.isNotEmpty) {
      final m = GyroMatch.find(text, courses, (c) => [c.name]);
      final hit = m.best;
      if (hit != null && hit.strong >= 1) {
        courseId = hit.item.id;
        courseName = hit.item.name;
      }
    }

    return GyroEntities(
      dayIndex: dayIndex,
      dayLabel: dayLabel,
      weekScope: week,
      meeting: meeting,
      desk: desk,
      labNumber: lab,
      number: loose,
      courseId: courseId,
      courseName: courseName,
      ticketCode: code,
      format: fmt,
      leaveType: leave,
    );
  }
}
