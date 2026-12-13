import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/praktikan/praktikan_store.dart';
import 'answer_keys.dart';
import 'nilai_sync_service.dart';
import 'notification_sync_service.dart';
import 'praktikum_sync_service.dart';
import 'supabase_service.dart';

/// Jenis ujian praktikum: selalu diurutkan UTS terlebih dahulu, lalu UAS.
enum ExamKind {
  uts,
  uas;

  String get code => this == ExamKind.uts ? 'uts' : 'uas';
  String get shortLabel => this == ExamKind.uts ? 'UTS' : 'UAS';
  String get fullLabel => this == ExamKind.uts
      ? 'Ujian Tengah Semester (UTS)'
      : 'Ujian Akhir Semester (UAS)';
  int get sortOrder => this == ExamKind.uts ? 0 : 1;

  static ExamKind fromCode(String? raw) {
    return (raw ?? '').toLowerCase() == 'uas' ? ExamKind.uas : ExamKind.uts;
  }
}

/// Tipe soal/pengerjaan ujian yang dapat dipilih Asisten Lab.
enum ExamType {
  pilgan,
  project;

  String get code => this == ExamType.pilgan ? 'pilgan' : 'project';
  String get label => this == ExamType.pilgan ? 'Pilihan Ganda' : 'Project';
  String get longLabel =>
      this == ExamType.pilgan ? 'Pilihan Ganda (ABC)' : 'Project (Upload File)';

  static ExamType fromCode(String? raw) {
    return (raw ?? '').toLowerCase() == 'project'
        ? ExamType.project
        : ExamType.pilgan;
  }
}

/// Status jadwal buka/tutup ujian berdasarkan waktu sekarang.
enum ExamWindowStatus {
  upcoming,
  open,
  closed;

  String get label {
    switch (this) {
      case ExamWindowStatus.upcoming:
        return 'Belum Dibuka';
      case ExamWindowStatus.open:
        return 'Berlangsung';
      case ExamWindowStatus.closed:
        return 'Ditutup';
    }
  }
}

/// Helper format tanggal & waktu Indonesia untuk jadwal UTS/UAS.
class ExamDateFormat {
  ExamDateFormat._();

  static const List<String> _bulan = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'Mei',
    'Jun',
    'Jul',
    'Agu',
    'Sep',
    'Okt',
    'Nov',
    'Des',
  ];

  static const List<String> _hari = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  static String date(DateTime dt) {
    final l = dt.toLocal();
    return '${_hari[l.weekday - 1]}, ${l.day.toString().padLeft(2, '0')} '
        '${_bulan[l.month - 1]} ${l.year}';
  }

  static String shortDate(DateTime dt) {
    final l = dt.toLocal();
    return '${l.day.toString().padLeft(2, '0')} ${_bulan[l.month - 1]} ${l.year}';
  }

  static String time(DateTime dt) {
    final l = dt.toLocal();
    final hh = l.hour.toString().padLeft(2, '0');
    final mm = l.minute.toString().padLeft(2, '0');
    return '$hh:$mm WIB';
  }

  static String dateTime(DateTime dt) => '${shortDate(dt)}, ${time(dt)}';

  static String durationBetween(DateTime from, DateTime to) {
    final diff = to.difference(from);
    if (diff.isNegative) return '0 menit';
    final days = diff.inDays;
    final hours = diff.inHours % 24;
    final mins = diff.inMinutes % 60;
    if (days > 0) {
      return hours > 0 ? '$days hari $hours jam' : '$days hari';
    }
    if (hours > 0) {
      return mins > 0 ? '$hours jam $mins menit' : '$hours jam';
    }
    return '${mins.clamp(1, 59)} menit';
  }
}

/// Data konfigurasi UTS / UAS per praktikum (tersinkron ke Supabase).
class PraktikumExamRecord {
  final String id;
  final String courseId;
  final ExamKind kind;
  final ExamType type;
  final String title;
  final String description;
  final DateTime openAt;
  final DateTime closeAt;

  /// Durasi pengerjaan (menit) untuk tipe Pilihan Ganda.
  final int durationMinutes;

  /// Pengaturan batasan berkas untuk tipe Project.
  final int maxFiles;
  final int maxFileSizeMb;
  final List<String> allowedExtensions;
  final bool allowProjectLinks;

  /// Daftar soal untuk tipe Pilihan Ganda (A, B, C, D).
  final List<PrakQuestion> questions;

  final String createdBy;
  final DateTime createdAt;
  final DateTime updatedAt;

  const PraktikumExamRecord({
    required this.id,
    required this.courseId,
    required this.kind,
    required this.type,
    required this.title,
    this.description = '',
    required this.openAt,
    required this.closeAt,
    this.durationMinutes = 60,
    this.maxFiles = 3,
    this.maxFileSizeMb = 10,
    this.allowedExtensions = const ['pdf', 'zip', 'png', 'jpg', 'pptx', 'docx'],
    this.allowProjectLinks = true,
    this.questions = const [],
    this.createdBy = 'Asisten Lab',
    required this.createdAt,
    required this.updatedAt,
  });

  static String buildId(String courseId, ExamKind kind) =>
      '$courseId-${kind.code}';

  ExamWindowStatus get windowStatus {
    final now = DateTime.now();
    if (now.isBefore(openAt)) return ExamWindowStatus.upcoming;
    if (now.isAfter(closeAt)) return ExamWindowStatus.closed;
    return ExamWindowStatus.open;
  }

  bool get isOpenNow => windowStatus == ExamWindowStatus.open;
  bool get isUpcoming => windowStatus == ExamWindowStatus.upcoming;
  bool get isClosed => windowStatus == ExamWindowStatus.closed;

  String get extensionsLabel =>
      allowedExtensions.map((e) => e.toUpperCase()).join(', ');

  String get scheduleSummary =>
      'Buka ${ExamDateFormat.dateTime(openAt)} • Tutup ${ExamDateFormat.dateTime(closeAt)}';

  String get shortMeta {
    if (type == ExamType.pilgan) {
      return '${type.label} • ${questions.length} soal • $durationMinutes menit';
    }
    return '${type.label} • Maks $maxFiles berkas ($maxFileSizeMb MB)';
  }

  Map<String, dynamic> toDbJson() => {
    'id': id,
    'course_id': courseId,
    'exam_kind': kind.code,
    'exam_type': type.code,
    'title': title,
    'description': description,
    'open_at': openAt.toUtc().toIso8601String(),
    'close_at': closeAt.toUtc().toIso8601String(),
    'duration_minutes': durationMinutes,
    'max_files': maxFiles,
    'max_file_size_mb': maxFileSizeMb,
    'allowed_extensions': allowedExtensions,
    'allow_project_links': allowProjectLinks,
    'questions_json': [
      for (final q in questions)
        {
          'text': q.text,
          'options': q.options,
          if (q.hasKey) 'answer': q.answer,
        },
    ],
    'created_by': createdBy,
    'updated_at': updatedAt.toUtc().toIso8601String(),
  };

  factory PraktikumExamRecord.fromJson(
    Map<String, dynamic> json, {
    AnswerKeys keys = AnswerKeys.empty,
  }) {
    final examId = (json['id'] ?? '').toString();
    final rawExts = json['allowed_extensions'];
    final exts = <String>[];
    if (rawExts is List) {
      for (final e in rawExts) {
        final s = e.toString().trim().toLowerCase();
        if (s.isNotEmpty) exts.add(s);
      }
    }
    final rawQs = json['questions_json'];
    final qs = <PrakQuestion>[];
    if (rawQs is List) {
      for (final (i, item) in rawQs.indexed) {
        if (item is Map) {
          final opts = <String>[];
          final rawOpts = item['options'];
          if (rawOpts is List) {
            for (final o in rawOpts) {
              opts.add(o.toString());
            }
          }
          while (opts.length < 4) {
            opts.add('');
          }
          final text = (item['text'] ?? '').toString();
          final ans =
              (item['answer'] as num?)?.toInt() ?? keys.exam(examId, i) ?? -1;
          if (text.isNotEmpty) {
            qs.add(PrakQuestion(text, opts.take(4).toList(), ans));
          }
        }
      }
    }

    final courseId = (json['course_id'] ?? 'pemob').toString();
    final kind = ExamKind.fromCode(json['exam_kind']?.toString());
    final now = DateTime.now();

    return PraktikumExamRecord(
      id: (json['id'] ?? buildId(courseId, kind)).toString(),
      courseId: courseId,
      kind: kind,
      type: ExamType.fromCode(json['exam_type']?.toString()),
      title: (json['title'] ?? '${kind.shortLabel} Praktikum').toString(),
      description: (json['description'] ?? '').toString(),
      openAt: json['open_at'] != null
          ? (DateTime.tryParse(json['open_at'].toString())?.toLocal() ?? now)
          : now,
      closeAt: json['close_at'] != null
          ? (DateTime.tryParse(json['close_at'].toString())?.toLocal() ??
              now.add(const Duration(days: 7)))
          : now.add(const Duration(days: 7)),
      durationMinutes: ((json['duration_minutes'] as num?)?.toInt() ?? 60)
          .clamp(5, 300),
      maxFiles: ((json['max_files'] as num?)?.toInt() ?? 3).clamp(1, 20),
      maxFileSizeMb:
          ((json['max_file_size_mb'] as num?)?.toInt() ?? 10).clamp(1, 50),
      allowedExtensions: exts.isNotEmpty
          ? exts
          : const ['pdf', 'zip', 'png', 'jpg', 'pptx', 'docx'],
      allowProjectLinks: (json['allow_project_links'] as bool?) ?? true,
      questions: qs,
      createdBy: (json['created_by'] ?? 'Asisten Lab').toString(),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString())?.toLocal() ?? now)
          : now,
      updatedAt: json['updated_at'] != null
          ? (DateTime.tryParse(json['updated_at'].toString())?.toLocal() ?? now)
          : now,
    );
  }
}

/// Data jawaban/hasil pengerjaan UTS atau UAS oleh praktikan.
class ExamSubmissionRecord {
  final String examId;
  final String courseId;
  final ExamKind kind;
  final ExamType type;
  final String userIdentifier;
  final String userName;

  // Pilihan Ganda (ABC)
  final Map<int, int> answers;
  final int correctCount;
  final int wrongCount;
  final int durationSeconds;
  final int violationCount;
  final bool autoSubmittedByViolation;

  // Project
  final String projectName;
  final List<PrakFile> files;
  final String githubUrl;
  final String figmaUrl;
  final String projectUrl;
  final String note;

  /// Status: 'submitted' | 'graded'.
  final String status;
  final int? score;
  final String? feedback;
  final DateTime submittedAt;
  final DateTime updatedAt;

  const ExamSubmissionRecord({
    required this.examId,
    required this.courseId,
    required this.kind,
    required this.type,
    required this.userIdentifier,
    required this.userName,
    this.answers = const {},
    this.correctCount = 0,
    this.wrongCount = 0,
    this.durationSeconds = 0,
    this.violationCount = 0,
    this.autoSubmittedByViolation = false,
    this.projectName = '',
    this.files = const [],
    this.githubUrl = '',
    this.figmaUrl = '',
    this.projectUrl = '',
    this.note = '',
    this.status = 'submitted',
    this.score,
    this.feedback,
    required this.submittedAt,
    required this.updatedAt,
  });

  bool get isGraded => status == 'graded' && score != null;
  bool get isPassed => (score ?? 0) >= 70;

  String get initials {
    final parts = userName.trim().split(RegExp(r'\s+'));
    if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
      return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
    }
    return userName.isNotEmpty ? userName.substring(0, 1).toUpperCase() : 'PR';
  }

  factory ExamSubmissionRecord.fromJson(Map<String, dynamic> json) {
    final rawAns = json['answers_json'];
    final ansMap = <int, int>{};
    if (rawAns is Map) {
      rawAns.forEach((k, v) {
        final ik = int.tryParse(k.toString());
        final iv = (v as num?)?.toInt();
        if (ik != null && iv != null) ansMap[ik] = iv;
      });
    }

    final rawFiles = (json['files_json'] as List?) ?? const [];
    final files = <PrakFile>[];
    for (final f in rawFiles) {
      if (f is Map) {
        final name = (f['name'] ?? 'Berkas Project').toString();
        final path = f['path']?.toString();
        files.add(
          PrakFile(
            name,
            (f['meta'] ?? 'Diunggah').toString(),
            path: path,
          ),
        );
      }
    }

    final now = DateTime.now();
    final noteStr = (json['note'] ?? '').toString();
    final parsedViolation = (json['violation_count'] as num?)?.toInt() ??
        int.tryParse(
          RegExp(r'keluar aplikasi (\d+)x', caseSensitive: false)
                  .firstMatch(noteStr)
                  ?.group(1) ??
              '',
        ) ??
        0;
    final parsedAuto = (json['auto_submitted_by_violation'] as bool?) ??
        (parsedViolation > 0 &&
            noteStr.toLowerCase().contains('otomatis'));

    return ExamSubmissionRecord(
      examId: (json['exam_id'] ?? '').toString(),
      courseId: (json['course_id'] ?? 'pemob').toString(),
      kind: ExamKind.fromCode(json['exam_kind']?.toString()),
      type: ExamType.fromCode(json['submission_type']?.toString()),
      userIdentifier: (json['user_identifier'] ?? '').toString(),
      userName: (json['user_name'] ?? 'Praktikan').toString(),
      answers: ansMap,
      correctCount: (json['correct_count'] as num?)?.toInt() ?? 0,
      wrongCount: (json['wrong_count'] as num?)?.toInt() ?? 0,
      durationSeconds: (json['duration_seconds'] as num?)?.toInt() ?? 0,
      violationCount: parsedViolation,
      autoSubmittedByViolation: parsedAuto,
      projectName: (json['project_name'] ?? '').toString(),
      files: files,
      githubUrl: (json['github_url'] ?? '').toString(),
      figmaUrl: (json['figma_url'] ?? '').toString(),
      projectUrl: (json['project_url'] ?? '').toString(),
      note: noteStr,
      status: (json['status'] ?? 'submitted').toString(),
      score: (json['score'] as num?)?.toInt(),
      feedback: json['feedback'] as String?,
      submittedAt: json['submitted_at'] != null
          ? (DateTime.tryParse(json['submitted_at'].toString())?.toLocal() ??
              now)
          : now,
      updatedAt: json['updated_at'] != null
          ? (DateTime.tryParse(json['updated_at'].toString())?.toLocal() ?? now)
          : now,
    );
  }
}

/// Layanan sinkronisasi UTS & UAS (Aslab ↔ Praktikan) melalui Supabase + Realtime.
class ExamSyncService extends ChangeNotifier {
  static final ExamSyncService instance = ExamSyncService._internal();
  ExamSyncService._internal();

  final Map<String, PraktikumExamRecord> _exams = {};
  final Map<String, ExamSubmissionRecord> _submissions = {};

  RealtimeChannel? _channel;
  StreamSubscription<AuthState>? _authSub;
  bool _initialized = false;
  bool _backendAvailable = false;
  bool get isBackendAvailable => _backendAvailable;

  String _subKey(String examId, String userIdentifier) =>
      '$examId:$userIdentifier';

  /// Daftar ujian untuk satu praktikum, SELALU berurutan UTS terlebih dahulu lalu UAS.
  List<PraktikumExamRecord> examsForCourse(String courseId) {
    final list = _exams.values.where((e) => e.courseId == courseId).toList()
      ..sort((a, b) => a.kind.sortOrder.compareTo(b.kind.sortOrder));
    return list;
  }

  PraktikumExamRecord? examById(String examId) => _exams[examId];

  PraktikumExamRecord? examFor(String courseId, ExamKind kind) =>
      _exams[PraktikumExamRecord.buildId(courseId, kind)];

  /// Semua hasil pengerjaan praktikan untuk suatu ujian.
  List<ExamSubmissionRecord> submissionsForExam(String examId) {
    final list =
        _submissions.values.where((s) => s.examId == examId).toList()
          ..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return list;
  }

  /// Hasil pengerjaan milik praktikan tertentu pada suatu ujian.
  ExamSubmissionRecord? submissionForStudent(
    String examId,
    String userIdentifier,
  ) =>
      _submissions[_subKey(examId, userIdentifier)];

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await refreshFromBackend();
    _subscribeRealtime();
    final client = SupabaseService.instance.client;
    if (client != null) {
      _authSub?.cancel();
      _authSub = client.auth.onAuthStateChange.listen((data) {
        if (data.event == AuthChangeEvent.signedIn ||
            data.event == AuthChangeEvent.tokenRefreshed) {
          refreshFromBackend();
        }
      });
    }
  }

  Future<void> refreshFromBackend() async {
    final client = SupabaseService.instance.client;
    if (client == null) return;

    try {
      final examRows = await client
          .from('praktikum_exams')
          .select()
          .order('updated_at', ascending: false);

      final subRows = await client
          .from('exam_submissions')
          .select()
          .order('updated_at', ascending: false);

      final keys = await AnswerKeys.load(client);

      _exams.clear();
      for (final r in examRows) {
        final rec = PraktikumExamRecord.fromJson(
          Map<String, dynamic>.from(r),
          keys: keys,
        );
        _exams[rec.id] = rec;
      }

      _submissions.clear();
      for (final r in subRows) {
        final rec = ExamSubmissionRecord.fromJson(Map<String, dynamic>.from(r));
        _submissions[_subKey(rec.examId, rec.userIdentifier)] = rec;
      }

      _backendAvailable = true;
      notifyListeners();
    } catch (e) {
      _backendAvailable = false;
      debugPrint(
        '[ExamSync] Mode lokal/menunggu migrasi tabel praktikum_exams: $e',
      );
    }
  }

  void _subscribeRealtime() {
    final client = SupabaseService.instance.client;
    if (client == null) return;
    try {
      _channel?.unsubscribe();
      _channel = client
          .channel('itlg-exam-sync')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'praktikum_exams',
            callback: (_) => refreshFromBackend(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'exam_submissions',
            callback: (_) => refreshFromBackend(),
          )
          .subscribe();
    } catch (e) {
      debugPrint('[ExamSync] Gagal berlangganan realtime: $e');
    }
  }

  /// Cek apakah error berasal dari tabel yang belum dijalankan di SQL Editor.
  bool _isMissingTableError(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('42p01') ||
        s.contains('pgrst205') ||
        s.contains('could not find the table') ||
        s.contains('does not exist');
  }

  /// Cek apakah error berasal dari kolom opsional yang belum dimigrasi di DB.
  bool _isMissingColumnError(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('42703') ||
        s.contains('pgrst204') ||
        (s.contains('column') && s.contains('does not exist')) ||
        s.contains('could not find the');
  }

  /// Simpan UTS/UAS dari Aslab; `true` bila tersinkron, `false` bila hanya lokal.
  Future<bool> saveExamFromAslab(PraktikumExamRecord exam) async {
    final isEdit = _exams.containsKey(exam.id);
    var synced = false;
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client
            .from('praktikum_exams')
            .upsert(exam.toDbJson(), onConflict: 'id');
        _backendAvailable = true;
        synced = true;
      } catch (e) {
        debugPrint('[ExamSync] saveExamFromAslab error: $e');
        if (!_isMissingTableError(e)) {
          throw StateError(
            'Gagal menyimpan ${exam.kind.shortLabel} ke server. '
            'Periksa koneksi internet lalu coba lagi.',
          );
        }
      }
    }

    _exams[exam.id] = exam;
    notifyListeners();

    final cName = PraktikumSyncService.instance.courseById(exam.courseId).name;
    NotificationSyncService.instance.push(
      role: 'praktikan',
      icon: 'trophy',
      title: isEdit
          ? '${exam.kind.shortLabel} $cName Diperbarui'
          : '${exam.kind.shortLabel} $cName Tersedia',
      body:
          '${exam.title} (${exam.type.label}) • Tutup ${ExamDateFormat.dateTime(exam.closeAt)}',
      targetKey: 'detailPraktikum',
      courseId: exam.courseId,
      courseName: cName,
      important: true,
    );
    return synced;
  }

  /// Hapus UTS / UAS oleh Asisten Lab.
  Future<void> deleteExamFromAslab(String examId) async {
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('praktikum_exams').delete().eq('id', examId);
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[ExamSync] deleteExamFromAslab error: $e');
        if (!_isMissingTableError(e)) {
          throw StateError('Gagal menghapus ujian dari server.');
        }
      }
    }

    _exams.remove(examId);
    _submissions.removeWhere((_, s) => s.examId == examId);
    notifyListeners();
  }

  /// Pengumpulan jawaban UTS/UAS Tipe 1 (Pilihan Ganda ABC) oleh Praktikan.
  Future<ExamSubmissionRecord> submitPilganExam({
    required PraktikumExamRecord exam,
    required String userIdentifier,
    required String userName,
    required Map<int, int> answers,
    required int durationSeconds,
    int violationCount = 0,
    bool autoSubmittedByViolation = false,
  }) async {
    final now = DateTime.now();
    final total = exam.questions.length;
    var correct = 0;
    for (var i = 0; i < total; i++) {
      if (answers[i] == exam.questions[i].answer) correct++;
    }
    final wrong = (total - correct).clamp(0, total);
    final score = total == 0 ? 0 : ((correct * 100) / total).round();

    final answersJson = <String, int>{
      for (final e in answers.entries) '${e.key}': e.value,
    };
    final guardNote = violationCount > 0
        ? (autoSubmittedByViolation
            ? 'Pengamanan ujian: keluar aplikasi ${violationCount}x (dikumpulkan otomatis)'
            : 'Pengamanan ujian: keluar aplikasi ${violationCount}x')
        : '';

    final basePayload = <String, dynamic>{
      'exam_id': exam.id,
      'course_id': exam.courseId,
      'exam_kind': exam.kind.code,
      'submission_type': ExamType.pilgan.code,
      'user_identifier': userIdentifier,
      'user_name': userName,
      'answers_json': answersJson,
      'correct_count': correct,
      'wrong_count': wrong,
      'duration_seconds': durationSeconds,
      if (guardNote.isNotEmpty) 'note': guardNote,
      'status': 'graded',
      'score': score,
      'submitted_at': now.toUtc().toIso8601String(),
      'updated_at': now.toUtc().toIso8601String(),
    };
    final extendedPayload = <String, dynamic>{
      ...basePayload,
      'violation_count': violationCount,
      'auto_submitted_by_violation': autoSubmittedByViolation,
    };

    ExamSubmissionRecord? saved;
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        // Nilai yang dipakai adalah hasil hitungan server.
        saved = ExamSubmissionRecord.fromJson(
          await client
              .from('exam_submissions')
              .upsert(extendedPayload, onConflict: 'exam_id,user_identifier')
              .select()
              .single(),
        );
        _backendAvailable = true;
      } catch (e) {
        if (_isMissingColumnError(e)) {
          try {
            saved = ExamSubmissionRecord.fromJson(
              await client
                  .from('exam_submissions')
                  .upsert(basePayload, onConflict: 'exam_id,user_identifier')
                  .select()
                  .single(),
            );
            _backendAvailable = true;
          } catch (e2) {
            debugPrint('[ExamSync] submitPilganExam fallback error: $e2');
            if (!_isMissingTableError(e2)) {
              throw StateError(
                'Jawaban ${exam.kind.shortLabel} gagal disimpan ke server. Coba lagi.',
              );
            }
          }
        } else {
          debugPrint('[ExamSync] submitPilganExam error: $e');
          if (!_isMissingTableError(e)) {
            throw StateError(
              'Jawaban ${exam.kind.shortLabel} gagal disimpan ke server. Coba lagi.',
            );
          }
        }
      }
    }

    // Kunci untuk pembahasan baru dibuka setelah jawaban tersimpan.
    if (saved != null) await refreshFromBackend();

    final rec =
        saved ??
        ExamSubmissionRecord(
          examId: exam.id,
          courseId: exam.courseId,
          kind: exam.kind,
          type: ExamType.pilgan,
          userIdentifier: userIdentifier,
          userName: userName,
          answers: Map<int, int>.from(answers),
          correctCount: correct,
          wrongCount: wrong,
          durationSeconds: durationSeconds,
          violationCount: violationCount,
          autoSubmittedByViolation: autoSubmittedByViolation,
          note: guardNote,
          status: 'graded',
          score: score,
          submittedAt: now,
          updatedAt: now,
        );

    _submissions[_subKey(exam.id, userIdentifier)] = rec;
    notifyListeners();

    final cName = PraktikumSyncService.instance.courseById(exam.courseId).name;
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: autoSubmittedByViolation ? 'triangle_alert' : 'trophy',
      title: autoSubmittedByViolation
          ? 'Peringatan ${exam.kind.shortLabel} ($cName)'
          : '${exam.kind.shortLabel} Dikerjakan ($cName)',
      body: autoSubmittedByViolation
          ? '$userName keluar aplikasi ${violationCount}x; ${exam.title} dikumpulkan otomatis (skor ${rec.score ?? 0} / 100)'
          : '$userName menyelesaikan ${exam.title} dengan skor ${rec.score ?? 0} / 100',
      targetKey: 'hasilKuis',
      courseId: exam.courseId,
      courseName: cName,
      important: autoSubmittedByViolation,
    );

    return rec;
  }

  /// Pengumpulan / pembaruan UTS/UAS Tipe 2 (Project) oleh Praktikan.
  Future<ExamSubmissionRecord> submitProjectExam({
    required PraktikumExamRecord exam,
    required String userIdentifier,
    required String userName,
    required String projectName,
    required List<PrakFile> files,
    String githubUrl = '',
    String figmaUrl = '',
    String projectUrl = '',
    String note = '',
  }) async {
    final now = DateTime.now();
    final existing = submissionForStudent(exam.id, userIdentifier);
    final filesJson = [
      for (final f in files)
        {
          'name': f.name,
          'meta': f.meta,
          if (f.path != null && f.path!.isNotEmpty) 'path': f.path,
        },
    ];

    final payload = {
      'exam_id': exam.id,
      'course_id': exam.courseId,
      'exam_kind': exam.kind.code,
      'submission_type': ExamType.project.code,
      'user_identifier': userIdentifier,
      'user_name': userName,
      'project_name': projectName.trim(),
      'files_json': filesJson,
      'github_url': githubUrl.trim(),
      'figma_url': figmaUrl.trim(),
      'project_url': projectUrl.trim(),
      'note': note.trim(),
      'status': existing?.isGraded == true ? 'graded' : 'submitted',
      if (existing?.score != null) 'score': existing!.score,
      if (existing?.feedback != null) 'feedback': existing!.feedback,
      'submitted_at': (existing?.submittedAt ?? now).toUtc().toIso8601String(),
      'updated_at': now.toUtc().toIso8601String(),
    };

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client
            .from('exam_submissions')
            .upsert(payload, onConflict: 'exam_id,user_identifier');
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[ExamSync] submitProjectExam error: $e');
        if (!_isMissingTableError(e)) {
          throw StateError(
            'Project ${exam.kind.shortLabel} gagal disimpan ke server. Coba lagi.',
          );
        }
      }
    }

    final rec = ExamSubmissionRecord(
      examId: exam.id,
      courseId: exam.courseId,
      kind: exam.kind,
      type: ExamType.project,
      userIdentifier: userIdentifier,
      userName: userName,
      projectName: projectName.trim(),
      files: List<PrakFile>.from(files),
      githubUrl: githubUrl.trim(),
      figmaUrl: figmaUrl.trim(),
      projectUrl: projectUrl.trim(),
      note: note.trim(),
      status: existing?.isGraded == true ? 'graded' : 'submitted',
      score: existing?.score,
      feedback: existing?.feedback,
      submittedAt: existing?.submittedAt ?? now,
      updatedAt: now,
    );

    _submissions[_subKey(exam.id, userIdentifier)] = rec;
    notifyListeners();

    final cName = PraktikumSyncService.instance.courseById(exam.courseId).name;
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'clipboard',
      title: 'Project ${exam.kind.shortLabel} Dikumpulkan',
      body: '$userName mengumpulkan "$projectName" ($cName)',
      targetKey: 'evaluasi',
      courseId: exam.courseId,
      courseName: cName,
      important: true,
    );

    return rec;
  }

  /// Penilaian UTS/UAS Tipe Project oleh Asisten Lab.
  Future<void> gradeProjectSubmission({
    required PraktikumExamRecord exam,
    required String userIdentifier,
    required String userName,
    required int score,
    required String feedback,
  }) async {
    if (NilaiSyncService.instance.isCourseValidated(exam.courseId)) {
      throw StateError(
        'Nilai kelas ini sudah divalidasi dosen dan tidak dapat diubah',
      );
    }
    final now = DateTime.now();
    final key = _subKey(exam.id, userIdentifier);
    final old = _submissions[key];

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('exam_submissions').upsert({
          'exam_id': exam.id,
          'course_id': exam.courseId,
          'exam_kind': exam.kind.code,
          'submission_type': ExamType.project.code,
          'user_identifier': userIdentifier,
          'user_name': userName,
          'project_name': old?.projectName ?? '',
          'files_json': [
            for (final f in old?.files ?? const <PrakFile>[])
              {
                'name': f.name,
                'meta': f.meta,
                if (f.path != null && f.path!.isNotEmpty) 'path': f.path,
              },
          ],
          'github_url': old?.githubUrl ?? '',
          'figma_url': old?.figmaUrl ?? '',
          'project_url': old?.projectUrl ?? '',
          'note': old?.note ?? '',
          'status': 'graded',
          'score': score,
          'feedback': feedback.trim(),
          'updated_at': now.toUtc().toIso8601String(),
        }, onConflict: 'exam_id,user_identifier');
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[ExamSync] gradeProjectSubmission error: $e');
        if (!_isMissingTableError(e)) {
          throw StateError(
            'Nilai ${exam.kind.shortLabel} gagal disimpan ke server. Coba lagi.',
          );
        }
      }
    }

    _submissions[key] = ExamSubmissionRecord(
      examId: exam.id,
      courseId: exam.courseId,
      kind: exam.kind,
      type: ExamType.project,
      userIdentifier: userIdentifier,
      userName: userName,
      projectName: old?.projectName ?? '',
      files: old?.files ?? const [],
      githubUrl: old?.githubUrl ?? '',
      figmaUrl: old?.figmaUrl ?? '',
      projectUrl: old?.projectUrl ?? '',
      note: old?.note ?? '',
      status: 'graded',
      score: score,
      feedback: feedback.trim(),
      submittedAt: old?.submittedAt ?? now,
      updatedAt: now,
    );
    notifyListeners();

    final cName = PraktikumSyncService.instance.courseById(exam.courseId).name;
    NotificationSyncService.instance.push(
      role: 'praktikan',
      targetUser: userIdentifier,
      icon: 'trophy',
      title: 'Nilai ${exam.kind.shortLabel} Tersedia',
      body:
          'Praktikum $cName: nilai ${exam.title} anda $score / 100 telah dipublikasikan',
      targetKey: 'detailNilai',
      courseId: exam.courseId,
      courseName: cName,
      important: true,
    );
  }
}
