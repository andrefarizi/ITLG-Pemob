import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../features/dosen/dosen_store.dart';
import 'exam_sync_service.dart';
import 'notification_sync_service.dart';
import 'praktikum_sync_service.dart';
import '../../features/praktikan/praktikan_store.dart';
import 'presensi_sync_service.dart';
import 'supabase_service.dart';

/// Status validasi nilai akhir per mata kuliah (Dosen ↔ Aslab ↔ Praktikan).
class GradeValidationRecord {
  final String courseId;

  /// 'draft' | 'pending' (diajukan) | 'revision_requested' (revisi) | 'validated'.
  String status;
  String? revisionPart;
  String? revisionNote;
  String? validatedBy;
  DateTime updatedAt;

  GradeValidationRecord({
    required this.courseId,
    this.status = 'pending',
    this.revisionPart,
    this.revisionNote,
    this.validatedBy,
    DateTime? updatedAt,
  }) : updatedAt = updatedAt ?? DateTime.now();

  bool get isDraft => status == 'draft';
  bool get isValidated => status == 'validated';
  bool get isRevisionRequested => status == 'revision_requested';

  factory GradeValidationRecord.fromJson(Map<String, dynamic> json) {
    return GradeValidationRecord(
      courseId: (json['course_id'] ?? 'pemob').toString(),
      status: (json['status'] ?? 'pending').toString(),
      revisionPart: json['revision_part'] as String?,
      revisionNote: json['revision_note'] as String?,
      validatedBy: json['validated_by'] as String?,
      updatedAt: json['updated_at'] != null
          ? (DateTime.tryParse(json['updated_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Catatan sanggahan nilai oleh Praktikan.
class GradeAppealRecord {
  final String id;
  final String courseId;
  final int modul;
  final String userIdentifier;
  final String userName;
  final List<String> components;
  final String reason;
  final String? attachmentName;
  final int currentScore;
  final int proposedScore;
  String? assistantRecommendation;
  String status;
  final DateTime createdAt;

  GradeAppealRecord({
    required this.id,
    required this.courseId,
    required this.modul,
    required this.userIdentifier,
    required this.userName,
    required this.components,
    required this.reason,
    this.attachmentName,
    this.currentScore = 70,
    this.proposedScore = 85,
    this.assistantRecommendation,
    this.status = 'pending',
    required this.createdAt,
  });

  bool get isPending => status == 'pending';
  bool get isRecommendedApprove => status == 'recommended_approve';
  bool get isRecommendedReject => status == 'recommended_reject';
  bool get isWaitingAslab => status == 'pending';
  /// Menunggu keputusan Dosen = sudah diberi rekomendasi oleh Aslab.
  bool get isWaitingDosen =>
      status == 'recommended_approve' || status == 'recommended_reject';
  bool get isApproved => status == 'approved' || status == 'resolved';
  bool get isRejected => status == 'rejected';

  /// Status yang dilihat praktikan.
  String get statusLabel =>
      isApproved ? 'Disetujui' : (isRejected ? 'Ditolak' : 'Diajukan');

  String get initials {
    final parts = userName.trim().split(RegExp(r'\s+')).where((e) => e.isNotEmpty).toList();
    if (parts.isEmpty) return 'PR';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
  }

  factory GradeAppealRecord.fromJson(Map<String, dynamic> json) {
    final comps = ((json['components_json'] as List?) ?? const [])
        .map((e) => e.toString())
        .toList();
    return GradeAppealRecord(
      id: (json['id'] ?? '').toString(),
      courseId: (json['course_id'] ?? 'pemob').toString(),
      modul: (json['modul'] as num?)?.toInt() ?? 4,
      userIdentifier: (json['user_identifier'] ?? '').toString(),
      userName: (json['user_name'] ?? 'Praktikan').toString(),
      components: comps,
      reason: (json['reason'] ?? '').toString(),
      attachmentName: json['attachment_name'] as String?,
      currentScore: (json['current_score'] as num?)?.toInt() ?? 70,
      proposedScore: (json['proposed_score'] as num?)?.toInt() ?? 85,
      assistantRecommendation: json['assistant_recommendation'] as String?,
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Catatan pesan tindak lanjut Dosen ke Asisten (Dosen ↔ Aslab ↔ Praktikan).
class AssistantFollowUpRecord {
  final String id;
  final String studentNim;
  final String studentName;
  final String assistantName;
  final String followUpType;
  final String message;
  String status;
  final DateTime createdAt;

  AssistantFollowUpRecord({
    required this.id,
    required this.studentNim,
    required this.studentName,
    required this.assistantName,
    required this.followUpType,
    required this.message,
    this.status = 'pending',
    required this.createdAt,
  });

  bool get isDone => status == 'done';

  String get formattedClock {
    final local = createdAt.toLocal();
    return '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')} WIB';
  }

  factory AssistantFollowUpRecord.fromJson(Map<String, dynamic> json) {
    return AssistantFollowUpRecord(
      id: (json['id'] ?? '').toString(),
      studentNim: (json['student_nim'] ?? '').toString(),
      studentName: (json['student_name'] ?? 'Praktikan').toString(),
      assistantName: (json['assistant_name'] ?? 'Asisten Lab').toString(),
      followUpType: (json['followup_type'] ?? 'Konsultasi').toString(),
      message: (json['message'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Riwayat unduhan laporan Dosen yang tersinkron ke Supabase.
class ReportDownloadRecord {
  final String id;
  final String title;
  final String courseName;
  final String fileName;
  final String format;
  final String sizeLabel;
  final String localPath;
  final String downloadedBy;
  final DateTime createdAt;

  const ReportDownloadRecord({
    required this.id,
    required this.title,
    required this.courseName,
    required this.fileName,
    required this.format,
    required this.sizeLabel,
    required this.localPath,
    required this.downloadedBy,
    required this.createdAt,
  });

  bool get isSpreadsheet {
    final f = format.toLowerCase();
    final n = fileName.toLowerCase();
    return f == 'xlsx' || f == 'csv' || n.endsWith('.xlsx') || n.endsWith('.csv');
  }

  String get monthHeader {
    const monthsFull = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember',
    ];
    final local = createdAt.toLocal();
    return '${monthsFull[local.month - 1]} ${local.year}';
  }

  String get metaLabel {
    const monthsShort = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final local = createdAt.toLocal();
    final dd = local.day.toString().padLeft(2, '0');
    return '$dd ${monthsShort[local.month - 1]} ${local.year} • $sizeLabel';
  }

  DosenDownload toDosenDownload() =>
      DosenDownload(monthHeader, fileName, metaLabel, isSpreadsheet);

  factory ReportDownloadRecord.fromJson(Map<String, dynamic> json) {
    return ReportDownloadRecord(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? 'Laporan Praktikum').toString(),
      courseName: (json['course_name'] ?? 'Semua Praktikum').toString(),
      fileName: (json['file_name'] ?? 'Laporan.pdf').toString(),
      format: (json['format'] ?? 'PDF').toString(),
      sizeLabel: (json['size_label'] ?? '120 KB').toString(),
      localPath: (json['local_path'] ?? '').toString(),
      downloadedBy: (json['downloaded_by'] ?? 'Dosen Pengampu').toString(),
      createdAt: json['created_at'] != null
          ? (DateTime.tryParse(json['created_at'].toString()) ?? DateTime.now())
          : DateTime.now(),
    );
  }
}

/// Bobot persentase komponen nilai akhir per praktikum (total harus 100%).
class GradeWeights {
  final String courseId;
  final int tugas;
  final int kuis;
  final int uts;
  final int uas;
  final int presensi;
  final String? updatedBy;
  final DateTime? updatedAt;

  const GradeWeights({
    this.courseId = 'pemob',
    this.tugas = 25,
    this.kuis = 0,
    this.uts = 25,
    this.uas = 25,
    this.presensi = 25,
    this.updatedBy,
    this.updatedAt,
  });

  static GradeWeights defaultsFor(String courseId) =>
      GradeWeights(courseId: courseId);

  int get total => tugas + kuis + uts + uas + presensi;

  bool get isValid =>
      tugas >= 0 &&
      kuis >= 0 &&
      uts >= 0 &&
      uas >= 0 &&
      presensi >= 0 &&
      tugas <= 100 &&
      kuis <= 100 &&
      uts <= 100 &&
      uas <= 100 &&
      presensi <= 100 &&
      total == 100;

  List<({String key, String label, int pct})> get components => [
    (key: 'tugas', label: 'Tugas', pct: tugas),
    (key: 'kuis', label: 'Kuis', pct: kuis),
    (key: 'uts', label: 'UTS', pct: uts),
    (key: 'uas', label: 'UAS', pct: uas),
    (key: 'presensi', label: 'Presensi', pct: presensi),
  ];

  /// Ringkasan singkat komponen aktif (> 0%).
  String get summaryLabel {
    final active = [
      for (final c in components)
        if (c.pct > 0) '${c.label} ${c.pct}%',
    ];
    if (active.isEmpty) return 'Belum diatur';
    return active.join(' • ');
  }

  /// Aturan hitung singkat, dipakai di samping bobot yang sudah tampil.
  String get ruleLabel {
    final terlewat = [if (tugas > 0) 'tugas', if (kuis > 0) 'kuis'].join(' dan ');
    return terlewat.isEmpty
        ? 'Yang belum dinilai tidak ikut dihitung.'
        : '${terlewat[0].toUpperCase()}${terlewat.substring(1)} yang terlewat '
              'dihitung 0, yang belum dinilai tidak ikut dihitung.';
  }

  /// Bobot beserta aturan hitungnya.
  String get formulaLabel => '$summaryLabel. $ruleLabel';

  GradeWeights copyWith({
    String? courseId,
    int? tugas,
    int? kuis,
    int? uts,
    int? uas,
    int? presensi,
    String? updatedBy,
    DateTime? updatedAt,
  }) {
    return GradeWeights(
      courseId: courseId ?? this.courseId,
      tugas: tugas ?? this.tugas,
      kuis: kuis ?? this.kuis,
      uts: uts ?? this.uts,
      uas: uas ?? this.uas,
      presensi: presensi ?? this.presensi,
      updatedBy: updatedBy ?? this.updatedBy,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbJson() => {
    'course_id': courseId,
    'tugas_pct': tugas,
    'kuis_pct': kuis,
    'uts_pct': uts,
    'uas_pct': uas,
    'presensi_pct': presensi,
    if (updatedBy != null && updatedBy!.isNotEmpty) 'updated_by': updatedBy,
    'updated_at': (updatedAt ?? DateTime.now()).toUtc().toIso8601String(),
  };

  factory GradeWeights.fromJson(Map<String, dynamic> json) {
    int readPct(String key, int fallback) =>
        ((json[key] as num?)?.toInt() ?? fallback).clamp(0, 100);
    final parsed = GradeWeights(
      courseId: (json['course_id'] ?? 'pemob').toString(),
      tugas: readPct('tugas_pct', 25),
      kuis: readPct('kuis_pct', 0),
      uts: readPct('uts_pct', 25),
      uas: readPct('uas_pct', 25),
      presensi: readPct('presensi_pct', 25),
      updatedBy: json['updated_by'] as String?,
      updatedAt: json['updated_at'] != null
          ? DateTime.tryParse(json['updated_at'].toString())
          : null,
    );
    return parsed.isValid ? parsed : GradeWeights.defaultsFor(parsed.courseId);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is GradeWeights &&
          courseId == other.courseId &&
          tugas == other.tugas &&
          kuis == other.kuis &&
          uts == other.uts &&
          uas == other.uas &&
          presensi == other.presensi;

  @override
  int get hashCode =>
      Object.hash(courseId, tugas, kuis, uts, uas, presensi);
}

/// Layanan sinkronisasi nilai, validasi dosen, dan sanggahan.
class NilaiSyncService extends ChangeNotifier {
  static final NilaiSyncService instance = NilaiSyncService._internal();
  NilaiSyncService._internal() {
    _seedDefaults();
  }

  static const String _localWeightsKey = 'itlg_grade_weights_v1';

  final Map<String, GradeValidationRecord> _validations = {};
  final Map<String, GradeWeights> _weightsByCourse = {};
  final List<GradeAppealRecord> _appeals = [];
  final List<AssistantFollowUpRecord> _followUps = [];
  final List<ReportDownloadRecord> _reportDownloads = [];
  String _selectedCourseId = 'pemob';

  String get selectedCourseId => _selectedCourseId;

  List<AssistantFollowUpRecord> get allFollowUps =>
      List.unmodifiable(_followUps);

  List<ReportDownloadRecord> get reportDownloads =>
      List.unmodifiable(_reportDownloads);

  /// Rincian nilai per modul dari data praktikan itu sendiri. `attend` null bila
  /// presensinya tidak tercatat.
  List<({String label, int? tugasScore, int? kuisScore, PrakAttend? attend})>
      moduleBreakdownForStudent({
    required String courseId,
    required String nim,
  }) {
    final prak = PraktikumSyncService.instance;
    final pres = PresensiSyncService.instance;
    final course = prak.courseById(courseId);
    final at = rekapAt(courseId);
    final meetings = [...course.meetings]
      ..sort((a, b) => a.number.compareTo(b.number));
    return [
      for (final m in meetings)
        (
          label: 'Modul ${m.number}',
          tugasScore: prak.countedTaskScore(course, m, nim, now: at),
          kuisScore: prak.countedQuizScore(course, m, nim, now: at),
          attend: switch (pres.effectiveStatus(courseId, m, nim, now: at)) {
            PrakAttend.belum || PrakAttend.upcoming => null,
            final st => st,
          },
        ),
    ];
  }

  /// Waktu acuan tenggat. Setelah divalidasi pekerjaan terkunci, jadi tenggat
  /// yang lewat sesudahnya tidak boleh menurunkan nilai yang sudah disahkan.
  DateTime rekapAt(String courseId) {
    final val = validationFor(courseId);
    return val.isValidated ? val.updatedAt : DateTime.now();
  }

  /// Bobot nilai aktif untuk satu mata kuliah (bawaan 25/0/25/25/25).
  GradeWeights weightsFor(String courseId) =>
      _weightsByCourse[courseId] ?? GradeWeights.defaultsFor(courseId);

  /// Rumus nilai akhir sesuai bobot mata kuliah tersebut.
  String formulaLabelFor(String courseId) => weightsFor(courseId).formulaLabel;

  String ruleLabelFor(String courseId) => weightsFor(courseId).ruleLabel;

  Map<String, GradeWeights> get allGradeWeights =>
      Map.unmodifiable(_weightsByCourse);

  bool _isMissingTableError(Object e) {
    final s = e.toString().toLowerCase();
    return s.contains('42p01') ||
        s.contains('pgrst205') ||
        s.contains('could not find the table') ||
        s.contains('does not exist');
  }

  /// Muat bobot nilai yang pernah disimpan di perangkat ini.
  Future<void> loadLocalWeights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_localWeightsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      var changed = false;
      decoded.forEach((key, value) {
        if (value is Map) {
          final map = Map<String, dynamic>.from(value);
          map['course_id'] ??= key.toString();
          final rec = GradeWeights.fromJson(map);
          if (rec.isValid) {
            _weightsByCourse[rec.courseId] = rec;
            changed = true;
          }
        }
      });
      if (changed) notifyListeners();
    } catch (e) {
      debugPrint('[NilaiSync] loadLocalWeights dilewati: $e');
    }
  }

  Future<void> _saveLocalWeights() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final payload = <String, dynamic>{
        for (final e in _weightsByCourse.entries) e.key: e.value.toDbJson(),
      };
      await prefs.setString(_localWeightsKey, jsonEncode(payload));
    } catch (e) {
      debugPrint('[NilaiSync] _saveLocalWeights dilewati: $e');
    }
  }

  /// Simpan bobot persentase nilai per praktikum dari Aslab/Dosen.
  /// Mengembalikan `true` jika tersimpan di server, `false` jika aplikasi
  /// berjalan tanpa server. Bila server menolak, tidak ada yang berubah di HP
  /// agar asisten, dosen, dan praktikan selalu memakai bobot yang sama.
  Future<bool> saveGradeWeights(
    GradeWeights weights, {
    required String updatedBy,
  }) async {
    if (!weights.isValid) {
      throw StateError(
        'Total persentase bobot nilai harus tepat 100% '
        '(saat ini ${weights.total}%).',
      );
    }
    if (isCourseValidated(weights.courseId)) {
      throw StateError(
        'Nilai akhir praktikum ini sudah divalidasi dosen sehingga bobot '
        'tidak dapat diubah.',
      );
    }

    final saved = weights.copyWith(
      updatedBy: updatedBy.trim().isEmpty ? 'Asisten Lab' : updatedBy.trim(),
      updatedAt: DateTime.now(),
    );

    var synced = false;
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client
            .from('grade_weights')
            .upsert(saved.toDbJson(), onConflict: 'course_id');
        _backendAvailable = true;
        synced = true;
      } catch (e) {
        debugPrint('[NilaiSync] saveGradeWeights error: $e');
        if (e.toString().contains('sudah divalidasi')) {
          await refreshFromBackend();
          throw StateError(
            'Nilai akhir praktikum ini sudah divalidasi dosen sehingga bobot '
            'tidak dapat diubah.',
          );
        }
        throw StateError(
          _isMissingTableError(e)
              ? 'Pengaturan bobot belum aktif di server. Hubungi pengelola aplikasi.'
              : 'Bobot nilai gagal disimpan ke server. Periksa koneksi lalu coba lagi.',
        );
      }
    }

    _weightsByCourse[saved.courseId] = saved;
    await _saveLocalWeights();
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(saved.courseId);
    NotificationSyncService.instance.push(
      role: 'dosen',
      icon: 'clipboard',
      title: 'Bobot Nilai ${course.name} Diperbarui',
      body: '${saved.updatedBy} memperbarui bobot: ${saved.summaryLabel}.',
      targetKey: 'validasi',
      courseId: saved.courseId,
    );

    return synced;
  }

  @visibleForTesting
  void setGradeWeightsForTest(GradeWeights weights) {
    _weightsByCourse[weights.courseId] = weights;
    notifyListeners();
  }

  @visibleForTesting
  void resetGradeWeightsForTest() {
    _weightsByCourse.clear();
    notifyListeners();
  }

  /// Hitung nilai akhir berbobot. Komponen bernilai null (belum dilaksanakan)
  /// tidak menghukum praktikan—bobot komponen yang sudah ada dinormalisasi
  /// secara proporsional. Mengembalikan null bila belum ada komponen akademik
  /// berbobot > 0 yang dinilai.
  static int? computeFinal({
    required List<int> tugas,
    List<int> kuis = const [],
    int? uts,
    int? uas,
    int? presensi,
    GradeWeights weights = const GradeWeights(),
  }) {
    final tugasAvg = tugas.isEmpty
        ? null
        : tugas.reduce((a, b) => a + b) / tugas.length;
    final kuisAvg = kuis.isEmpty
        ? null
        : kuis.reduce((a, b) => a + b) / kuis.length;

    final hasAcademicWeight =
        weights.tugas + weights.kuis + weights.uts + weights.uas > 0;
    final hasAcademicScore =
        (weights.tugas > 0 && tugasAvg != null) ||
        (weights.kuis > 0 && kuisAvg != null) ||
        (weights.uts > 0 && uts != null) ||
        (weights.uas > 0 && uas != null);

    if (hasAcademicWeight && !hasAcademicScore) return null;

    var weightedSum = 0.0;
    var activeWeight = 0;

    void add(double? score, int weight) {
      if (weight <= 0 || score == null) return;
      weightedSum += score * weight;
      activeWeight += weight;
    }

    add(tugasAvg, weights.tugas);
    add(kuisAvg, weights.kuis);
    add(uts?.toDouble(), weights.uts);
    add(uas?.toDouble(), weights.uas);
    add(presensi?.toDouble(), weights.presensi);

    if (activeWeight == 0) return null;
    return (weightedSum / activeWeight).round().clamp(0, 100);
  }

  /// Nilai UTS/UAS: null bila belum dinilai, 0 bila ujian ditutup tanpa jawaban.
  int? _examScore(String courseId, ExamKind kind, String nim, DateTime at) {
    final sync = ExamSyncService.instance;
    final exam = sync.examFor(courseId, kind);
    if (exam == null) return null;
    final sub = sync.submissionForStudent(exam.id, nim);
    if (sub == null) return exam.closeAt.isAfter(at) ? null : 0;
    return sub.isGraded ? sub.score : null;
  }

  /// Nilai akhir satu praktikan; dipakai halaman Dosen, Aslab, dan Praktikan.
  ({
    int? tugas,
    int tugasCount,
    int? kuis,
    int kuisCount,
    int? uts,
    int? uas,
    int? presensi,
    int? akhir,
  })
  finalGradeFor(String courseId, String nim) {
    final prak = PraktikumSyncService.instance;
    final at = rekapAt(courseId);
    final tugas = prak.countedTaskScores(courseId, nim, now: at);
    final kuis = prak.countedQuizScores(courseId, nim, now: at);
    final hadirAlpa = PresensiSyncService.instance.summaryForCourse(
      prak.courseById(courseId),
      nim,
      now: at,
    );
    final presensi = PresensiSyncService.attendancePercent(
      hadir: hadirAlpa.hadir,
      alpa: hadirAlpa.alpa,
    );
    final uts = _examScore(courseId, ExamKind.uts, nim, at);
    final uas = _examScore(courseId, ExamKind.uas, nim, at);
    final weights = weightsFor(courseId);
    return (
      tugas: tugas.isEmpty
          ? null
          : (tugas.reduce((a, b) => a + b) / tugas.length).round(),
      tugasCount: tugas.length,
      kuis: kuis.isEmpty
          ? null
          : (kuis.reduce((a, b) => a + b) / kuis.length).round(),
      kuisCount: kuis.length,
      uts: uts,
      uas: uas,
      presensi: presensi,
      akhir: computeFinal(
        tugas: tugas,
        kuis: kuis,
        uts: uts,
        uas: uas,
        presensi: presensi,
        weights: weights,
      ),
    );
  }

  /// Simpan riwayat unduhan laporan Dosen ke Supabase (`public.report_downloads`).
  Future<ReportDownloadRecord> recordReportDownload({
    required String title,
    required String courseName,
    required String fileName,
    required String format,
    required String sizeLabel,
    required String localPath,
    required String downloadedBy,
  }) async {
    final now = DateTime.now();
    final rec = ReportDownloadRecord(
      id: 'local-dl-${now.millisecondsSinceEpoch}',
      title: title,
      courseName: courseName,
      fileName: fileName,
      format: format,
      sizeLabel: sizeLabel,
      localPath: localPath,
      downloadedBy: downloadedBy,
      createdAt: now,
    );
    _reportDownloads.insert(0, rec);
    notifyListeners();

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('report_downloads').insert({
          'title': title,
          'course_name': courseName,
          'file_name': fileName,
          'format': format,
          'size_label': sizeLabel,
          'local_path': localPath,
          'downloaded_by': downloadedBy,
          'created_at': now.toUtc().toIso8601String(),
        });
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] recordReportDownload error: $e');
      }
    }
    return rec;
  }

  List<AssistantFollowUpRecord> followUpsForStudent(String studentNim) {
    return _followUps.where((f) => f.studentNim == studentNim).toList();
  }

  AssistantFollowUpRecord? latestFollowUpForStudent(String studentNim) {
    for (final f in _followUps) {
      if (f.studentNim == studentNim) return f;
    }
    return null;
  }

  /// Gabungkan daftar praktikan berisiko dasar dengan nilai & presensi live BE.
  List<DosenStudent> liveAtRiskStudents(List<DosenStudent> baseStudents) {
    final prak = PraktikumSyncService.instance;
    final presensi = PresensiSyncService.instance;
    final result = <DosenStudent>[];

    for (final course in prak.courses) {
      final names = <String, String>{};
      for (final r in presensi.recordsForCourse(course.id)) {
        names[r.userIdentifier] = r.userName;
      }
      final scoresByNim = <String, List<int>>{};
      for (final sub in prak.allSubmissions) {
        if (sub.courseId != course.id) continue;
        names.putIfAbsent(sub.userIdentifier, () => sub.userName);
        if (sub.status == 'graded' && sub.score != null) {
          scoresByNim.putIfAbsent(sub.userIdentifier, () => []).add(sub.score!);
        }
      }

      for (final nim in names.keys) {
        final (:hadir, :izin, :alpa, doneMeetings: _) = presensi
            .summaryForCourse(course, nim);
        final att =
            PresensiSyncService.attendancePercent(hadir: hadir, alpa: alpa) ??
                100;
        final sc = scoresByNim[nim];
        final score = (sc == null || sc.isEmpty)
            ? -1
            : (sc.reduce((x, y) => x + y) / sc.length).round();
        final lowAtt = att < 75;
        final lowScore = score >= 0 && score < 70;
        if (!lowAtt && !lowScore) continue;

        final name = names[nim]!;
        final parts = name.trim().split(RegExp(r'\s+'));
        final init = parts.length >= 2 && parts[1].isNotEmpty
            ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
            : (name.isNotEmpty ? name[0].toUpperCase() : 'PR');
        final sortedMeetings = [
          for (final m in course.meetings)
            (m, presensi.effectiveStatus(course.id, m, nim)),
        ]
          ..removeWhere(
            (e) => e.$2 == PrakAttend.belum || e.$2 == PrakAttend.upcoming,
          )
          ..sort((x, y) => x.$1.number.compareTo(y.$1.number));
        result.add(
          DosenStudent(
            initials: init,
            name: name,
            nim: nim,
            kelas: course.name,
            attendance: att,
            score: score,
            highRisk: lowAtt && lowScore,
            hadir: hadir,
            izin: izin,
            alpa: alpa,
            meetings: [
              for (final (m, status) in sortedMeetings)
                DosenMeeting(
                  number: m.number,
                  module: m.module,
                  date: m.date.split(' • ').first,
                  status: switch (status) {
                    PrakAttend.hadir => MeetingStatus.hadir,
                    PrakAttend.izin || PrakAttend.pending => MeetingStatus.izin,
                    _ => MeetingStatus.alpa,
                  },
                  note: switch (presensi
                      .recordFor(course.id, m.number, nim)
                      ?.note) {
                    null || '' => null,
                    final note => note,
                  },
                ),
            ],
            asisten: course.asisten,
            asistenInitials: course.asistenInitials,
            followUp: lowAtt ? 0 : 2,
            message:
                'Halo ${course.asisten.split(' ').first}, mohon bantu tindak lanjut untuk $name ($nim) di Praktikum ${course.name} terkait capaian praktikum.',
          ),
        );
      }
    }
    result.sort((x, y) {
      if (x.highRisk != y.highRisk) return x.highRisk ? -1 : 1;
      return x.attendance.compareTo(y.attendance);
    });
    return result;
  }

  void selectCourse(String courseId) {
    if (_selectedCourseId == courseId) return;
    _selectedCourseId = courseId;
    notifyListeners();
  }

  RealtimeChannel? _channel;
  bool _initialized = false;
  bool _backendAvailable = false;
  bool get isBackendAvailable => _backendAvailable;

  List<GradeAppealRecord> get appeals => List.unmodifiable(_appeals);

  GradeAppealRecord? appealFor(
      String courseId, int modul, String userIdentifier) {
    for (final a in _appeals) {
      if (a.courseId == courseId &&
          a.modul == modul &&
          a.userIdentifier == userIdentifier) {
        return a;
      }
    }
    return null;
  }

  GradeAppealRecord? pendingAppealForStudent(
      String courseId, String userIdentifier) {
    for (final a in _appeals) {
      if (a.courseId == courseId &&
          a.userIdentifier == userIdentifier &&
          a.status == 'pending') {
        return a;
      }
    }
    return null;
  }

  List<GradeAppealRecord> pendingAppealsForCourse(String courseId) {
    return _appeals
        .where((a) => a.courseId == courseId && a.status == 'pending')
        .toList();
  }

  /// Tandai sanggahan nilai sebagai selesai ditinjau saat Aslab menyimpan
  Future<void> resolveAppeal({
    required String courseId,
    required int modul,
    required String userIdentifier,
    required int newScore,
    required String feedback,
  }) async {
    GradeAppealRecord? matched;
    for (final a in _appeals) {
      if (a.courseId == courseId &&
          a.modul == modul &&
          a.userIdentifier == userIdentifier &&
          a.status != 'resolved') {
        a.status = 'resolved';
        matched = a;
      }
    }
    if (matched == null) return;
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(courseId);
    NotificationSyncService.instance.push(
      role: 'praktikan',
      targetUser: userIdentifier,
      icon: 'circle_check',
      title: 'Sanggahan Modul $modul Diselesaikan',
      body:
          'Praktikum ${course.name}: nilai diperbarui menjadi $newScore / 100${feedback.isNotEmpty ? ' • $feedback' : ''}',
      targetKey: 'detailNilai',
      important: true,
    );

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client
            .from('grade_appeals')
            .update({'status': 'resolved'})
            .eq('course_id', courseId)
            .eq('modul', modul)
            .eq('user_identifier', userIdentifier);
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] resolveAppeal error: $e');
      }
    }
  }

  GradeValidationRecord validationFor(String courseId) {
    return _validations[courseId] ??
        GradeValidationRecord(courseId: courseId, status: 'pending');
  }

  bool isCourseValidated(String courseId) =>
      validationFor(courseId).isValidated;

  int get pendingValidationCount =>
      _validations.values.where((v) => !v.isValidated).length;

  int get pendingAppealCount => _appeals.where((a) => a.isWaitingAslab).length;
  int get pendingDosenAppealCount =>
      _appeals.where((a) => a.isWaitingDosen).length;

  /// Rekomendasi sanggahan (Aslab) atau Keputusan akhir sanggahan (Dosen).
  Future<void> decideAppeal({
    required GradeAppealRecord appeal,
    required bool approve,
    int? newScore,
    String? rejectionReason,
    required String decidedBy,
    bool byDosen = false,
  }) async {
    final oldScore = appeal.currentScore;
    final finalScore = newScore ?? appeal.proposedScore;
    final cleanReason = rejectionReason?.trim() ?? '';
    final compLabel = appeal.components.isNotEmpty
        ? appeal.components.first
        : 'Modul ${appeal.modul}';
    // Nama bergelar sering diakhiri titik ("M.Kom.") — hindari "M.Kom..".
    final decidedByClean = decidedBy.trim().replaceAll(RegExp(r'\.+$'), '');

    final newStatus = byDosen
        ? (approve ? 'approved' : 'rejected')
        : (approve ? 'recommended_approve' : 'recommended_reject');
    final newRecommendation = byDosen
        ? appeal.assistantRecommendation
        : (approve
            ? 'Rekomendasi Asisten ($decidedBy): setujui ($finalScore), rubrik poin sudah terpenuhi.'
            : 'Rekomendasi Asisten ($decidedBy): tolak${cleanReason.isNotEmpty ? ' • $cleanReason' : ''}.');

    // Simpan ke server lebih dulu agar status, nilai, dan log selalu sama.
    final client = SupabaseService.instance.client;
    if (client != null) {
      final nowIso = DateTime.now().toUtc().toIso8601String();
      try {
        await client
            .from('grade_appeals')
            .update({
              'status': newStatus,
              'proposed_score': finalScore,
              'assistant_recommendation': newRecommendation,
              if (cleanReason.isNotEmpty) 'rejection_reason': cleanReason,
              if (byDosen) 'decided_by': decidedBy,
              'updated_at': nowIso,
            })
            .eq('course_id', appeal.courseId)
            .eq('modul', appeal.modul)
            .eq('user_identifier', appeal.userIdentifier);
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] decideAppeal error: $e');
        throw StateError(
            'Keputusan sanggahan gagal disimpan. Periksa koneksi lalu coba lagi.');
      }
    }

    if (byDosen && approve) {
      // Melempar StateError bila nilai gagal disimpan.
      await PraktikumSyncService.instance.gradeTugasSubmission(
        courseId: appeal.courseId,
        meetingNumber: appeal.modul,
        userIdentifier: appeal.userIdentifier,
        userName: appeal.userName,
        score: finalScore,
        feedback: 'Nilai diperbarui melalui keputusan sanggahan oleh $decidedBy',
      );
      if (client != null) {
        try {
          await client.from('grade_change_logs').insert({
            'course_id': appeal.courseId,
            'modul': appeal.modul,
            'user_identifier': appeal.userIdentifier,
            'user_name': appeal.userName,
            'old_score': oldScore,
            'new_score': finalScore,
            'changed_by': decidedBy,
            'reason': 'Keputusan akhir sanggahan nilai disetujui ($compLabel)',
            'created_at': DateTime.now().toUtc().toIso8601String(),
          });
        } catch (e) {
          debugPrint('[NilaiSync] grade_change_logs error: $e');
        }
      }
    }

    appeal.status = newStatus;
    appeal.assistantRecommendation = newRecommendation;
    notifyListeners();

    if (!byDosen) {
      NotificationSyncService.instance.push(
        role: 'dosen',
        icon: 'clipboard',
        title: 'Rekomendasi Sanggahan dari Asisten',
        body:
            '$decidedBy meninjau sanggahan ${appeal.userName} ($compLabel): ${approve ? 'rekomendasi setujui ($finalScore)' : 'rekomendasi tolak'}. Menunggu keputusan akhir Anda.',
        targetKey: 'validasi',
        courseId: appeal.courseId,
        meetingNumber: appeal.modul,
        important: true,
      );
      return;
    }

    NotificationSyncService.instance.push(
      role: 'praktikan',
      targetUser: appeal.userIdentifier,
      icon: approve ? 'circle_check' : 'info',
      title: approve ? 'Sanggahan Nilai Disetujui' : 'Sanggahan Nilai Ditolak',
      body: approve
          ? 'Nilai $compLabel diperbarui menjadi $finalScore oleh $decidedByClean.'
          : 'Sanggahan $compLabel ditolak oleh $decidedByClean.${cleanReason.isNotEmpty ? ' Alasan: $cleanReason' : ''}',
      targetKey: 'detailNilai',
      courseId: appeal.courseId,
      meetingNumber: appeal.modul,
      important: true,
    );

    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'circle_check',
      title: 'Keputusan Akhir Sanggahan oleh Dosen',
      body:
          '${appeal.userName} ($compLabel): ${approve ? 'Disetujui ($finalScore)' : 'Ditolak'} oleh $decidedByClean.',
      targetKey: 'evaluasi',
      courseId: appeal.courseId,
      meetingNumber: appeal.modul,
      important: true,
    );
  }

  /// Ajukan ulang rekap nilai dari Aslab ke Dosen setelah revisi selesai.
  Future<void> resubmitValidation(String courseId,
      {required String submittedBy}) async {
    final now = DateTime.now();
    final rec = validationFor(courseId);
    rec.status = 'pending';
    rec.updatedAt = now;
    _validations[courseId] = rec;
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(courseId);
    NotificationSyncService.instance.push(
      role: 'dosen',
      icon: 'shield_check_outline',
      title: 'Rekap Nilai Diajukan Ulang',
      body:
          'Praktikum ${course.name} • diajukan ulang oleh $submittedBy untuk validasi.',
      targetKey: 'validasi',
      important: true,
    );

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('grade_validations').upsert(
          {
            'course_id': courseId,
            'status': 'pending',
            'validated_by': submittedBy,
            'updated_at': now.toUtc().toIso8601String(),
          },
          onConflict: 'course_id',
        );
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] resubmitValidation error: $e');
        await refreshFromBackend();
        throw StateError(
            'Rekap gagal diajukan ulang. Periksa koneksi lalu coba lagi.');
      }
    }
  }

  /// Tandai arahan tindak lanjut dari Dosen sudah ditindaklanjuti oleh Aslab.
  Future<void> markFollowUpDone(String id, {required String byAslab}) async {
    AssistantFollowUpRecord? target;
    for (final f in _followUps) {
      if (f.id == id) {
        f.status = 'done';
        target = f;
        break;
      }
    }
    if (target == null) return;

    NotificationSyncService.instance.push(
      role: 'dosen',
      icon: 'circle_check',
      title: 'Arahan Ditindaklanjuti',
      body: '$byAslab menindaklanjuti arahan untuk ${target.studentName}.',
      targetKey: 'peringatan',
      important: false,
    );
    notifyListeners();

    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        if (!target.id.startsWith('local-') && !target.id.startsWith('fu-seed-')) {
          await client
              .from('assistant_followups')
              .update({'status': 'done'})
              .eq('id', target.id);
        } else {
          await client
              .from('assistant_followups')
              .update({'status': 'done'})
              .eq('student_nim', target.studentNim)
              .eq('message', target.message);
        }
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] markFollowUpDone error: $e');
        target.status = 'pending';
        notifyListeners();
        throw StateError(
            'Status tindak lanjut gagal disimpan. Periksa koneksi lalu coba lagi.');
      }
    }
  }

  void _seedDefaults() {
    _validations
      ..clear()
      ..addAll({
        'pemob': GradeValidationRecord(
          courseId: 'pemob',
          status: 'revision_requested',
          revisionPart: 'Modul 3',
          revisionNote:
              'Tolong cek ulang nilai Modul 3. Ada 3 praktikan bernilai 0 padahal sudah mengumpulkan.',
        ),
        'desain': GradeValidationRecord(courseId: 'desain', status: 'pending'),
        'adj': GradeValidationRecord(courseId: 'adj', status: 'validated'),
        'ml': GradeValidationRecord(courseId: 'ml', status: 'validated'),
      });

    if (_appeals.isEmpty) {
      _appeals.addAll([
        GradeAppealRecord(
          id: 'app-seed-1',
          courseId: 'pemob',
          modul: 3,
          userIdentifier: '231402045',
          userName: 'Rina Novita',
          components: const ['Tugas 3'],
          reason:
              'Fitur login dan validasi form sudah sesuai rubrik poin 2 dan 3. Mohon dicek ulang.',
          attachmentName: 'bukti_tugas3.pdf',
          currentScore: 70,
          proposedScore: 85,
          assistantRecommendation:
              'Rekomendasi Asisten (Abbil Rizki): setujui, rubrik poin 2 sudah terpenuhi.',
          status: 'pending',
          createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        ),
        GradeAppealRecord(
          id: 'app-seed-2',
          courseId: 'pemob',
          modul: 4,
          userIdentifier: '231402052',
          userName: 'Dimas Saputra',
          components: const ['Kuis Modul 4'],
          reason:
              'Soal nomor 7 punya dua jawaban benar menurut modul halaman 12.',
          attachmentName: 'screenshot_soal7.png',
          currentScore: 60,
          proposedScore: 75,
          assistantRecommendation:
              'Rekomendasi Asisten (Abbil Rizki): perlu peninjauan kunci soal nomor 7.',
          status: 'pending',
          createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        ),
      ]);
    }

    if (_followUps.isEmpty) {
      _followUps.addAll([
        AssistantFollowUpRecord(
          id: 'fu-seed-1',
          studentNim: '231402067',
          studentName: 'Yoga Siregar',
          assistantName: 'Abbil Rizki',
          followUpType: 'Kehadiran',
          message:
              'Mohon bantu ingatkan Yoga soal kehadiran dan jadwalkan konsultasi sebelum Pertemuan 6.',
          status: 'pending',
          createdAt: DateTime.now().subtract(const Duration(hours: 3)),
        ),
        AssistantFollowUpRecord(
          id: 'fu-seed-2',
          studentNim: '231402067',
          studentName: 'Yoga Siregar',
          assistantName: 'Feri Gunawan',
          followUpType: 'Remedial',
          message: 'Berikan tugas remedial Modul 2 sebelum pertemuan berikutnya.',
          status: 'done',
          createdAt: DateTime.now().subtract(const Duration(days: 6)),
        ),
      ]);
    }
  }

  Future<void> initialize() async {
    if (_initialized) return;
    _initialized = true;
    await loadLocalWeights();
    await refreshFromBackend();
    _subscribeRealtime();
  }

  Future<void> refreshFromBackend() async {
    final client = SupabaseService.instance.client;
    if (client == null) return;
    try {
      final valRows = await client.from('grade_validations').select();
      _validations.clear();
      for (final r in valRows) {
        final rec =
            GradeValidationRecord.fromJson(Map<String, dynamic>.from(r));
        _validations[rec.courseId] = rec;
      }

      try {
        final weightRows = await client.from('grade_weights').select();
        _weightsByCourse.clear();
        for (final r in weightRows) {
          final rec = GradeWeights.fromJson(Map<String, dynamic>.from(r));
          _weightsByCourse[rec.courseId] = rec;
        }
        await _saveLocalWeights();
      } catch (e) {
        debugPrint('[NilaiSync] Load grade_weights dilewati: $e');
        if (_isMissingTableError(e)) {
          // Semua orang memakai bobot bawaan selama server belum menyimpannya.
          _weightsByCourse.clear();
          await _saveLocalWeights();
        }
      }

      final appRows = await client
          .from('grade_appeals')
          .select()
          .order('created_at', ascending: false)
          .limit(50);
      _appeals
        ..clear()
        ..addAll(appRows
            .map((r) => GradeAppealRecord.fromJson(Map<String, dynamic>.from(r))));

      try {
        final followRows = await client
            .from('assistant_followups')
            .select()
            .order('created_at', ascending: false)
            .limit(50);
        if (followRows.isNotEmpty) {
          _followUps
            ..clear()
            ..addAll(followRows.map((r) =>
                AssistantFollowUpRecord.fromJson(Map<String, dynamic>.from(r))));
        }
      } catch (e) {
        debugPrint('[NilaiSync] Load assistant_followups dilewati: $e');
      }

      try {
        final dlRows = await client
            .from('report_downloads')
            .select()
            .order('created_at', ascending: false)
            .limit(50);
        if (dlRows.isNotEmpty) {
          _reportDownloads
            ..clear()
            ..addAll(dlRows.map((r) =>
                ReportDownloadRecord.fromJson(Map<String, dynamic>.from(r))));
        }
      } catch (e) {
        debugPrint('[NilaiSync] Load report_downloads dilewati: $e');
      }

      _backendAvailable = true;
      notifyListeners();
      debugPrint(
          '[NilaiSync] Berhasil sinkronisasi ${_validations.length} validasi & ${_appeals.length} sanggahan dari Supabase.');
    } catch (e) {
      _backendAvailable = false;
      debugPrint(
          '[NilaiSync] Menggunakan state nilai bersama (Supabase belum dijalankan / offline): $e');
    }
  }

  void _subscribeRealtime() {
    final client = SupabaseService.instance.client;
    if (client == null) return;
    try {
      _channel?.unsubscribe();
      _channel = client
          .channel('itlg-nilai-sync')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'grade_validations',
            callback: (_) => refreshFromBackend(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'grade_weights',
            callback: (_) => refreshFromBackend(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'grade_appeals',
            callback: (_) => refreshFromBackend(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'assistant_followups',
            callback: (_) => refreshFromBackend(),
          )
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: 'report_downloads',
            callback: (_) => refreshFromBackend(),
          )
          .subscribe();
    } catch (e) {
      debugPrint('[NilaiSync] Gagal pasang realtime channel: $e');
    }
  }

  // Perhitungan Nilai Live lintas Praktikan ↔ Aslab ↔ Dosen

  static String letterForScore(int score) {
    if (score >= 88) return 'A';
    if (score >= 85) return 'A-';
    if (score >= 80) return 'B+';
    if (score >= 75) return 'B';
    if (score >= 70) return 'B-';
    if (score >= 65) return 'C+';
    if (score >= 60) return 'C';
    return 'D';
  }

  /// Nilai semua praktikan yang punya catatan di praktikum ini.
  List<DosenGrade> liveDosenGrades(String courseId) {
    final names = <String, String>{};
    for (final sub in PraktikumSyncService.instance.allSubmissions) {
      if (sub.courseId == courseId) names[sub.userIdentifier] = sub.userName;
    }
    for (final q in PraktikumSyncService.instance.allQuizAttempts) {
      if (q.courseId == courseId) {
        names.putIfAbsent(q.userIdentifier, () => q.userName);
      }
    }
    for (final r in PresensiSyncService.instance.recordsForCourse(courseId)) {
      names.putIfAbsent(r.userIdentifier, () => r.userName);
    }
    final exams = ExamSyncService.instance;
    for (final exam in exams.examsForCourse(courseId)) {
      for (final s in exams.submissionsForExam(exam.id)) {
        names.putIfAbsent(s.userIdentifier, () => s.userName);
      }
    }

    final course = PraktikumSyncService.instance.courseById(courseId);
    final result = <DosenGrade>[
      for (final e in names.entries)
        () {
          final g = finalGradeFor(courseId, e.key);
          return DosenGrade(
            e.value,
            e.key,
            '${g.tugas ?? '-'}',
            g.presensi != null
                ? '${g.presensi}%'
                : (PresensiSyncService.instance.summaryForCourse(course, e.key).izin > 0
                      ? 'Izin'
                      : '-'),
            '${g.akhir ?? '-'}',
            g.akhir == null ? '-' : letterForScore(g.akhir!),
            kuis: '${g.kuis ?? '-'}',
            uts: '${g.uts ?? '-'}',
            uas: '${g.uas ?? '-'}',
          );
        }(),
    ];
    result.sort((x, y) => x.name.compareTo(y.name));
    return result;
  }

  /// Ringkasan statistik nilai & kehadiran live untuk kartu Dosen.
  ({String avgScore, int passCount, int totalCount, int avgAttendPct})
      summarizeGrades(List<DosenGrade> grades) {
    if (grades.isEmpty) {
      return (avgScore: '0,0', passCount: 0, totalCount: 0, avgAttendPct: 0);
    }
    var sumScore = 0.0;
    var scored = 0;
    var sumAttend = 0;
    var attended = 0;
    var pass = 0;
    for (final g in grades) {
      final sc = int.tryParse(g.akhir);
      if (sc != null) {
        sumScore += sc;
        scored++;
        if (sc >= 60) pass++;
      }
      final at = int.tryParse(g.presensi.replaceAll('%', '').trim());
      if (at != null) {
        sumAttend += at;
        attended++;
      }
    }
    final avg = scored == 0
        ? '-'
        : (sumScore / scored).toStringAsFixed(1).replaceAll('.', ',');
    final avgAtt = attended == 0 ? 0 : (sumAttend / attended).round();
    return (
      avgScore: avg,
      passCount: pass,
      totalCount: grades.length,
      avgAttendPct: avgAtt,
    );
  }

  // Aksi Backend: Validasi Dosen, Minta Revisi, Sanggah Nilai, Hubungi Asisten

  Iterable<ExamSubmissionRecord> _examSubmissions(String courseId) => [
    for (final exam in ExamSyncService.instance.examsForCourse(courseId))
      ...ExamSyncService.instance.submissionsForExam(exam.id),
  ];

  /// Tugas, UTS, dan UAS yang sudah dikumpulkan tetapi belum dinilai asisten.
  int ungradedCount(String courseId) =>
      PraktikumSyncService.instance.allSubmissions
          .where((s) => s.courseId == courseId && s.gradedScore == null)
          .length +
      _examSubmissions(courseId).where((s) => !s.isGraded).length;

  /// Alasan nilai belum boleh divalidasi, atau null bila sudah boleh.
  String? validationProblem(String courseId) {
    if (validationFor(courseId).isRevisionRequested) {
      return 'Revisi masih berjalan. Tunggu asisten mengajukan ulang nilai '
          'sebelum validasi.';
    }
    final prak = PraktikumSyncService.instance;
    final weights = weightsFor(courseId);
    final graded =
        prak.gradedCountForCourse(courseId) > 0 ||
        (weights.kuis > 0 &&
            prak.allQuizAttempts.any((q) => q.courseId == courseId)) ||
        _examSubmissions(courseId).any((s) => s.isGraded);
    if (!graded) return 'Belum ada nilai yang bisa divalidasi di praktikum ini.';
    return null;
  }

  Future<void> validateCourse({
    String courseId = 'pemob',
    required String validatedBy,
  }) async {
    final now = DateTime.now();
    final client = SupabaseService.instance.client;
    if (client != null) {
      // Status dan nilai bisa berubah sejak halaman dibuka.
      await Future.wait([
        refreshFromBackend(),
        PraktikumSyncService.instance.refreshFromBackend(),
        ExamSyncService.instance.refreshFromBackend(),
      ]);
    }
    final problem = validationProblem(courseId);
    if (problem != null) throw StateError(problem);
    if (client != null) {
      try {
        await client.from('grade_validations').upsert(
          {
            'course_id': courseId,
            'status': 'validated',
            'validated_by': validatedBy,
            'updated_at': now.toUtc().toIso8601String(),
          },
          onConflict: 'course_id',
        );
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] validateCourse error: $e');
        throw StateError(
            'Validasi gagal disimpan. Periksa koneksi lalu coba lagi.');
      }
    }

    _validations[courseId] = GradeValidationRecord(
      courseId: courseId,
      status: 'validated',
      validatedBy: validatedBy,
      updatedAt: now,
    );
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(courseId);
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'circle_check',
      title: 'Nilai Akhir Tervalidasi Dosen',
      body:
          'Nilai akhir ${course.name} (${course.kelas}) telah disahkan oleh $validatedBy',
      targetKey: 'evaluasi',
      courseId: courseId,
      important: true,
    );
    NotificationSyncService.instance.push(
      role: 'praktikan',
      icon: 'trophy',
      title: 'Nilai Akhir Praktikum Tervalidasi',
      body:
          'Nilai akhir Praktikum ${course.name} sudah disahkan dosen',
      targetKey: 'detailNilai',
      courseId: courseId,
      important: true,
    );
  }

  Future<void> requestRevision({
    String courseId = 'pemob',
    required String part,
    required String note,
    required List<String> assistants,
    required String requestedBy,
  }) async {
    final now = DateTime.now();
    // Simpan perubahan ke database
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('grade_validations').upsert(
          {
            'course_id': courseId,
            'status': 'revision_requested',
            'revision_part': part,
            'revision_note': note,
            'validated_by': requestedBy,
            'updated_at': now.toUtc().toIso8601String(),
          },
          onConflict: 'course_id',
        );
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] requestRevision error: $e');
        throw StateError(
            'Permintaan revisi gagal dikirim. Periksa koneksi lalu coba lagi.');
      }
    }

    _validations[courseId] = GradeValidationRecord(
      courseId: courseId,
      status: 'revision_requested',
      revisionPart: part,
      revisionNote: note,
      validatedBy: requestedBy,
      updatedAt: now,
    );
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(courseId);
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'pencil',
      title: 'Revisi $part Diminta Dosen',
      body: '${course.name} (${assistants.join(', ')}): $note',
      targetKey: 'evaluasi',
      courseId: courseId,
      important: true,
    );
  }

  Future<void> submitGradeAppeal({
    required String courseId,
    required int modul,
    required String userIdentifier,
    required String userName,
    required List<String> components,
    required String reason,
    String? attachmentName,
    int currentScore = 70,
    int proposedScore = 85,
  }) async {
    final now = DateTime.now();
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('grade_appeals').insert({
          'course_id': courseId,
          'modul': modul,
          'user_identifier': userIdentifier,
          'user_name': userName,
          'components_json': components,
          'reason': reason,
          'attachment_name': attachmentName,
          'current_score': currentScore,
          'proposed_score': proposedScore,
          'status': 'pending',
          'created_at': now.toUtc().toIso8601String(),
        });
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] submitGradeAppeal error: $e');
        throw StateError(
            'Sanggahan gagal dikirim. Periksa koneksi lalu coba lagi.');
      }
    }

    final rec = GradeAppealRecord(
      id: 'local-appeal-${now.millisecondsSinceEpoch}',
      courseId: courseId,
      modul: modul,
      userIdentifier: userIdentifier,
      userName: userName,
      components: components,
      reason: reason,
      attachmentName: attachmentName,
      currentScore: currentScore,
      proposedScore: proposedScore,
      status: 'pending',
      createdAt: now,
    );
    // Perbarui sanggahan lama jika praktikan mengirim ulang untuk modul sama
    _appeals.removeWhere((a) =>
        a.courseId == courseId &&
        a.modul == modul &&
        a.userIdentifier == userIdentifier);
    _appeals.insert(0, rec);
    notifyListeners();

    final course = PraktikumSyncService.instance.courseById(courseId);
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'chat_bubble',
      title: 'Sanggahan Nilai Modul $modul',
      body:
          '$userName ($userIdentifier) menyanggah ${components.join(', ')} • ${course.name}',
      targetKey: 'evaluasi',
      important: true,
    );
    NotificationSyncService.instance.push(
      role: 'dosen',
      icon: 'clipboard',
      title: 'Sanggahan Nilai Praktikan',
      body: '$userName menyanggah nilai Modul $modul Praktikum ${course.name}',
      targetKey: 'validasi',
    );
  }

  Future<AssistantFollowUpRecord> sendAssistantFollowUp({
    required String studentNim,
    required String studentName,
    required String assistantName,
    required String followUpType,
    required String message,
  }) async {
    final now = DateTime.now();
    // Simpan ke server lebih dulu agar tidak ada "sukses palsu".
    final client = SupabaseService.instance.client;
    if (client != null) {
      try {
        await client.from('assistant_followups').insert({
          'student_nim': studentNim,
          'student_name': studentName,
          'assistant_name': assistantName,
          'followup_type': followUpType,
          'message': message,
          'status': 'pending',
          'created_at': now.toUtc().toIso8601String(),
        });
        _backendAvailable = true;
      } catch (e) {
        debugPrint('[NilaiSync] sendAssistantFollowUp error: $e');
        throw StateError(
            'Tindak lanjut gagal dikirim. Periksa koneksi lalu coba lagi.');
      }
    }
    final rec = AssistantFollowUpRecord(
      id: 'local-fu-${now.millisecondsSinceEpoch}',
      studentNim: studentNim,
      studentName: studentName,
      assistantName: assistantName,
      followUpType: followUpType,
      message: message,
      createdAt: now,
    );
    _followUps.insert(0, rec);
    notifyListeners();

    final isAttendance = followUpType.toLowerCase().contains('hadir');
    NotificationSyncService.instance.push(
      role: 'aslab',
      icon: 'chat_bubble',
      title: 'Tindak Lanjut Dosen: $followUpType',
      body: 'Untuk $studentName ($studentNim) • ke $assistantName: $message',
      targetKey: isAttendance ? 'detailPresensi' : 'evaluasi',
      important: true,
    );
    NotificationSyncService.instance.push(
      role: 'praktikan',
      targetUser: studentNim,
      icon: 'chat_bubble',
      title: 'Arahan Dosen: $followUpType',
      body: 'Koordinasi dengan $assistantName: $message',
      targetKey: isAttendance ? 'detailAbsensi' : 'detailNilai',
      important: true,
    );

    return rec;
  }
}
