// Otak Gyro: memahami kalimat pendek maupun panjang dan berbelit.
//
// Logika ini SAMA dengan referensi Python tool/gyro_brain/decide.py
// (diuji paritasnya). Langkah:
//  1. Peringkat intent untuk kalimat utuh (dibatasi peran yang login).
//  2. Kalimat dipecah di penghubung urutan ("terus", "lalu", "habis itu") jadi
//     klausa utama; anak kalimat alasan ("soalnya", "karena", "biar") dibuang.
//  3. Probabilitas = rata-rata (kalimat utuh, inti kalimat).
//  4. Kalimat panjang: sapaan/basa-basi tidak boleh mengalahkan perintah nyata.
//  5. Dua perintah dalam satu kalimat → dijalankan berurutan.
//  6. Ragu → Gyro bertanya balik dengan pilihan.
import 'gyro_entities.dart';
import 'gyro_intent_model.dart';
import 'gyro_text.dart';

class GyroUnderstanding {
  final String text;
  final GyroIntentScore top;
  final List<GyroIntentScore> alternatives;
  final GyroEntities entities;

  /// Bila perintah jelas milik peran lain, berisi nama peran itu.
  final String? foreignRole;
  final String? foreignIntent;

  /// Lebih dari satu perintah dalam satu kalimat (urut sesuai ucapan).
  final List<GyroUnderstanding> parts;

  /// Pilihan klarifikasi bila Gyro ragu (kosong = yakin).
  final List<String> clarify;

  /// Intent ini hasil melanjutkan percakapan sebelumnya ("kalau basdat?").
  final bool isFollowUp;

  /// Pertanyaan di luar kemampuan Gyro (mis. "siapa presiden indonesia"):
  /// model menebak intent umum, tetapi kata kuncinya tidak ada.
  final bool outOfScope;

  const GyroUnderstanding({
    required this.text,
    required this.top,
    required this.alternatives,
    required this.entities,
    this.foreignRole,
    this.foreignIntent,
    this.parts = const [],
    this.clarify = const [],
    this.isFollowUp = false,
    this.outOfScope = false,
  });

  String get intent => top.intent;
  double get confidence => top.probability;
  bool get isMulti => parts.length >= 2;
  bool get needsClarification => clarify.length >= 2;

  /// Yakin = boleh langsung dieksekusi.
  bool get isConfident => top.probability >= 0.45;

  /// Sangat ragu (dan tidak ada pilihan klarifikasi) = minta mengulang.
  bool get isLost => top.probability < 0.15 && clarify.isEmpty;

  /// Salinan dengan intent dipaksa (dari pilihan klarifikasi).
  GyroUnderstanding forced(String intentName, String role) => GyroUnderstanding(
    text: text,
    top: GyroIntentScore(intentName, role, 1.0),
    alternatives: const [],
    entities: entities,
  );
}

class GyroBrain {
  final GyroIntentModel model;
  GyroBrain(this.model);

  /// Intent umum yang mudah "nyasar" dari pertanyaan bebas. Intent ini hanya
  /// diterima bila salah satu kata kuncinya muncul; tanpa itu → di luar
  /// kemampuan (contoh: "siapa presiden indonesia" bukan "siapa aku",
  /// "cuaca hari ini" bukan "jam berapa").
  static const Map<String, Set<String>> _cues = {
    'siapa_aku': {
      'aku',
      'saya',
      'gw',
      'gue',
      'gua',
      'ku',
      'aq',
      'sy',
      'akun',
      'akunku',
      'login',
      'masuk',
      'nama',
      'namaku',
      'diriku',
    },
    'tentang_gyro': {
      'kamu',
      'gyro',
      'kau',
      'lu',
      'lo',
      'loe',
      'mu',
      'dirimu',
      'kmu',
      'km',
      'anda',
      'namamu',
      'kamu?',
    },
    'waktu': {'jam', 'pukul', 'pkl', 'tanggal', 'tgl', 'waktu', 'hari apa'},
  };

  static bool _missingCue(String intent, List<String> toks) {
    final cues = _cues[intent];
    if (cues == null) return false;
    final joined = ' ${toks.join(' ')} ';
    for (final cue in cues) {
      if (cue.contains(' ') ? joined.contains(' $cue ') : toks.contains(cue)) {
        return false;
      }
    }
    return true;
  }

  /// Intent beda peran yang maknanya serumpun: tidak dianggap "fitur peran lain".
  static const Map<String, String> families = {
    'p_presensi': 'presensi',
    'p_scan_qr': 'presensi',
    'a_presensi_mengajar': 'presensi',
    'l_presensi_asisten': 'presensi',
    'p_jadwal': 'jadwal',
    'a_jadwal_mengajar': 'jadwal',
    'p_lapor_rusak': 'kerusakan',
    'p_status_laporan': 'kerusakan',
    'a_lapor_kendala': 'kerusakan',
    'l_laporan_kerusakan': 'kerusakan',
    'l_buka_laporan': 'kerusakan',
    'p_daftar_praktikum': 'praktikum',
    'p_buka_praktikum': 'praktikum',
    'a_praktikum_saya': 'praktikum',
    'p_sanggah': 'sanggah',
    'a_sanggahan': 'sanggah',
    'd_sanggahan': 'sanggah',
    'p_ujian': 'ujian',
    'a_ujian': 'ujian',
    'p_pilih_meja': 'meja',
    'p_meja_kosong': 'meja',
    'p_meja_saya': 'meja',
    'l_denah': 'meja',
    'l_meja_rusak': 'meja',
  };

  /// Intent baca-saja yang boleh dijawab untuk SEMUA peran.
  static const Set<String> universal = {'p_jadwal', 'p_pengumuman'};

  /// Kata penanda pertanyaan lanjutan ("kalau basdat?", "yang besok?").
  static const Set<String> _followMarkers = {
    'kalau',
    'kalo',
    'klo',
    'yang',
    'gimana',
    'bagaimana',
    'trus',
    'terus',
    'itu',
    'juga',
    'lagi',
    'lalu',
    'sama',
  };

  String display(String intent) => model.display[intent] ?? intent;
  String example(String intent) => model.examples[intent] ?? display(intent);

  // ---------------------------------------------------------------------------

  static int _match(List<String> toks, int i, List<List<String>> phrases) {
    for (final ph in phrases) {
      if (i + ph.length > toks.length) continue;
      var ok = true;
      for (var k = 0; k < ph.length; k++) {
        if (toks[i + k] != ph[k]) {
          ok = false;
          break;
        }
      }
      if (ok) return ph.length;
    }
    return 0;
  }

  /// Klausa utama → (inti tanpa anak kalimat alasan, klausa utuh).
  List<(List<String>, List<String>)> clauses(List<String> toks) {
    final mains = <List<String>>[];
    var cur = <String>[];
    var i = 0;
    while (i < toks.length) {
      final k = _match(toks, i, model.seqConnectors);
      if (k > 0) {
        if (cur.isNotEmpty) {
          mains.add(cur);
          cur = <String>[];
        }
        i += k;
        continue;
      }
      cur.add(toks[i]);
      i++;
    }
    if (cur.isNotEmpty) mains.add(cur);
    final out = <(List<String>, List<String>)>[];
    for (final c in mains) {
      final core = <String>[];
      for (var j = 0; j < c.length; j++) {
        if (core.length >= 2 && _match(c, j, model.subConnectors) > 0) break;
        core.add(c[j]);
      }
      out.add((core, c));
    }
    return out;
  }

  /// Inti keputusan (paritas dengan decide.py). Mengembalikan intent terpilih,
  /// peringkat, daftar multi-perintah, dan pilihan klarifikasi.
  ({
    String intent,
    double p,
    List<MapEntry<String, double>> ranked,
    List<(String, List<String>)> multi,
    List<String> clarify,
  })
  decide(String text, String role) {
    final toks = gyroNormalize(
      text,
    ).split(' ').where((t) => t.isNotEmpty).toList();
    final full = model.probabilities(text, role: role);
    final cl = clauses(toks);
    final coreText = [for (final c in cl) ...c.$1].join(' ');
    Map<String, double> pm = full;
    if (coreText.isNotEmpty && coreText != toks.join(' ')) {
      final core = model.probabilities(coreText, role: role);
      pm = {for (final k in full.keys) k: 0.5 * full[k]! + 0.5 * core[k]!};
    }
    final ranked = pm.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    var top = ranked.first;
    if (model.filler.contains(top.key) && toks.length >= 5) {
      for (final e in ranked.skip(1)) {
        if (!model.filler.contains(e.key) && e.value >= 0.12) {
          top = e;
          break;
        }
      }
    }
    if (model.weak.contains(top.key) && toks.length >= 6 && top.value < 0.5) {
      for (final e in ranked) {
        if (e.key != top.key &&
            !model.filler.contains(e.key) &&
            !model.weak.contains(e.key) &&
            e.value >= 0.10) {
          top = e;
          break;
        }
      }
    }
    // Multi-perintah
    var multi = <(String, List<String>)>[];
    if (cl.length >= 2) {
      for (final c in cl) {
        if (c.$1.length < 2) continue;
        final p = model.probabilities(c.$1.join(' '), role: role);
        var best = p.entries.first;
        for (final e in p.entries) {
          if (e.value > best.value) best = e;
        }
        if (!model.filler.contains(best.key) &&
            best.value >= 0.5 &&
            (multi.isEmpty || multi.last.$1 != best.key)) {
          multi.add((best.key, c.$2));
        }
      }
      if ({for (final m in multi) m.$1}.length < 2) multi = [];
    }
    // Klarifikasi
    MapEntry<String, double>? second;
    for (final e in ranked) {
      if (e.key != top.key) {
        second = e;
        break;
      }
    }
    final ambiguous =
        second != null &&
        top.value < 0.55 &&
        top.value - second.value < 0.15 &&
        !model.filler.contains(top.key) &&
        !model.filler.contains(second.key);
    var clarify = <String>[];
    if (multi.isEmpty) {
      final options =
          <String>[
                top.key,
                for (final e in ranked)
                  if (e.key != top.key && !model.filler.contains(e.key)) e.key,
              ]
              .where(
                (k) =>
                    !model.filler.contains(k) &&
                    (!model.weak.contains(k) || k == top.key),
              )
              .toList();
      if (top.value < 0.40) {
        clarify = options.take(3).toList();
      } else if (ambiguous) {
        clarify = [top.key, second.key];
      }
    }
    return (
      intent: top.key,
      p: top.value,
      ranked: ranked,
      multi: multi,
      clarify: clarify,
    );
  }

  GyroUnderstanding understand(
    String text, {
    required String role,
    List<GyroCourseRef> courses = const [],
    DateTime? now,
    GyroUnderstanding? previous,
  }) {
    final d = decide(text, role);
    final entities = GyroEntityExtractor.extract(
      text,
      courses: courses,
      now: now,
    );
    final roleOf = model.roles;
    GyroIntentScore score(String intent, double p) =>
        GyroIntentScore(intent, roleOf[intent] ?? 'all', p);

    // Multi-perintah: entitas tiap klausa, yang kosong diwarisi dari kalimat utuh.
    if (d.multi.length >= 2) {
      final parts = <GyroUnderstanding>[
        for (final m in d.multi)
          GyroUnderstanding(
            text: m.$2.join(' '),
            top: score(m.$1, 1.0),
            alternatives: const [],
            entities: _inherit(
              GyroEntityExtractor.extract(
                m.$2.join(' '),
                courses: courses,
                now: now,
              ),
              entities,
            ),
          ),
      ];
      return GyroUnderstanding(
        text: text,
        top: parts.first.top,
        alternatives: const [],
        entities: entities,
        parts: parts,
      );
    }

    // Pertanyaan lanjutan: kalimat pendek + (penanda lanjutan / hanya entitas)
    final toks = gyroNormalize(
      text,
    ).split(' ').where((t) => t.isNotEmpty).toList();
    final prev = previous;
    final hasEntity =
        entities.courseId != null ||
        entities.dayIndex != null ||
        entities.weekScope ||
        entities.meeting != null ||
        entities.labNumber != null ||
        entities.desk != null ||
        entities.format != null;
    final weakNow =
        d.p < 0.55 || model.filler.contains(d.intent) || d.clarify.isNotEmpty;
    // "besok hujan ga?" sesudah "absen" bukan lanjutan presensi.
    final confidentOutside = d.intent == 'di_luar' && d.p >= 0.45;
    if (prev != null &&
        !confidentOutside &&
        !prev.isMulti &&
        !model.filler.contains(prev.intent) &&
        toks.length <= 5 &&
        hasEntity &&
        (weakNow || toks.any(_followMarkers.contains))) {
      final sameAsBefore = d.intent == prev.intent;
      if (weakNow ||
          sameAsBefore ||
          (toks.any(_followMarkers.contains) && d.p < 0.8)) {
        return GyroUnderstanding(
          text: text,
          top: score(prev.intent, 1.0),
          alternatives: const [],
          entities: _inherit(
            entities,
            prev.entities,
            keepDay: entities.dayIndex == null && !entities.weekScope,
          ),
          isFollowUp: true,
        );
      }
    }

    // Fitur peran lain?
    final global = model.rank(text, top: 5);
    String? foreignRole;
    String? foreignIntent;
    final g = global.first;
    if (g.role != 'all' && g.role != role && g.probability >= 0.55) {
      var pMasked = 0.0;
      for (final s in global) {
        if (s.intent == d.intent) pMasked = s.probability;
      }
      final sameFamily =
          families[g.intent] != null &&
          families[g.intent] == families[d.intent];
      if (pMasked < 0.25 && !sameFamily) {
        foreignRole = g.role;
        foreignIntent = g.intent;
      }
    }
    if (foreignIntent != null && universal.contains(foreignIntent)) {
      return GyroUnderstanding(
        text: text,
        top: GyroIntentScore(foreignIntent, 'all', g.probability),
        alternatives: const [],
        entities: entities,
      );
    }
    // Kelas latih "di_luar" (pengetahuan umum, cuaca, pesan makanan, ...),
    // intent umum tanpa kata kuncinya, kalimat tanpa satu kata pun yang
    // dikenal, atau ragu di antara obrolan & "di_luar" → di luar kemampuan.
    final unknownWords =
        toks.isNotEmpty &&
        !toks.any(model.knowsWord) &&
        entities.number == null;
    final top2 = [for (final e in d.ranked.take(2)) e.key];
    final fillerVsOutside =
        d.clarify.isNotEmpty &&
        model.filler.contains(d.intent) &&
        top2.contains('di_luar');
    if (foreignRole == null &&
        (d.intent == 'di_luar' ||
            unknownWords ||
            fillerVsOutside ||
            (d.clarify.isEmpty && _missingCue(d.intent, toks)))) {
      return GyroUnderstanding(
        text: text,
        top: score(d.intent, d.p),
        alternatives: const [],
        entities: entities,
        outOfScope: true,
      );
    }
    return GyroUnderstanding(
      text: text,
      top: score(d.intent, d.p),
      alternatives: [
        for (final e in d.ranked.skip(1).take(2)) score(e.key, e.value),
      ],
      entities: entities,
      foreignRole: foreignRole,
      foreignIntent: foreignIntent,
      clarify: foreignRole == null ? d.clarify : const [],
    );
  }

  /// Isi entitas kosong dari [base] (mata praktikum, pertemuan, lab, ...).
  static GyroEntities _inherit(
    GyroEntities own,
    GyroEntities base, {
    bool keepDay = false,
  }) => GyroEntities(
    dayIndex: own.dayIndex ?? (keepDay ? base.dayIndex : null),
    dayLabel: own.dayLabel ?? (keepDay ? base.dayLabel : null),
    weekScope: own.weekScope || (keepDay && base.weekScope),
    meeting: own.meeting ?? base.meeting,
    desk: own.desk ?? base.desk,
    labNumber: own.labNumber ?? base.labNumber,
    number: own.number ?? base.number,
    courseId: own.courseId ?? base.courseId,
    courseName: own.courseName ?? base.courseName,
    ticketCode: own.ticketCode ?? base.ticketCode,
    format: own.format ?? base.format,
    leaveType: own.leaveType ?? base.leaveType,
  );
}
