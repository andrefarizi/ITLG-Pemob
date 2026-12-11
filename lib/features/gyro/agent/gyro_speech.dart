// Telinga & mulut Gyro: speech-to-text (bahasa Indonesia) dan text-to-speech
// bernada natural, ekspresif, hangat, dan imut sesuai karakter maskot Gyro.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'gyro_eleven.dart';

/// Pilihan karakter suara Gyro yang bisa disesuaikan pengguna.
enum GyroVoiceStyle {
  ceriaImut(
    code: 'ceria',
    label: 'Ceria & Imut (Rekomendasi)',
    subtitle: 'Suara natural hangat dengan intonasi ceria & ekspresif',
    basePitch: 1.08,
    baseRate: 1.03,
  ),
  ramahNatural(
    code: 'ramah',
    label: 'Ramah & Natural',
    subtitle: 'Nada santai mengalir seperti teman ngobrol sehari-hari',
    basePitch: 1.02,
    baseRate: 1.00,
  ),
  mungilLucu(
    code: 'mungil',
    label: 'Mungil & Gemas',
    subtitle: 'Nada sedikit lebih mungil, lincah, dan menggemaskan',
    basePitch: 1.15,
    baseRate: 1.05,
  );

  final String code;
  final String label;
  final String subtitle;
  final double basePitch;
  final double baseRate;

  const GyroVoiceStyle({
    required this.code,
    required this.label,
    required this.subtitle,
    required this.basePitch,
    required this.baseRate,
  });

  static GyroVoiceStyle fromCode(String? code) {
    for (final s in GyroVoiceStyle.values) {
      if (s.code == code) return s;
    }
    return GyroVoiceStyle.ceriaImut;
  }
}

/// Nuansa emosi kalimat agar intonasi suara tidak datar seperti robot.
enum GyroVoiceTone { neutral, cheerful, playful, curious, gentle, pouty }

/// Satu potongan klausa ucap beserta nada, tempo, dan jeda napas alaminya.
class GyroSpeechClause {
  final String text;
  final double pitch;
  final double rate;
  final int pauseAfterMs;

  const GyroSpeechClause({
    required this.text,
    required this.pitch,
    required this.rate,
    required this.pauseAfterMs,
  });
}

/// Mesin prosodi & normalisasi bahasa Indonesia lisan agar terdengar seperti
/// manusia sungguhan berbicara (bukan membaca simbol/angka secara kaku).
class GyroProsody {
  GyroProsody._();

  static final RegExp _emojiRegex = RegExp(
    r'[\u{1F300}-\u{1FAFF}\u{2600}-\u{27BF}\u{FE00}-\u{FE0F}\u{200D}]',
    unicode: true,
  );

  static final RegExp _timeRangeRegex = RegExp(
    r'\b([01]?\d|2[0-3])[:.]([0-5]\d)\s*(?:–|—|-|sampai)\s*([01]?\d|2[0-3])[:.]([0-5]\d)(?:\s*WIB)?\b',
    caseSensitive: false,
  );

  static final RegExp _clockWibRegex = RegExp(
    r'\b(?:pukul\s+|jam\s+)?([01]?\d|2[0-3])[:.]([0-5]\d)\s*WIB\b',
    caseSensitive: false,
  );

  static final RegExp _pukulClockRegex = RegExp(
    r'\b(pukul|jam)\s+([01]?\d|2[0-3])[:.]([0-5]\d)\b',
    caseSensitive: false,
  );

  /// Ubah teks tertulis UI menjadi bahasa lisan Indonesia yang luwes.
  static String humanize(String raw) {
    if (raw.trim().isEmpty) return '';
    var s = raw.replaceAll(_emojiRegex, '');

    // Normalisasi rentang jam: "08:00–09:40 WIB" -> "jam 8 pagi sampai 9 lewat 40"
    s = s.replaceAllMapped(_timeRangeRegex, (m) {
      final h1 = int.parse(m.group(1)!);
      final m1 = int.parse(m.group(2)!);
      final h2 = int.parse(m.group(3)!);
      final m2 = int.parse(m.group(4)!);
      return 'jam ${_spokenClock(h1, m1, includePeriod: true)} sampai ${_spokenClock(h2, m2, includePeriod: false)}';
    });

    // Normalisasi jam tunggal dengan WIB: "13:30 WIB" -> "jam 1 lewat 30 siang"
    s = s.replaceAllMapped(_clockWibRegex, (m) {
      final h = int.parse(m.group(1)!);
      final min = int.parse(m.group(2)!);
      return 'jam ${_spokenClock(h, min, includePeriod: true)}';
    });

    // Normalisasi "pukul 14.05" -> "jam 2 lewat 5 siang"
    s = s.replaceAllMapped(_pukulClockRegex, (m) {
      final h = int.parse(m.group(2)!);
      final min = int.parse(m.group(3)!);
      return 'jam ${_spokenClock(h, min, includePeriod: true)}';
    });

    // Sapaan & singkatan umum agar tidak dibaca kaku atau dieja aneh
    s = s
        .replaceAll(RegExp(r'\bBapak/Ibu\b', caseSensitive: false), 'Bapak Ibu')
        .replaceAll('•', ', ')
        .replaceAll('→', ' ke ')
        .replaceAll('–', ' sampai ')
        .replaceAll('—', ', ')
        .replaceAll('"', '')
        .replaceAll('“', '')
        .replaceAll('”', '')
        .replaceAll('~', '!');

    // Daftar bernomor di awal baris: "1. Baca" -> "Pertama, Baca"
    const ordinals = ['Pertama', 'Kedua', 'Ketiga', 'Keempat', 'Kelima'];
    for (var i = 0; i < ordinals.length; i++) {
      s = s.replaceAll(
        RegExp('(?:^|\\n)\\s*${i + 1}\\.\\s+'),
        '. ${ordinals[i]}, ',
      );
    }

    // Pecahan / skor seperti "88 / 100" atau "3/12" (bukan tanggal 12/11/2026)
    s = s.replaceAllMapped(
      RegExp(r'\b(\d+(?:[.,]\d+)?)\s*/\s*(\d+)\b(?!\s*/\s*\d)'),
      (m) => '${m.group(1)} dari ${m.group(2)}',
    );

    // Desimal titik "88.5" -> "88 koma 5"
    s = s.replaceAllMapped(
      RegExp(r'\b(\d+)\.(\d+)\b'),
      (m) => '${m.group(1)} koma ${m.group(2)}',
    );

    // Persentase di dalam kurung "(92%)" -> ", 92 persen,"
    s = s.replaceAllMapped(
      RegExp(r'\((\d+)\s*%\)'),
      (m) => ', ${m.group(1)} persen',
    );
    s = s.replaceAll('%', ' persen');

    // Kode perangkat & tiket kerusakan: "PC-12" -> "P C 12", "#TK-0921" -> "tiket T K 0 9 2 1"
    s = s.replaceAllMapped(RegExp(r'#?([A-Za-z]{2})-(\d{2,4})\b'), (m) {
      final prefix = m.group(1)!.toUpperCase().split('').join(' ');
      final digits = _readCodeDigits(m.group(2)!);
      return '$prefix $digits';
    });
    s = s.replaceAllMapped(
      RegExp(r'\bPC[-\s]?0*(\d+)\b', caseSensitive: false),
      (m) => 'P C ${m.group(1)}',
    );

    // Singkatan hari
    final dayAbbr = <String, String>{
      'Sen': 'Senin',
      'Sel': 'Selasa',
      'Rab': 'Rabu',
      'Kam': 'Kamis',
      'Jum': 'Jumat',
      'Sab': 'Sabtu',
      'Min': 'Minggu',
    };
    dayAbbr.forEach((abbr, full) {
      s = s.replaceAll(RegExp('\\b$abbr,\\s*'), '$full, ');
    });

    // Akronim kampus & aplikasi supaya diucapkan natural
    s = s
        .replaceAll(RegExp(r'\bITLG\b'), 'I T L G')
        .replaceAll(RegExp(r'\bUTS\b'), 'U T S')
        .replaceAll(RegExp(r'\bUAS\b'), 'U A S')
        .replaceAll(RegExp(r'\bSKS\b'), 'S K S')
        .replaceAll(RegExp(r'\bKRS\b'), 'K R S')
        .replaceAll(RegExp(r'\bQR\b'), 'kiu ar')
        .replaceAll(RegExp(r'\bPDF\b'), 'P D F')
        .replaceAll(RegExp(r'\bCSV\b'), 'C S V')
        .replaceAll(RegExp(r'\bNIP\b'), 'N I P')
        .replaceAll(RegExp(r'\bWIB\b'), '')
        .replaceAll(
          RegExp(r'\bPemob\b', caseSensitive: false),
          'Pemrograman Mobile',
        )
        .replaceAll(RegExp(r'\bBasdat\b', caseSensitive: false), 'Basis Data');

    // Rapikan baris baru dan spasi berlebih
    s = s
        .replaceAll(RegExp(r'[\r\n]+'), '. ')
        .replaceAll(RegExp(r'\s*,\s*,+'), ', ')
        .replaceAll(RegExp(r'\.\s*\.+'), '. ')
        .replaceAll(RegExp(r'\s+([,.!?])'), r'$1')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    return s;
  }

  static String _spokenClock(
    int hour24,
    int minute, {
    required bool includePeriod,
  }) {
    String period = '';
    if (includePeriod) {
      if (hour24 >= 4 && hour24 < 11) {
        period = ' pagi';
      } else if (hour24 >= 11 && hour24 < 15) {
        period = ' siang';
      } else if (hour24 >= 15 && hour24 < 19) {
        period = ' sore';
      } else {
        period = ' malam';
      }
    }
    final h12 = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    if (minute == 0) return '$h12$period';
    if (minute == 30 && includePeriod)
      return 'setengah ${h12 == 12 ? 1 : h12 + 1}$period';
    return '$h12 lewat $minute$period';
  }

  static String _readCodeDigits(String digits) {
    final trimmed = digits.replaceFirst(RegExp(r'^0+'), '');
    if (trimmed.isEmpty) return 'nol';
    final n = int.tryParse(trimmed);
    if (n != null && n < 100 && digits.startsWith('0')) {
      return '$n';
    }
    return digits.split('').map((d) => d == '0' ? 'kosong' : d).join(' ');
  }

  /// Pecah kalimat panjang menjadi klausa napas alami dengan kontur intonasi
  /// ekspresif sesuai tanda baca, kata seru, dan mood Gyro.
  static List<GyroSpeechClause> segment(
    String rawText, {
    GyroVoiceStyle style = GyroVoiceStyle.ceriaImut,
    GyroVoiceTone tone = GyroVoiceTone.neutral,
  }) {
    final clean = humanize(rawText);
    if (clean.isEmpty) return const [];

    // Pisahkan berdasarkan akhir kalimat (. ! ?) tanpa memotong angka/singkatan
    final parts = <String>[];
    final matches = RegExp(r'[^.!?]+[.!?]*').allMatches(clean);
    for (final m in matches) {
      final seg = m.group(0)?.trim() ?? '';
      if (seg.isEmpty) continue;
      // Gabungkan kata seru sangat pendek ("Yeay!", "Halo!", "Siap!") bila terlalu singkat?
      // Tidak: memisah kata seru pendek dengan jeda 90ms justru membuatnya terdengar ekspresif!
      parts.add(seg);
    }
    if (parts.isEmpty) parts.add(clean);

    double tonePitchDelta = 0.0;
    double toneRateDelta = 0.0;
    switch (tone) {
      case GyroVoiceTone.cheerful:
        tonePitchDelta = 0.03;
        toneRateDelta = 0.02;
        break;
      case GyroVoiceTone.playful:
        tonePitchDelta = 0.05;
        toneRateDelta = 0.03;
        break;
      case GyroVoiceTone.curious:
        tonePitchDelta = 0.02;
        toneRateDelta = -0.01;
        break;
      case GyroVoiceTone.gentle:
        tonePitchDelta = -0.03;
        toneRateDelta = -0.03;
        break;
      case GyroVoiceTone.pouty:
        tonePitchDelta = -0.01;
        toneRateDelta = 0.01;
        break;
      case GyroVoiceTone.neutral:
        break;
    }

    final clauses = <GyroSpeechClause>[];
    for (var i = 0; i < parts.length; i++) {
      final p = parts[i];
      final lower = p.toLowerCase();
      final isExclaim = p.endsWith('!');
      final isQuestion = p.endsWith('?');
      final isCuteInterjection = RegExp(
        r'^(halo|hai|yeay|hore|hehe|hihi|asik|nah|wah|eits|siap|beres|oke)\b',
      ).hasMatch(lower);
      final isSoft = RegExp(
        r'^(maaf|hmm|sebentar|istirahat|tenang|ups|hmph)\b',
      ).hasMatch(lower);

      double pDelta = tonePitchDelta;
      double rDelta = toneRateDelta;

      if (isCuteInterjection || isExclaim) {
        pDelta += 0.045;
        rDelta += 0.025;
      } else if (isQuestion) {
        pDelta += 0.03;
        rDelta -= 0.01;
      } else if (isSoft) {
        pDelta -= 0.025;
        rDelta -= 0.025;
      } else if (parts.length > 1) {
        // Variasi mikro antar-kalimat supaya tidak terdengar datar monoton
        pDelta += (i.isEven ? 0.01 : -0.01);
      }

      final isLast = i == parts.length - 1;
      final pauseMs = isLast
          ? 0
          : (p.length <= 16 ? 85 : (isQuestion ? 145 : 115));

      clauses.add(
        GyroSpeechClause(
          text: p,
          pitch: (style.basePitch + pDelta).clamp(0.92, 1.26),
          rate: (style.baseRate + rDelta).clamp(0.88, 1.18),
          pauseAfterMs: pauseMs,
        ),
      );
    }
    return clauses;
  }
}

class GyroEars {
  GyroEars._();
  static final GyroEars instance = GyroEars._();

  final SpeechToText _stt = SpeechToText();
  bool _ready = false;
  String? _localeId;
  Completer<String?>? _pending;

  // Satu sesi dengar bisa terdiri dari beberapa segmen: pengenal suara Android
  // berhenti sendiri setelah ±1 detik jeda (pengaturan jeda dari aplikasi
  // sering diabaikan), jadi Gyro menyambung segmen berikutnya sampai pengguna
  // benar-benar diam ±5 detik.
  String _acc = ''; // segmen yang sudah final
  String _seg = ''; // segmen yang sedang didengar
  bool _session = false;
  bool _restarting = false;
  int _restarts = 0;
  int _errorsInRow = 0; // error berturut-turut tanpa hasil (untuk jeda mundur)
  bool _lastWasError = false; // segmen terakhir berakhir karena error
  bool _resetting = false; // sedang melepas pengenal: abaikan status/error-nya
  String _lastCommitted = ''; // segmen terakhir yang sudah disimpan
  DateTime _started = DateTime.now();
  DateTime _lastVoice = DateTime.now();
  Duration _listenFor = const Duration(seconds: 30);
  Duration _endSilence = const Duration(seconds: 5);
  Timer? _watch;
  void Function(String partial)? _onPartial;
  void Function(double level)? _onLevel;

  /// Belum ada kata sama sekali setelah selama ini → anggap tidak bicara.
  static const Duration _noSpeech = Duration(seconds: 8);

  bool get isAvailable => _ready;
  bool get isListening => _session || _stt.isListening;

  String get _text =>
      [_acc, _seg].where((x) => x.trim().isNotEmpty).join(' ').trim();

  Future<bool> init() async {
    if (_ready) return true;
    try {
      _ready = await _stt.initialize(
        onStatus: _onStatus,
        onError: _onError,
        debugLogging: false,
      );
      if (_ready) {
        final locales = await _stt.locales();
        for (final l in locales) {
          final id = l.localeId.toLowerCase().replaceAll('-', '_');
          if (id == 'id_id' || id == 'in_id' || id.startsWith('id_')) {
            _localeId = l.localeId;
            break;
          }
        }
        _localeId ??= 'id_ID';
      }
    } catch (e) {
      debugPrint('[GyroEars] init gagal: $e');
      _ready = false;
    }
    return _ready;
  }

  void _onStatus(String status) {
    if (_resetting) return;
    if (status == 'done' || status == 'notListening') _segmentEnded();
  }

  void _onError(SpeechRecognitionError error) {
    if (_resetting || !_session) return;
    final msg = error.errorMsg;
    final fatal =
        msg.contains('permission') ||
        msg.contains('audio') ||
        msg.contains('language') ||
        msg.contains('not_available');
    if (fatal) {
      debugPrint('[GyroEars] error: $msg');
      _finish();
      return;
    }
    // no_match / speech_timeout (hening sejenak) dan error_client (pengenal
    // belum selesai dilepas) bukan masalah: dengar lagi setelah jeda.
    _errorsInRow++;
    _lastWasError = true;
    // Sudah ada kalimat dan pengenal terus bermasalah: kirim yang ada saja.
    final limit = _text.isEmpty ? 6 : 3;
    if (_errorsInRow >= limit) {
      debugPrint('[GyroEars] berhenti setelah $_errorsInRow error: $msg');
      _finish();
      return;
    }
    _segmentEnded();
  }

  /// Segmen selesai (hening sebentar menurut Android). Kalau pengguna
  /// mungkin masih bicara, dengar lagi; keputusan akhir ada di [_tick].
  void _segmentEnded() {
    if (!_session || _restarting) return;
    _commitSegment();
    _restarting = true;
    // Beri waktu pengenal Android benar-benar dilepas sebelum dipakai lagi;
    // terlalu cepat memicu error_client berulang. Jeda makin panjang bila
    // error terus berulang.
    final wait = Duration(milliseconds: 450 + 400 * _errorsInRow);
    Future<void>.delayed(wait, () async {
      if (!_session) {
        _restarting = false;
        return;
      }
      if (_lastWasError) {
        // Setelah error, lepas pengenal sepenuhnya dulu; tanpa ini Android
        // sering membalas error_client berulang saat langsung dipakai lagi.
        _resetting = true;
        try {
          await _stt.cancel();
        } catch (_) {}
        await Future<void>.delayed(const Duration(milliseconds: 250));
        _resetting = false;
        _lastWasError = false;
      }
      _restarting = false;
      if (!_session || _stt.isListening) return;
      if (++_restarts > 40) {
        _finish();
        return;
      }
      await _startSegment();
    });
  }

  Future<void> _startSegment() async {
    if (!_session) return;
    final left = _listenFor - DateTime.now().difference(_started);
    if (left <= Duration.zero) {
      _finish();
      return;
    }
    try {
      await _stt.listen(
        onResult: _onResult,
        localeId: _localeId,
        onSoundLevelChange: (double v) {
          // Android: kira-kira -2..10 dB; iOS: 0..1 (sudah dinormalisasi plugin)
          final level = (v <= 1.0 && v >= 0 ? v : ((v + 2) / 12)).clamp(
            0.0,
            1.0,
          );
          _onLevel?.call(level);
        },
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: true,
          listenMode: ListenMode.dictation,
          listenFor: left,
          // Biarkan [_tick] yang memutuskan kapan selesai (hening ±5 detik).
          pauseFor: _endSilence + const Duration(seconds: 1),
        ),
      );
    } catch (e) {
      debugPrint('[GyroEars] listen gagal: $e');
      _finish();
    }
  }

  void _onResult(SpeechRecognitionResult r) {
    if (!_session || _resetting) return;
    final w = r.recognizedWords.trim();
    // Hasil akhir yang datang terlambat untuk segmen yang sudah disimpan
    // (Android kadang mengirimnya setelah status selesai): jangan digandakan.
    if (_seg.isEmpty && w.isNotEmpty && _same(w, _lastCommitted)) return;
    if (w != _seg) {
      _seg = w;
      _lastVoice = DateTime.now();
      _errorsInRow = 0;
      _lastWasError = false;
    }
    if (r.finalResult) _commitSegment();
    _onPartial?.call(_text);
  }

  void _commitSegment() {
    final seg = _seg.trim();
    _seg = '';
    if (seg.isEmpty) return;
    _lastCommitted = seg;
    // Segmen baru kadang mengulang ujung segmen sebelumnya: buang tumpang
    // tindihnya ("lihat absen" + "absen hari ini" → "lihat absen hari ini").
    _acc = joinSegments(_acc, seg);
  }

  static bool _same(String a, String b) =>
      a.trim().toLowerCase() == b.trim().toLowerCase();

  /// Gabungkan segmen dengar tanpa mengulang kata yang tumpang tindih.
  @visibleForTesting
  static String joinSegments(String acc, String seg) {
    if (acc.trim().isEmpty) return seg;
    if (_same(acc, seg) || acc.toLowerCase().endsWith(seg.toLowerCase())) {
      return acc;
    }
    final a = acc.split(RegExp(r'\s+'));
    final b = seg.split(RegExp(r'\s+'));
    for (var k = math.min(a.length, b.length); k > 0; k--) {
      final tail = a.sublist(a.length - k).join(' ').toLowerCase();
      final head = b.sublist(0, k).join(' ').toLowerCase();
      if (tail == head) return [...a, ...b.sublist(k)].join(' ');
    }
    return '$acc $seg';
  }

  static const Set<String> _dangling = {
    'yang',
    'dan',
    'atau',
    'di',
    'ke',
    'dari',
    'untuk',
    'buat',
    'sama',
    'dengan',
    'lalu',
    'terus',
    'trus',
    'kemudian',
    'habis',
    'abis',
    'tolong',
    'mau',
    'ingin',
    'pengen',
    'si',
    'pada',
    'tentang',
    'soal',
    'cari',
    'buka',
    'lihat',
    'liat',
    'cek',
    'yg',
    'nya',
    'tugas',
    'modul',
    'pertemuan',
    'meja',
  };

  /// Kalimat yang kelihatan belum selesai ("lihat absen yang", "buka") →
  /// tunggu lebih lama sebelum menyimpulkan pengguna sudah selesai.
  static bool _looksUnfinished(String text) {
    final w = text.toLowerCase().split(RegExp(r'\s+'));
    if (w.length <= 1) return true;
    return _dangling.contains(w.last);
  }

  void _tick() {
    if (!_session) return;
    final now = DateTime.now();
    if (now.difference(_started) >= _listenFor) return _finish();
    final t = _text;
    if (t.isEmpty) {
      if (now.difference(_started) >= _noSpeech) _finish();
      return;
    }
    final need = _looksUnfinished(t)
        ? _endSilence + const Duration(milliseconds: 1500)
        : _endSilence;
    if (now.difference(_lastVoice) >= need) _finish();
  }

  void _finish({bool keep = true}) {
    _session = false;
    _watch?.cancel();
    _watch = null;
    final p = _pending;
    if (p != null && !p.isCompleted) {
      final t = _text;
      p.complete(keep && t.isNotEmpty ? t : null);
    }
  }

  /// Dengarkan satu perintah sampai pengguna selesai bicara: tidak ada kata
  /// baru selama ±[endSilence] (5 detik), sedikit lebih lama bila kalimat
  /// terdengar menggantung. Tekan mikrofon lagi untuk mengirim lebih cepat.
  /// [onPartial] menerima teks sementara, [onLevel] level suara 0..1.
  Future<String?> listenOnce({
    required void Function(String partial) onPartial,
    required void Function(double level) onLevel,
    Duration listenFor = const Duration(seconds: 30),
    Duration endSilence = const Duration(seconds: 5),
  }) async {
    if (!await init()) return null;
    await stop();
    final completer = Completer<String?>();
    _pending = completer;
    _acc = '';
    _seg = '';
    _lastCommitted = '';
    _restarts = 0;
    _errorsInRow = 0;
    _lastWasError = false;
    _resetting = false;
    _restarting = false;
    _started = DateTime.now();
    _lastVoice = _started;
    _listenFor = listenFor;
    _endSilence = endSilence;
    _onPartial = onPartial;
    _onLevel = onLevel;
    _session = true;
    _watch = Timer.periodic(const Duration(milliseconds: 150), (_) => _tick());
    await _startSegment();
    final text = await completer.future.timeout(
      listenFor + const Duration(seconds: 3),
      onTimeout: () => _text.isEmpty ? null : _text,
    );
    _finish();
    _pending = null;
    _onPartial = null;
    _onLevel = null;
    onLevel(0);
    try {
      if (_stt.isListening) await _stt.stop();
    } catch (_) {}
    return text;
  }

  /// Pengguna menekan mikrofon lagi: selesai sekarang dengan teks yang ada.
  Future<void> stop() async {
    _finish();
    try {
      if (_stt.isListening) await _stt.stop();
    } catch (_) {}
  }

  Future<void> cancel() async {
    _finish(keep: false);
    try {
      await _stt.cancel();
    } catch (_) {}
  }
}

class GyroMouth extends ChangeNotifier {
  GyroMouth._() {
    _nativeChannel.setMethodCallHandler(_onNativeCallback);
  }
  static final GyroMouth instance = GyroMouth._();

  static const MethodChannel _nativeChannel = MethodChannel(
    'com.example.itlg_mobile/gyro_tts',
  );
  static const String _prefMutedKey = 'gyro_voice_muted_v1';
  static const String _prefStyleKey = 'gyro_voice_style_v1';

  final FlutterTts _tts = FlutterTts();
  bool _ready = false;
  bool _useNativeAndroid = false;
  bool _muted = false;
  GyroVoiceStyle _style = GyroVoiceStyle.ceriaImut;
  String _activeVoiceName = '';
  bool _speaking = false;
  int _speakToken = 0;
  Timer? _envelope;

  final Map<String, Completer<void>> _nativeWaiters = {};
  void Function(double strength)? _onWord;
  void Function(double level)? _onLevel;
  bool _gotRealWordProgress = false;

  bool get isSpeaking => _speaking;
  bool get muted => _muted;
  GyroVoiceStyle get style => _style;
  String get activeVoiceName => _activeVoiceName;

  set muted(bool value) {
    if (_muted == value) return;
    _muted = value;
    notifyListeners();
    SharedPreferences.getInstance().then(
      (p) => p.setBool(_prefMutedKey, value),
    );
  }

  Future<void> setStyle(GyroVoiceStyle newStyle) async {
    _style = newStyle;
    notifyListeners();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefStyleKey, newStyle.code);
    } catch (_) {}
    if (_useNativeAndroid) {
      try {
        final v = await _nativeChannel.invokeMethod<String>('setStyle', {
          'style': newStyle.code,
        });
        if (v != null && v.isNotEmpty) _activeVoiceName = v;
      } catch (_) {}
    } else if (_ready) {
      await _selectBestFlutterTtsVoice();
    }
  }

  Future<void> init() async {
    if (_ready) return;
    _ready = true;
    try {
      final prefs = await SharedPreferences.getInstance();
      _muted = prefs.getBool(_prefMutedKey) ?? false;
      _style = GyroVoiceStyle.fromCode(prefs.getString(_prefStyleKey));
    } catch (_) {}

    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      try {
        final res = await _nativeChannel.invokeMethod<Map<dynamic, dynamic>>(
          'init',
          {'style': _style.code},
        );
        if (res != null && res['ok'] == true) {
          _useNativeAndroid = true;
          _activeVoiceName = (res['voice'] ?? 'id-ID').toString();
          notifyListeners();
          return;
        }
      } catch (e) {
        debugPrint('[GyroMouth] Native TTS fallback ke FlutterTts: $e');
      }
    }

    try {
      final available = await _tts.isLanguageAvailable('id-ID');
      if (available == true) {
        await _tts.setLanguage('id-ID');
      } else {
        await _tts.setLanguage('id');
      }
      await _selectBestFlutterTtsVoice();
      await _tts.setVolume(1.0);
      await _tts.awaitSpeakCompletion(true);
      _tts.setProgressHandler((String text, int start, int end, String word) {
        _gotRealWordProgress = true;
        _onWord?.call(_wordStrength(word));
      });
    } catch (e) {
      debugPrint('[GyroMouth] init FlutterTts gagal: $e');
    }
  }

  Future<void> _selectBestFlutterTtsVoice() async {
    try {
      final raw = await _tts.getVoices;
      if (raw is! List) return;
      Map<String, String>? best;
      var bestScore = -1;
      for (final item in raw) {
        if (item is! Map) continue;
        final name = (item['name'] ?? '').toString();
        final locale = (item['locale'] ?? '').toString();
        final lowLocale = locale.toLowerCase().replaceAll('_', '-');
        if (!lowLocale.startsWith('id') && !lowLocale.startsWith('in')) {
          continue;
        }
        final lowName = name.toLowerCase();
        var score = 100;
        if (lowName.contains('gadis') ||
            lowName.contains('damayanti') ||
            lowName.contains('natural') ||
            lowName.contains('enhanced') ||
            lowName.contains('premium')) {
          score += 220;
        }
        if (lowName.contains('network') || lowName.contains('online')) {
          score += 140;
        }
        if (_style == GyroVoiceStyle.mungilLucu && lowName.contains('idf')) {
          score += 180;
        } else if (lowName.contains('idd') || lowName.contains('idf')) {
          score += 165;
        }
        if (score > bestScore) {
          bestScore = score;
          best = {'name': name, 'locale': locale};
        }
      }
      if (best != null) {
        await _tts.setVoice(best);
        _activeVoiceName = best['name'] ?? 'id-ID';
      }
    } catch (_) {}
  }

  Future<dynamic> _onNativeCallback(MethodCall call) async {
    final args = call.arguments as Map<dynamic, dynamic>?;
    final id = args?['id']?.toString() ?? '';
    switch (call.method) {
      case 'onWord':
        _gotRealWordProgress = true;
        final word = args?['word']?.toString() ?? '';
        _onWord?.call(_wordStrength(word));
        break;
      case 'onDone':
        final waiter = _nativeWaiters.remove(id);
        if (waiter != null && !waiter.isCompleted) {
          waiter.complete();
        }
        break;
    }
  }

  static double _wordStrength(String word) {
    final w = word.trim();
    if (w.isEmpty) return 0.42;
    final base = 0.48 + math.min(0.45, w.length / 15);
    if (w.endsWith('!')) return math.min(1.15, base + 0.28);
    if (w.endsWith('?')) return math.min(1.05, base + 0.18);
    return base;
  }

  /// Ucapkan teks dengan intonasi manusiawi & jeda napas antar-klausa.
  Future<void> speak(
    String text, {
    GyroVoiceTone tone = GyroVoiceTone.neutral,
    void Function(double strength)? onWord,
    void Function(double level)? onLevel,
    GyroSpeechProgress? onProgress,
  }) async {
    if (_muted || text.trim().isEmpty) return;
    await init();
    if (_muted) return;
    await stop();

    final clauses = GyroProsody.segment(text, style: _style, tone: tone);
    if (clauses.isEmpty) return;

    final token = ++_speakToken;
    _onWord = onWord;
    _onLevel = onLevel;
    _speaking = true;
    _gotRealWordProgress = false;

    final rnd = math.Random();
    var t = 0.0;
    var sinceWord = 0;
    var inBreathPause = false;

    _envelope = Timer.periodic(const Duration(milliseconds: 65), (_) {
      if (inBreathPause) {
        _onLevel?.call(0.08);
        return;
      }
      t += 0.065;
      // Gelombang organik dua harmonik meniru ritme suku kata manusia
      final syl =
          0.5 +
          0.36 * math.sin(t * 2 * math.pi * 3.9) +
          0.14 * math.sin(t * 2 * math.pi * 7.3);
      _onLevel?.call(
        (0.22 + 0.56 * syl + rnd.nextDouble() * 0.16).clamp(0.0, 1.0),
      );
      sinceWord += 65;
      if (!_gotRealWordProgress && sinceWord >= 290) {
        sinceWord = 0;
        _onWord?.call(0.44 + rnd.nextDouble() * 0.28);
      }
    });

    try {
      // Suara ElevenLabs (Omar J) bila tersedia; gagal/offline → suara HP.
      final viaEleven = await GyroElevenVoice.instance.speak(
        text,
        tone: tone,
        stillWanted: () => token == _speakToken && !_muted,
        onProgress: onProgress,
      );
      if (viaEleven) return;
      final total = clauses.fold<int>(0, (n, c) => n + c.text.length);
      var said = 0;
      for (var i = 0; i < clauses.length; i++) {
        if (token != _speakToken || _muted) break;
        final clause = clauses[i];
        inBreathPause = false;
        if (onProgress != null && total > 0) {
          final from = said / total;
          said += clause.text.length;
          // suara HP tidak memberi durasi: perkiraan ±70 ms per huruf
          onProgress(
            from,
            said / total,
            Duration(
              milliseconds: (clause.text.length * 70 / clause.rate).round(),
            ),
          );
        }
        await _speakSingleClause(clause, token, i);
        if (token != _speakToken || _muted) break;
        if (clause.pauseAfterMs > 0) {
          inBreathPause = true;
          await Future<void>.delayed(
            Duration(milliseconds: clause.pauseAfterMs),
          );
        }
      }
    } catch (e) {
      debugPrint('[GyroMouth] speak gagal: $e');
    } finally {
      if (token == _speakToken) {
        _envelope?.cancel();
        _envelope = null;
        _speaking = false;
        _onLevel?.call(0);
        _onWord = null;
        _onLevel = null;
      }
    }
  }

  Future<void> _speakSingleClause(
    GyroSpeechClause clause,
    int token,
    int idx,
  ) async {
    final maxWait = Duration(
      milliseconds: math.max(3500, clause.text.length * 130 + 2500),
    );
    if (_useNativeAndroid) {
      final uttId = 'gyro_${token}_$idx';
      final waiter = Completer<void>();
      _nativeWaiters[uttId] = waiter;
      final started =
          await _nativeChannel.invokeMethod<bool>('speak', {
            'id': uttId,
            'text': clause.text,
            'pitch': clause.pitch,
            'rate': clause.rate,
            'style': _style.code,
          }) ??
          false;
      if (!started) {
        _nativeWaiters.remove(uttId);
        return;
      }
      await waiter.future.timeout(maxWait, onTimeout: () {});
      _nativeWaiters.remove(uttId);
    } else {
      // FlutterTts di iOS/Web: ~0.50-0.54 di iOS setara kecepatan normal,
      // sedangkan di Web 1.0 adalah normal.
      final flutterRate = kIsWeb
          ? clause.rate
          : (0.50 * clause.rate).clamp(0.42, 0.62);
      await _tts.setPitch(clause.pitch);
      await _tts.setSpeechRate(flutterRate);
      await _tts.speak(clause.text).timeout(maxWait, onTimeout: () => null);
    }
  }

  Future<void> stop() async {
    _speakToken++;
    _envelope?.cancel();
    _envelope = null;
    await GyroElevenVoice.instance.stop();
    for (final w in _nativeWaiters.values) {
      if (!w.isCompleted) w.complete();
    }
    _nativeWaiters.clear();
    if (_speaking) {
      try {
        if (_useNativeAndroid) {
          await _nativeChannel.invokeMethod<bool>('stop');
        } else {
          await _tts.stop();
        }
      } catch (_) {}
    }
    _speaking = false;
    _onLevel?.call(0);
  }
}
