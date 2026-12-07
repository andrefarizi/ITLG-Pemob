// Tipe data percakapan Gyro: jawaban, kartu info, aksi yang perlu konfirmasi.
import 'package:flutter/widgets.dart';

import '../brain/gyro_brain.dart';
import '../brain/gyro_entities.dart';
import '../voice/gyro_voiceprints.dart';
import 'gyro_speech.dart';

/// Satu baris info di kartu jawaban Gyro.
class GyroInfoRow {
  final String icon; // nama ikon LabIcon, mis. 'calendar', 'clock'
  final String title;
  final String? subtitle;
  final String? trailing;
  const GyroInfoRow({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
  });
}

class GyroCard {
  final String title;
  final List<GyroInfoRow> rows;
  const GyroCard({required this.title, required this.rows});
}

/// Satu perubahan yang dilakukan Gyro (ditampilkan di halaman tujuan).
class GyroChange {
  final String label;

  /// Nilai sebelum diubah (null = isian baru / hanya membuka).
  final String? before;
  final String after;
  const GyroChange(this.label, this.after, {this.before});

  Map<String, Object?> toJson() => {'l': label, 'b': before, 'a': after};
  factory GyroChange.fromJson(Map<String, dynamic> j) => GyroChange(
    j['l'] as String? ?? '',
    j['a'] as String? ?? '',
    before: j['b'] as String?,
  );
}

/// Jejak aksi Gyro: apa yang dibuka, diisi, atau diubah.
class GyroTrace {
  /// 'buka' (membuka halaman), 'isi' (mengisi form), 'ubah' (mengubah data).
  final String kind;
  final String title;
  final String? subtitle;
  final List<GyroChange> changes;
  final DateTime at;

  GyroTrace({
    required this.kind,
    required this.title,
    this.subtitle,
    this.changes = const [],
    DateTime? at,
  }) : at = at ?? DateTime.now();

  Map<String, Object?> toJson() => {
    'k': kind,
    't': title,
    's': subtitle,
    'c': [for (final c in changes) c.toJson()],
    'at': at.toIso8601String(),
  };

  factory GyroTrace.fromJson(Map<String, dynamic> j) => GyroTrace(
    kind: j['k'] as String? ?? 'buka',
    title: j['t'] as String? ?? '',
    subtitle: j['s'] as String?,
    changes: [
      for (final c in (j['c'] as List? ?? const []))
        GyroChange.fromJson((c as Map).cast<String, dynamic>()),
    ],
    at: DateTime.tryParse(j['at'] as String? ?? '') ?? DateTime.now(),
  );
}

/// Pilihan saat Gyro ragu ("Maksudmu A atau B?").
class GyroChoice {
  final String label;
  final String intent;
  const GyroChoice(this.label, this.intent);
}

/// Aksi yang mengubah data → wajib dikonfirmasi pengguna dulu.
class GyroPendingAction {
  final String title;
  final String detail;
  final String confirmLabel;

  /// Butuh suara pemilik akun (bila suara dikenali sebagai orang lain,
  /// aksi ditolak).
  final bool requireOwnerVoice;
  final Future<GyroReply> Function() run;

  const GyroPendingAction({
    required this.title,
    required this.detail,
    required this.run,
    this.confirmLabel = 'Ya, lanjutkan',
    this.requireOwnerVoice = true,
  });
}

/// Jawaban Gyro untuk satu perintah.
class GyroReply {
  /// Teks di chat.
  final String text;

  /// Yang diucapkan (default = text tanpa simbol).
  final String? speech;

  final List<GyroCard> cards;

  /// Navigasi yang dijalankan setelah halaman Gyro ditutup.
  final Future<void> Function()? navigate;

  /// Label tombol navigasi (mis. "Buka Nilai"). Bila [autoNavigate] true,
  /// Gyro langsung membuka halaman setelah selesai bicara.
  final String? navigateLabel;
  final bool autoNavigate;

  final GyroPendingAction? pending;

  /// Saran perintah berikutnya.
  final List<String> suggestions;

  /// Gyro senang (melompat) setelah menjawab.
  final bool happy;

  /// Buka halaman Latih Suaraku.
  final bool openVoiceTraining;

  /// Jejak yang ditampilkan di halaman tujuan setelah aksi dijalankan.
  final GyroTrace? trace;

  /// Pilihan klarifikasi (mengganti saran biasa).
  final List<GyroChoice> choices;

  /// Ekspresi maskot setelah menjawab (nama state, mis. 'shy', 'confused').
  final String? emote;

  const GyroReply(
    this.text, {
    this.speech,
    this.cards = const [],
    this.navigate,
    this.navigateLabel,
    this.autoNavigate = false,
    this.pending,
    this.suggestions = const [],
    this.happy = false,
    this.openVoiceTraining = false,
    this.trace,
    this.choices = const [],
    this.emote,
  });

  /// Salinan dengan jejak tertentu.
  GyroReply withTrace(GyroTrace? t) => GyroReply(
    text,
    speech: speech,
    cards: cards,
    navigate: navigate,
    navigateLabel: navigateLabel,
    autoNavigate: autoNavigate,
    pending: pending,
    suggestions: suggestions,
    happy: happy,
    openVoiceTraining: openVoiceTraining,
    trace: t,
    choices: choices,
    emote: emote,
  );

  /// Salinan yang langsung membuka halamannya (pengguna minta masuk ke sana).
  GyroReply withAutoNavigate() => GyroReply(
    text,
    speech: speech,
    cards: cards,
    navigate: navigate,
    navigateLabel: navigateLabel,
    autoNavigate: true,
    pending: pending,
    suggestions: suggestions,
    happy: happy,
    openVoiceTraining: openVoiceTraining,
    trace: trace,
    choices: choices,
    emote: emote,
  );

  String get spoken => GyroProsody.humanize(speech ?? text);

  /// Nada emosi suara yang paling cocok untuk jawaban ini.
  GyroVoiceTone get voiceTone {
    if (happy) return GyroVoiceTone.cheerful;
    if (emote == 'giggle' || emote == 'pat' || emote == 'poke') {
      return GyroVoiceTone.playful;
    }
    if (emote == 'shy') return GyroVoiceTone.gentle;
    if (emote == 'angry') return GyroVoiceTone.pouty;
    if (emote == 'confused' || choices.isNotEmpty || pending != null) {
      return GyroVoiceTone.curious;
    }
    return GyroVoiceTone.neutral;
  }
}

/// Konteks satu permintaan ke adapter peran.
class GyroRequest {
  final GyroUnderstanding understanding;
  final BuildContext context;

  /// Hasil pengenalan suara terakhir di sesi ini (null bila belum/teks).
  final VoiceMatch? voice;

  /// Nama sapaan pengguna yang login (mis. "Andre").
  final String callName;

  const GyroRequest({
    required this.understanding,
    required this.context,
    required this.voice,
    required this.callName,
  });

  String get intent => understanding.intent;
  GyroEntities get e => understanding.entities;
  String get text => understanding.text;
}
