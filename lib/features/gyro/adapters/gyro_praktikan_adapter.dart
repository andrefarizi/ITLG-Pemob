// Kemampuan Gyro untuk peran Praktikan.
import 'package:flutter/widgets.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/services/lab_desk_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../auth/auth_controller.dart';
import '../../praktikan/praktikan_nav.dart';
import '../../praktikan/praktikan_store.dart';
import '../agent/gyro_common.dart';
import '../agent/gyro_drafts.dart';
import '../agent/gyro_handoff.dart';
import '../agent/gyro_host.dart';
import '../agent/gyro_types.dart';
import '../brain/gyro_entities.dart';
import '../brain/gyro_match.dart';
import '../brain/gyro_text.dart';

class GyroPraktikanAdapter extends GyroRoleAdapter {
  final PraktikanNav nav;
  GyroPraktikanAdapter(this.nav);

  @override
  String get role => 'praktikan';

  BuildContext get _c => nav.rootContext();
  String get _uid => AuthController.instance.userIdentifier;
  PraktikumSyncService get _prak => PraktikumSyncService.instance;
  PresensiSyncService get _presensi => PresensiSyncService.instance;
  LabDeskSyncService get _desk => LabDeskSyncService.instance;

  @override
  List<GyroCourseRef> get courses => [
    for (final c in _prak.courses) GyroCourseRef(c.id, c.name),
  ];

  @override
  List<String> get starterSuggestions => const [
    'Jadwal hari ini',
    'Deadline tugas',
    'Nilai saya',
    'Aku mau absen',
    'Berapa meja kosong?',
  ];

  @override
  String get capabilitySummary =>
      'cek jadwal, deadline tugas, nilai, dan rekap kehadiran; membuka presensi, pindai QR, '
      'kuis, materi, pengumpulan tugas, pengajuan izin, sanggahan nilai, ujian; '
      'memilih meja dan melaporkan kerusakan';

  @override
  void openTab(int tab) => nav.goTab(tab);

  @override
  Future<void> openNotifications() => nav.notifikasi(_c);

  @override
  Future<void> openChangePassword() => nav.ubahKataSandi(_c);

  // ---------------------------------------------------------------------------

  PrakCourse? _course(GyroEntities e, {bool fallbackToActive = true}) {
    final list = _prak.courses;
    if (e.courseId != null) {
      for (final c in list) {
        if (c.id == e.courseId) return c;
      }
    }
    if (fallbackToActive && _presensi.activeSession.isActive) {
      for (final c in list) {
        if (c.id == _presensi.activeSession.courseId) return c;
      }
    }
    if (list.length == 1) return list.first;
    return null;
  }

  /// Pertemuan yang dimaksud: disebut langsung, sesi aktif, atau pertemuan
  /// terbaru yang sudah berjalan.
  PrakMeeting? _meeting(PrakCourse course, GyroEntities e) {
    final ms = [...course.meetings]
      ..sort((a, b) => a.number.compareTo(b.number));
    if (ms.isEmpty) return null;
    if (e.meeting != null) {
      for (final m in ms) {
        if (m.number == e.meeting) return m;
      }
    }
    final s = _presensi.activeSession;
    if (s.isActive && s.courseId == course.id) {
      for (final m in ms) {
        if (m.number == s.meetingNumber) return m;
      }
    }
    PrakMeeting? latest;
    for (final m in ms) {
      if (m.status != PrakAttend.upcoming) latest = m;
    }
    return latest ?? ms.first;
  }

  /// Praktikum yang dijadwalkan pada [dayIndex] (0 = Senin).
  PrakCourse? _courseOnDay(int dayIndex) {
    final ids = <String>{
      for (final s in JadwalSyncService.instance.schedulesForDay(dayIndex))
        s.courseId,
    };
    for (final c in _prak.courses) {
      if (ids.contains(c.id)) return c;
    }
    return null;
  }

  /// Pertemuan berikutnya yang belum berjalan (untuk izin ke depan).
  PrakMeeting? _nextMeeting(PrakCourse course) {
    final ms = [...course.meetings]
      ..sort((a, b) => a.number.compareTo(b.number));
    if (ms.isEmpty) return null;
    var lastHeld = 0;
    for (final m in ms) {
      final held =
          m.status != PrakAttend.upcoming ||
          _presensi.recordsForMeeting(course.id, m.number).isNotEmpty;
      if (held && m.number > lastHeld) lastHeld = m.number;
    }
    return ms.firstWhere((m) => m.number > lastHeld, orElse: () => ms.last);
  }

  static String _capFirst(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  GyroReply _askCourse(String what) {
    final names = _prak.courses.map((c) => c.name).toList();
    return GyroReply(
      'Untuk $what, praktikum yang mana? ${names.isEmpty ? '' : 'Pilihannya: ${names.join(', ')}.'}',
      suggestions: [for (final n in names.take(4)) '$what $n'],
    );
  }

  // --- Pencarian spesifik (judul tugas/materi/kuis/modul) -------------------

  /// Pertemuan yang judul tugas/materi/kuis/modulnya disebut di ucapan,
  /// dibatasi praktikum yang disebut (bila ada).
  GyroMatchResult<(PrakCourse, PrakMeeting)> _findMeeting(
    GyroRequest r,
    List<String> Function(PrakMeeting m) titles,
  ) {
    final e = r.e;
    return GyroMatch.find<(PrakCourse, PrakMeeting)>(
      r.text,
      [
        for (final c in _prak.courses)
          if (e.courseId == null || c.id == e.courseId)
            for (final m in c.meetings)
              if (e.meeting == null || m.number == e.meeting) (c, m),
      ],
      (x) => titles(x.$2),
      ignore: e.courseName,
    );
  }

  static List<String> _taskTitles(PrakMeeting m) =>
      m.tugasTitle.trim().isEmpty ? const [] : [m.tugasTitle, m.module];

  /// Tugas dianggap selesai bila sudah dikumpulkan, sudah punya nilai, atau
  /// data pertemuannya sendiri menandai "Sudah dinilai/dikumpulkan" (sama
  /// dengan yang ditampilkan halaman Detail Pertemuan).
  bool _submitted(PrakCourse c, PrakMeeting m) {
    if (_prak.submissionFor(c.id, m.number, _uid)?.isSubmitted ?? false) {
      return true;
    }
    if (RegExp(
      r'sudah (dinilai|dikumpul)',
      caseSensitive: false,
    ).hasMatch(m.tugasDeadline)) {
      return true;
    }
    return _prak
        .effectiveGradesForCourse(c, _uid)
        .any((g) => g.modul == m.number && g.score != null);
  }

  /// Tugas yang belum dikumpulkan (urut praktikum lalu pertemuan).
  List<(PrakCourse, PrakMeeting)> _pendingTasks(GyroEntities e) => [
    for (final c in _prak.courses)
      if (e.courseId == null || c.id == e.courseId)
        for (final m in ([
          ...c.meetings,
        ]..sort((a, b) => a.number.compareTo(b.number))))
          if (m.tugasTitle.trim().isNotEmpty &&
              (e.meeting == null || m.number == e.meeting) &&
              !_submitted(c, m))
            (c, m),
  ];

  /// Nilai modul yang judulnya disebut ("nilai modul state management").
  (PrakCourse, PrakGrade)? _findGrade(
    GyroRequest r, {
    required bool gradedOnly,
  }) {
    final e = r.e;
    return GyroMatch.find<(PrakCourse, PrakGrade)>(
      r.text,
      [
        for (final c in _prak.courses)
          if (e.courseId == null || c.id == e.courseId)
            for (final g in _prak.effectiveGradesForCourse(c, _uid))
              if (!gradedOnly || g.score != null) (c, g),
      ],
      (x) => [x.$2.title],
      ignore: e.courseName,
    ).best?.item;
  }

  String _deadlineOf(PrakCourse c, PrakMeeting m) =>
      m.tugasDeadline.isNotEmpty ? m.tugasDeadline : c.tugasDeadline;

  GyroInfoRow _taskRow(PrakCourse c, PrakMeeting m) => GyroInfoRow(
    icon: 'clipboard',
    title: m.tugasTitle,
    subtitle: '${c.name} • Pertemuan ${m.number}',
    trailing: _deadlineOf(c, m),
  );

  /// Buka halaman Kumpulkan Tugas untuk tugas tertentu.
  GyroReply _openTask(PrakCourse c, PrakMeeting m, {bool auto = true}) {
    final done = _submitted(c, m);
    final dl = _deadlineOf(c, m);
    return GyroReply(
      done
          ? 'Tugas "${m.tugasTitle}" (${c.name} pertemuan ${m.number}) sudah kamu kumpulkan. '
                'Aku buka supaya bisa kamu lihat atau perbarui.'
          : 'Ketemu: tugas "${m.tugasTitle}" di ${c.name} pertemuan ${m.number}'
                '${dl.isNotEmpty ? ', deadline $dl' : ''}. Aku buka pengumpulannya, '
                'pilih berkasnya lalu tekan Kumpulkan ya.',
      navigate: () => nav.editTugas(_c, course: c, meeting: m),
      navigateLabel: 'Kumpulkan Tugas',
      autoNavigate: auto,
    );
  }

  /// Beberapa tugas cocok/menunggu: tampilkan dan minta pengguna memilih.
  GyroReply _pickTask(
    String lead,
    List<(PrakCourse, PrakMeeting)> list, {
    String verb = 'Kumpulkan tugas',
  }) => GyroReply(
    lead,
    cards: [
      GyroCard(
        title: 'Pilih Tugas',
        rows: [for (final (c, m) in list.take(6)) _taskRow(c, m)],
      ),
    ],
    suggestions: [
      for (final (c, m) in list.take(4)) '$verb ${m.tugasTitle} ${c.name}',
    ],
    emote: 'confused',
  );

  /// Ucapan berisi kata kerja "cari/buka/kumpulkan" → langsung buka halaman.
  static bool _wantsOpen(String text) => RegExp(
    r'\b(cari|carikan|buka|bukakan|kumpul\w*|ngumpul\w*|kerjakan|upload|unggah|submit|lihat|liat|tampilkan)\b',
  ).hasMatch(text.toLowerCase());

  /// Sesi presensi yang sedang dibuka asisten.
  GyroReply _presensiNow({bool open = false}) {
    final s = _presensi.activeSession;
    if (!s.isActive) {
      return const GyroReply(
        'Belum ada sesi presensi yang dibuka asisten. Aku kabari kalau sudah dibuka ya.',
        suggestions: ['Jadwal hari ini'],
      );
    }
    final c = _prak.courseById(s.courseId);
    final rec = _presensi.recordFor(s.courseId, s.meetingNumber, _uid);
    if (rec != null && rec.status == PrakAttend.hadir) {
      return GyroReply(
        'Kamu sudah tercatat hadir di ${c.name} pertemuan ${s.meetingNumber}. 👍',
        speech:
            'Kamu sudah tercatat hadir di ${c.name} pertemuan ${s.meetingNumber}.',
        navigate: () => nav.presensi(_c),
        navigateLabel: 'Lihat Presensi',
        autoNavigate: open,
      );
    }
    return GyroReply(
      'Sesi presensi ${c.name} pertemuan ${s.meetingNumber} sedang dibuka di ${s.labName}. Aku buka presensinya.',
      navigate: () => nav.presensi(_c),
      navigateLabel: 'Buka Presensi',
      autoNavigate: true,
    );
  }

  String _deskLab() {
    final s = _presensi.activeSession;
    return s.labName.isNotEmpty ? s.labName : LabDeskSyncService.defaultLab;
  }

  @override
  Future<GyroReply?> handle(GyroRequest r) async {
    final e = r.e;
    switch (r.intent) {
      case 'p_jadwal':
        final reply = GyroCommon.schedule(e);
        return GyroReply(
          reply.text,
          cards: reply.cards,
          suggestions: reply.suggestions,
          navigate: () async => nav.goTab(PrakTab.beranda),
          navigateLabel: 'Lihat di Beranda',
        );

      case 'p_daftar_praktikum':
        final list = _prak.courses;
        return GyroReply(
          list.isEmpty
              ? 'Kamu belum terdaftar di praktikum mana pun.'
              : 'Kamu mengikuti ${list.length} praktikum.',
          cards: [
            if (list.isNotEmpty)
              GyroCard(
                title: 'Praktikum Saya',
                rows: [
                  for (final c in list)
                    GyroInfoRow(
                      icon: 'book_open',
                      title: c.name,
                      subtitle: '${c.kelas} • ${c.jadwalDaftar}',
                      trailing: c.room,
                    ),
                ],
              ),
          ],
          navigate: () async => nav.goTab(PrakTab.praktikum),
          navigateLabel: 'Buka Praktikum',
        );

      case 'p_buka_praktikum':
        if (e.meeting == null) {
          // "buka pertemuan state management" → pertemuan yang judulnya disebut
          final pq = _findMeeting(
            r,
            (m) => [m.module, m.materiTitle, m.tugasTitle, m.kuisTitle],
          ).best?.item;
          if (pq != null) {
            final (pc, pm) = pq;
            return GyroReply(
              'Membuka ${pc.name} pertemuan ${pm.number}: ${pm.module}.',
              navigate: () => nav.detailPertemuan(_c, pc, pm),
              navigateLabel: 'Buka Pertemuan',
              autoNavigate: true,
            );
          }
        }
        final c = _course(e, fallbackToActive: false);
        if (c == null) return _askCourse('buka praktikum');
        if (e.meeting != null) {
          final m = _meeting(c, e);
          if (m != null) {
            return GyroReply(
              'Membuka ${c.name} pertemuan ${m.number}.',
              navigate: () => nav.detailPertemuan(_c, c, m),
              navigateLabel: 'Buka Pertemuan',
              autoNavigate: true,
            );
          }
        }
        return GyroReply(
          'Membuka praktikum ${c.name}.',
          navigate: () => nav.detailPraktikum(_c, c),
          navigateLabel: 'Buka ${c.name}',
          autoNavigate: true,
        );

      case 'p_deadline':
        // "cari tugas implementasi state manajemen yang belum dikumpulkan"
        final found = _findMeeting(r, _taskTitles);
        if (found.best != null) {
          final (c, m) = found.best!.item;
          if (_wantsOpen(r.text)) return _openTask(c, m);
          final done = _submitted(c, m);
          final dl = _deadlineOf(c, m);
          return GyroReply(
            done
                ? 'Tugas "${m.tugasTitle}" (${c.name} pertemuan ${m.number}) sudah kamu kumpulkan. 👍'
                : 'Tugas "${m.tugasTitle}" (${c.name} pertemuan ${m.number}) belum dikumpulkan'
                      '${dl.isNotEmpty ? ', deadline $dl' : ''}.',
            speech: done ? 'Tugas ${m.tugasTitle} sudah kamu kumpulkan.' : null,
            cards: [
              GyroCard(title: 'Tugas', rows: [_taskRow(c, m)]),
            ],
            navigate: () => nav.editTugas(_c, course: c, meeting: m),
            navigateLabel: done ? 'Lihat Pengumpulan' : 'Kumpulkan Tugas',
          );
        }
        if (found.isAmbiguous) {
          return _pickTask(
            'Ada ${found.ambiguous.length} tugas yang judulnya mirip. Yang mana?',
            [for (final h in found.ambiguous) h.item],
          );
        }
        final pending = _pendingTasks(e);
        if (pending.isEmpty) {
          return const GyroReply(
            'Mantap, tidak ada tugas yang belum dikumpulkan! 🎉',
            speech: 'Mantap, tidak ada tugas yang belum dikumpulkan!',
            happy: true,
          );
        }
        final (c0, m0) = pending.first;
        return GyroReply(
          pending.length == 1
              ? 'Ada 1 tugas belum dikumpulkan: ${m0.tugasTitle} (${c0.name}), ${_deadlineOf(c0, m0)}.'
              : 'Ada ${pending.length} tugas belum dikumpulkan. Yang pertama: ${m0.tugasTitle} (${c0.name}), ${_deadlineOf(c0, m0)}.',
          cards: [
            GyroCard(
              title: 'Tugas Belum Dikumpulkan',
              rows: [for (final (c, m) in pending.take(6)) _taskRow(c, m)],
            ),
          ],
          suggestions: [
            for (final (c, m) in pending.take(3))
              'Kumpulkan tugas ${m.tugasTitle} ${c.name}',
          ],
        );

      case 'p_kumpul_tugas':
        // 1) Judul tugas disebut → buka tugas itu persis.
        final found = _findMeeting(r, _taskTitles);
        if (found.best != null) {
          final (c, m) = found.best!.item;
          return _openTask(c, m);
        }
        if (found.isAmbiguous) {
          return _pickTask(
            'Ada ${found.ambiguous.length} tugas yang judulnya mirip. Mau kumpulkan yang mana?',
            [for (final h in found.ambiguous) h.item],
          );
        }
        // 2) Pertemuan disebut → buka pertemuan itu.
        if (e.meeting != null) {
          final c = _course(e);
          if (c == null) return _askCourse('kumpulkan tugas');
          final m = _meeting(c, e);
          if (m != null) return _openTask(c, m);
        }
        // 3) Tanpa judul: pilih dari tugas yang belum dikumpulkan.
        final pending = _pendingTasks(e);
        final s = _presensi.activeSession;
        final now = [
          // praktikum yang sedang berlangsung / dijadwalkan hari yang disebut
          for (final x in pending)
            if ((s.isActive &&
                    x.$1.id == s.courseId &&
                    x.$2.number == s.meetingNumber) ||
                (!s.isActive &&
                    e.dayIndex != null &&
                    _courseOnDay(e.dayIndex!)?.id == x.$1.id))
              x,
        ];
        if (now.length == 1) return _openTask(now.first.$1, now.first.$2);
        if (pending.length == 1) {
          return _openTask(pending.first.$1, pending.first.$2);
        }
        if (pending.isEmpty) {
          return GyroReply(
            e.courseName != null
                ? 'Semua tugas ${e.courseName} sudah kamu kumpulkan. 🎉 '
                      'Sebut judul tugasnya kalau mau memperbarui.'
                : 'Semua tugas sudah kamu kumpulkan. 🎉 Sebut judul tugasnya kalau mau memperbarui.',
            speech: 'Semua tugas sudah kamu kumpulkan.',
            happy: true,
          );
        }
        return _pickTask(
          'Ada ${pending.length} tugas yang belum dikumpulkan. Mau kumpulkan yang mana? '
          'Sebut judulnya, misalnya "kumpulkan tugas ${pending.first.$2.tugasTitle}".',
          now.length > 1 ? now : pending,
        );

      case 'p_kuis':
        // "kerjakan kuis state management" → kuis berjudul itu.
        final kq = _findMeeting(
          r,
          (m) =>
              m.kuisTitle.trim().isEmpty ? const [] : [m.kuisTitle, m.module],
        ).best?.item;
        final c = kq?.$1 ?? _course(e);
        if (c == null) return _askCourse('kerjakan kuis');
        final m = kq?.$2 ?? _meeting(c, e);
        final done = m == null
            ? null
            : _prak.quizAttemptFor(c.id, m.number, _uid);
        if (done != null) {
          return GyroReply(
            'Kuis ${c.name} pertemuan ${m!.number} sudah kamu kerjakan. Aku buka hasilnya.',
            navigate: () => nav.hasilKuis(_c, course: c, meeting: m),
            navigateLabel: 'Lihat Hasil Kuis',
            autoNavigate: true,
          );
        }
        // "ada kuis ga?" / "kuisnya kapan?" = bertanya, bukan menyuruh mulai:
        // kuis punya timer, jadi jangan dibuka otomatis.
        final ask =
            r.text.trim().endsWith('?') ||
            gyroNormalize(r.text)
                .split(' ')
                .any(
                  const {
                    'ada',
                    'kapan',
                    'apakah',
                    'berapa',
                    'bagaimana',
                    'tidak',
                  }.contains,
                );
        if (ask) {
          final title = m?.kuisTitle ?? '';
          if (m == null || title.isEmpty) {
            return GyroReply(
              'Belum ada kuis untuk ${c.name}${m != null ? ' pertemuan ${m.number}' : ''}.',
              suggestions: const ['Deadline tugas', 'Jadwal hari ini'],
            );
          }
          return GyroReply(
            'Ada kuis ${c.name} pertemuan ${m.number}: "$title". Kuis memakai timer, '
            'tekan Mulai Kuis kalau sudah siap ya.',
            navigate: () => nav.kuis(_c, course: c, meeting: m),
            navigateLabel: 'Mulai Kuis',
          );
        }
        return GyroReply(
          'Membuka kuis ${c.name}${m != null ? ' pertemuan ${m.number}' : ''}. Semangat!',
          navigate: () => nav.kuis(_c, course: c, meeting: m),
          navigateLabel: 'Mulai Kuis',
          autoNavigate: true,
        );

      case 'p_materi':
        // "buka materi widget dan layout" → pertemuan dengan materi itu.
        final mq = _findMeeting(r, (m) => [m.materiTitle, m.module]).best?.item;
        final c = mq?.$1 ?? _course(e);
        if (c == null) return _askCourse('buka materi');
        final m = mq?.$2 ?? _meeting(c, e);
        return GyroReply(
          'Membuka materi ${c.name}${m != null ? ' pertemuan ${m.number}' : ''}.',
          navigate: () => nav.detailMateri(_c, course: c, meeting: m),
          navigateLabel: 'Buka Materi',
          autoNavigate: true,
        );

      case 'p_presensi':
        return _presensiNow(open: _wantsOpen(r.text));

      case 'p_scan_qr':
        return GyroReply(
          'Membuka pemindai QR presensi.',
          navigate: () => nav.scanQr(_c),
          navigateLabel: 'Pindai QR',
          autoNavigate: true,
        );

      case 'p_rekap_hadir':
        // "lihat absen yang sedang terbuka" / "apakah ada absen hari ini" =
        // sesi presensi yang sedang dibuka, bukan rekap kehadiran.
        final t = gyroNormalize(r.text);
        final sesiCue = RegExp(
          r'\b(terbuka|dibuka|aktif|berlangsung|berjalan|lagi buka)\b'
          r'|\bada(kah)? (sesi )?(absen|absensi|presensi)\b'
          r'|\b(absen|absensi|presensi) (di |untuk )?(hari ini|sekarang)\b',
        ).hasMatch(t);
        final rekapCue = RegExp(
          r'\b(rekap|riwayat|berapa|persen|persentase|jumlah)\b',
        ).hasMatch(t);
        final bukanRekap = RegExp(
          r'\bbukan (mau |ingin |pengen |minta )?(lihat |liat |buka )?(ke )?rekap',
        ).hasMatch(t);
        if (sesiCue && (!rekapCue || bukanRekap)) {
          return _presensiNow(open: _wantsOpen(r.text));
        }
        final list = e.courseId != null
            ? [_prak.courseById(e.courseId!)]
            : _prak.courses;
        if (list.isEmpty) return const GyroReply('Belum ada data kehadiran.');
        final rows = <GyroInfoRow>[];
        for (final c in list) {
          final s = _presensi.summaryForCourse(c, _uid);
          rows.add(
            GyroInfoRow(
              icon: 'circle_check',
              title: c.name,
              subtitle: 'Hadir ${s.hadir} • Izin ${s.izin} • Alpa ${s.alpa}',
              trailing: s.doneMeetings > 0
                  ? '${(s.hadir * 100 / s.doneMeetings).round()}%'
                  : '-',
            ),
          );
        }
        final c0 = list.first;
        final s0 = _presensi.summaryForCourse(c0, _uid);
        return GyroReply(
          list.length == 1
              ? 'Di ${c0.name} kamu hadir ${s0.hadir} kali, izin ${s0.izin}, alpa ${s0.alpa}.'
              : 'Ini rekap kehadiranmu di ${list.length} praktikum.',
          cards: [GyroCard(title: 'Rekap Kehadiran', rows: rows)],
          navigate: () async {
            if (list.length == 1) {
              await nav.detailAbsensi(_c, c0);
            } else {
              nav.goTab(PrakTab.absensi);
            }
          },
          navigateLabel: 'Buka Absensi',
        );

      case 'p_izin':
        // "izin besok/Selasa" → praktikum yang terjadwal di hari itu,
        // bukan sesi yang kebetulan sedang aktif.
        final byDay = e.courseId == null && e.dayIndex != null
            ? _courseOnDay(e.dayIndex!)
            : null;
        if (e.courseId == null &&
            e.dayIndex != null &&
            byDay == null &&
            e.dayLabel != 'hari ini') {
          return GyroReply(
            '${_capFirst(e.dayLabel ?? 'Hari itu')} kamu tidak punya jadwal praktikum, '
            'jadi tidak perlu izin.',
            suggestions: const ['Jadwal minggu ini'],
          );
        }
        final c = byDay ?? _course(e);
        if (c == null) return _askCourse('ajukan izin');
        final m = byDay != null && e.meeting == null
            ? _nextMeeting(c)
            : _meeting(c, e);
        if (m == null)
          return GyroReply('Aku belum menemukan pertemuan di ${c.name}.');
        final sick = e.leaveType == 'sakit';
        final alasan = GyroDrafts.leaveReason(
          r.text,
          sick: sick,
          course: c.name,
          meeting: m.number,
        );
        GyroHandoff.instance.put(GyroHandoff.praktikanIzin, {
          'jenis': sick ? 0 : 1,
          'alasan': alasan,
        });
        return GyroReply(
          'Aku buka form izin ${c.name} pertemuan ${m.number} dan sudah aku isi jenis serta alasannya. '
          '${sick ? 'Jangan lupa lampirkan surat keterangan sakit, ' : ''}cek lagi lalu tekan Kirim ya.',
          navigate: () => nav.ajukanIzin(_c, c, m),
          navigateLabel: 'Ajukan Izin',
          autoNavigate: true,
          trace: GyroTrace(
            kind: 'isi',
            title: 'Gyro mengisi form Ajukan Izin',
            subtitle: '${c.name} • Pertemuan ${m.number}',
            changes: [
              GyroChange('Jenis', sick ? 'Sakit' : 'Izin'),
              GyroChange('Alasan', alasan),
              if (sick)
                const GyroChange('Lampiran', 'Belum ada — unggah surat sakit'),
            ],
          ),
        );

      case 'p_nilai':
        // "nilai modul state management berapa" → nilai modul itu saja.
        final gq = _findGrade(r, gradedOnly: false);
        if (gq != null) {
          final (gc, g) = gq;
          return GyroReply(
            g.score == null
                ? 'Nilai "${g.title}" (${gc.name} modul ${g.modul}) masih menunggu penilaian asisten.'
                : 'Nilai "${g.title}" (${gc.name} modul ${g.modul}) kamu ${g.score}.',
            navigate: () => nav.detailNilai(_c, gc),
            navigateLabel: 'Buka Nilai',
          );
        }
        final list = e.courseId != null
            ? [_prak.courseById(e.courseId!)]
            : _prak.courses;
        if (list.isEmpty)
          return const GyroReply('Belum ada nilai yang bisa aku tampilkan.');
        final rows = [
          for (final c in list)
            GyroInfoRow(
              icon: 'trophy',
              title: c.name,
              subtitle: c.kelas,
              trailing: _prak.effectiveAverageForCourse(c, _uid),
            ),
        ];
        final c0 = list.first;
        final avg0 = _prak.effectiveAverageForCourse(c0, _uid);
        String text;
        if (list.length == 1) {
          final graded = _prak
              .effectiveGradesForCourse(c0, _uid)
              .where((g) => g.score != null)
              .toList();
          final m = e.meeting;
          PrakGrade? target;
          if (m != null) {
            for (final g in graded) {
              if (g.modul == m) target = g;
            }
          }
          text = target != null
              ? 'Nilai ${c0.name} modul ${target.modul} kamu ${target.score}.'
              : 'Rata-rata nilai ${c0.name} kamu $avg0 dari ${graded.length} modul yang sudah dinilai.';
        } else {
          text = 'Ini rata-rata nilaimu di ${list.length} praktikum.';
        }
        return GyroReply(
          text,
          cards: [GyroCard(title: 'Nilai', rows: rows)],
          navigate: () async {
            if (list.length == 1) {
              await nav.detailNilai(_c, c0);
            } else {
              nav.goTab(PrakTab.nilai);
            }
          },
          navigateLabel: 'Buka Nilai',
        );

      case 'p_sanggah':
        final sq = _findGrade(r, gradedOnly: true);
        final c = sq?.$1 ?? _course(e);
        if (c == null) return _askCourse('sanggah nilai');
        final graded = _prak
            .effectiveGradesForCourse(c, _uid)
            .where((g) => g.score != null)
            .toList();
        PrakGrade? g = sq?.$2;
        if (g == null) {
          for (final x in graded) {
            if (e.meeting == null || x.modul == e.meeting) g = x;
          }
        }
        if (g == null) {
          return GyroReply(
            'Belum ada nilai ${c.name} yang bisa disanggah. Aku buka detail nilainya.',
            navigate: () => nav.detailNilai(_c, c),
            navigateLabel: 'Buka Nilai',
            autoNavigate: true,
          );
        }
        final grade = g;
        return GyroReply(
          'Aku buka form sanggahan nilai ${c.name} modul ${grade.modul} (nilai ${grade.score}). Tulis alasanmu dengan jelas ya.',
          navigate: () => nav.sanggah(_c, c, grade),
          navigateLabel: 'Ajukan Sanggahan',
          autoNavigate: true,
        );

      case 'p_pilih_meja':
        final lab = _deskLab();
        final map = _desk.deskStatusMap(labName: lab);
        final mine = _desk.bookedDeskForUser(_uid, labName: lab);
        if (mine != null) {
          return GyroReply(
            'Kamu sudah memakai Meja ${mine.toString().padLeft(2, '0')} di $lab. Mau pindah? Aku buka denahnya.',
            navigate: () => nav.pilihMeja(_c),
            navigateLabel: 'Buka Denah Meja',
          );
        }
        final book = _bookDesk(r, lab, map);
        if (book != null) return book;
        if (e.desk != null) {
          final st = map[e.desk!];
          final label = 'Meja ${e.desk.toString().padLeft(2, '0')}';
          final status = st == null
              ? 'tidak ada di $lab'
              : st == PrakDesk.available
              ? 'masih kosong'
              : st == PrakDesk.taken
              ? 'sedang dipakai'
              : 'sedang rusak';
          return GyroReply(
            '$label $status. Aku buka denahnya supaya kamu bisa pilih.',
            navigate: () => nav.pilihMeja(_c),
            navigateLabel: 'Pilih Meja',
            autoNavigate: true,
          );
        }
        return GyroReply(
          'Membuka denah meja $lab.',
          navigate: () => nav.pilihMeja(_c),
          navigateLabel: 'Pilih Meja',
          autoNavigate: true,
        );

      case 'p_meja_saya':
        final lab = _deskLab();
        final mine = _desk.bookedDeskForUser(_uid, labName: lab);
        if (mine == null) {
          final book = _bookDesk(r, lab, _desk.deskStatusMap(labName: lab));
          if (book != null) return book;
          if (e.desk != null) {
            return GyroReply(
              'Meja ${e.desk} tidak bisa dipakai sekarang. Aku buka denah meja supaya kamu bisa pilih yang kosong.',
              navigate: () => nav.pilihMeja(_c),
              navigateLabel: 'Buka Denah Meja',
              autoNavigate: true,
            );
          }
          return const GyroReply(
            'Kamu belum memakai meja. Mau pilih meja sekarang?',
            suggestions: ['Pilih meja', 'Berapa meja kosong?'],
          );
        }
        final release = RegExp(
          r'\b(akhiri|lepas|selesai|kosongkan|berhenti|sudahi)\b',
        ).hasMatch(r.text.toLowerCase());
        if (release) {
          final label = 'Meja ${mine.toString().padLeft(2, '0')}';
          return GyroReply(
            'Akhiri pemakaian $label? Meja akan dikosongkan untuk praktikan lain. Pastikan berkasmu sudah tersimpan.',
            pending: GyroPendingAction(
              title: 'Akhiri pemakaian $label',
              detail: '$lab • PC-${mine.toString().padLeft(2, '0')}',
              confirmLabel: 'Ya, Akhiri',
              run: () async {
                await _desk.releaseDesk(
                  labName: lab,
                  deskNumber: mine,
                  userKey: _uid,
                );
                nav.store.bookedDesk = null;
                return GyroReply(
                  'Pemakaian $label sudah diakhiri dan mejanya dikosongkan.',
                  navigate: () async => nav.goTab(PrakTab.beranda),
                  navigateLabel: 'Ke Beranda',
                  autoNavigate: true,
                  trace: GyroTrace(
                    kind: 'ubah',
                    title: 'Gyro mengakhiri pemakaian $label',
                    subtitle: lab,
                    changes: [
                      GyroChange(
                        'Status meja',
                        'Kosong',
                        before: 'Dipakai kamu',
                      ),
                    ],
                  ),
                );
              },
            ),
          );
        }
        return GyroReply(
          'Kamu memakai Meja ${mine.toString().padLeft(2, '0')} • PC-${mine.toString().padLeft(2, '0')} di $lab.',
          navigate: () => nav.mejaKamu(_c),
          navigateLabel: 'Detail Meja',
        );

      case 'p_meja_kosong':
        final lab = _deskLab();
        final map = _desk.deskStatusMap(labName: lab);
        final free =
            map.entries
                .where((x) => x.value == PrakDesk.available)
                .map((x) => x.key)
                .toList()
              ..sort();
        final taken = map.values.where((v) => v == PrakDesk.taken).length;
        final broken = map.values.where((v) => v == PrakDesk.broken).length;
        if (e.desk != null) {
          final st = map[e.desk!];
          return GyroReply(
            'Meja ${e.desk.toString().padLeft(2, '0')} ${st == PrakDesk.available
                ? 'masih kosong'
                : st == PrakDesk.taken
                ? 'sedang dipakai'
                : st == PrakDesk.broken
                ? 'sedang rusak'
                : 'tidak ada'}. '
            'Total ${free.length} meja kosong di $lab.',
            navigate: () => nav.pilihMeja(_c),
            navigateLabel: 'Pilih Meja',
          );
        }
        return GyroReply(
          free.isEmpty
              ? 'Semua meja di $lab sedang terisi.'
              : '${free.length} meja kosong di $lab, misalnya Meja ${free.take(3).map((n) => n.toString().padLeft(2, '0')).join(', ')}.',
          cards: [
            GyroCard(
              title: lab,
              rows: [
                GyroInfoRow(
                  icon: 'desktop_device',
                  title: 'Kosong',
                  trailing: '${free.length}',
                ),
                GyroInfoRow(
                  icon: 'person',
                  title: 'Sedang Dipakai',
                  trailing: '$taken',
                ),
                GyroInfoRow(
                  icon: 'triangle_alert',
                  title: 'Rusak',
                  trailing: '$broken',
                ),
              ],
            ),
          ],
          navigate: () => nav.pilihMeja(_c),
          navigateLabel: 'Pilih Meja',
        );

      case 'p_lapor_rusak':
        const kategori = [
          'PC / Monitor',
          'Keyboard & Mouse',
          'Jaringan',
          'Software',
        ];
        final kat = GyroDrafts.damageCategory(r.text);
        // Saat memakai meja di sesi aktif, form hanya melaporkan meja itu
        // (aturan form Laporan Kerusakan). Jangan menjanjikan meja lain.
        final sesi = _presensi.activeSession;
        final booked = sesi.isActive
            ? _desk.bookedDeskForUser(_uid, labName: sesi.labName)
            : null;
        if (booked != null && e.desk != null && e.desk != booked) {
          return GyroReply(
            'Kamu sedang memakai Meja $booked di ${sesi.labName}, jadi form '
            'Laporan Kerusakan hanya bisa melaporkan Meja $booked. Kalau yang '
            'rusak Meja ${e.desk}, sampaikan ke asisten yang bertugas ya.',
            navigate: () => nav.laporkanKerusakan(_c),
            navigateLabel: 'Laporkan Meja $booked',
          );
        }
        final deskNo = booked ?? e.desk;
        final labName = booked != null ? sesi.labName : e.labName;
        final desc = GyroDrafts.damageDescription(r.text, desk: deskNo);
        final labIdx = booked == null && e.labNumber != null
            ? e.labNumber! - 1
            : null;
        GyroHandoff.instance.put(GyroHandoff.praktikanKerusakan, {
          'kat': kat,
          'deskripsi': desc,
          if (deskNo != null) 'meja': deskNo,
          if (labIdx != null) 'lab': labIdx,
        });
        return GyroReply(
          'Aku buka form Laporan Kerusakan dan sudah aku isi kategori "${kategori[kat]}"'
          '${deskNo != null ? ', Meja $deskNo${labName != null ? ' di $labName' : ''}' : ''}'
          ' beserta deskripsinya.'
          '${deskNo == null ? ' Isi lab dan nomor mejanya dulu, ' : ' '}'
          'Tambahkan foto kalau ada, lalu kirim ya.',
          navigate: () => nav.laporkanKerusakan(_c),
          navigateLabel: 'Laporkan Kerusakan',
          autoNavigate: true,
          trace: GyroTrace(
            kind: 'isi',
            title: 'Gyro mengisi form Laporan Kerusakan',
            changes: [
              GyroChange('Jenis kendala', kategori[kat]),
              if (labName != null) GyroChange('Lab', labName),
              if (deskNo != null) GyroChange('Meja', 'Meja $deskNo'),
              GyroChange('Deskripsi', desc),
            ],
          ),
        );

      case 'p_status_laporan':
        final reports = _desk.reportsForPraktikan(reporterId: _uid);
        if (reports.isEmpty)
          return const GyroReply(
            'Kamu belum pernah membuat laporan kerusakan.',
          );
        String status(int s) =>
            const ['Baru', 'Ditangani', 'Selesai'][s < 0 ? 0 : (s > 2 ? 2 : s)];
        final r0 = reports.first;
        return GyroReply(
          'Laporan terakhirmu "${r0.title}" berstatus ${status(r0.status)}.',
          cards: [
            GyroCard(
              title: 'Laporan Kerusakan Saya',
              rows: [
                for (final x in reports.take(5))
                  GyroInfoRow(
                    icon: x.icon,
                    title: x.title,
                    subtitle:
                        '${x.ticketCode ?? ''}${x.ticketCode != null ? ' • ' : ''}${x.meta}',
                    trailing: status(x.status),
                  ),
              ],
            ),
          ],
        );

      case 'p_pengumuman':
        final reply = GyroCommon.announcements(courseId: e.courseId);
        return GyroReply(
          reply.text,
          cards: reply.cards,
          navigate: () => nav.pengumuman(_c),
          navigateLabel: 'Buka Pengumuman',
        );

      case 'p_nilai_asisten':
        final c = _course(e);
        if (c == null) return _askCourse('nilai asisten');
        return GyroReply(
          'Membuka penilaian asisten ${c.name}. Penilaianmu bersifat anonim.',
          navigate: () => nav.penilaianAsisten(_c, c),
          navigateLabel: 'Nilai Asisten',
          autoNavigate: true,
        );

      case 'p_ujian':
        final list = e.courseId != null
            ? [_prak.courseById(e.courseId!)]
            : _prak.courses;
        final rows = <GyroInfoRow>[];
        PrakCourse? openCourse;
        PraktikumExamRecord? openExam;
        for (final c in list) {
          for (final x in ExamSyncService.instance.examsForCourse(c.id)) {
            rows.add(
              GyroInfoRow(
                icon: 'clipboard',
                title: '${x.kind.shortLabel} ${c.name}',
                subtitle: '${x.type.label} • ${x.scheduleSummary}',
                trailing: x.isOpenNow
                    ? 'Dibuka'
                    : x.isUpcoming
                    ? 'Segera'
                    : 'Ditutup',
              ),
            );
            if (x.isOpenNow && openExam == null) {
              openExam = x;
              openCourse = c;
            }
          }
        }
        if (rows.isEmpty)
          return const GyroReply('Belum ada jadwal ujian praktikum.');
        final oc = openCourse;
        final oe = openExam;
        if (oc != null && oe != null) {
          return GyroReply(
            '${oe.kind.shortLabel} ${oc.name} sedang dibuka sekarang. Aku buka ujiannya?',
            cards: [GyroCard(title: 'Ujian Praktikum', rows: rows)],
            navigate: () => nav.bukaUjian(_c, course: oc, exam: oe),
            navigateLabel: 'Buka Ujian',
          );
        }
        return GyroReply(
          'Ada ${rows.length} ujian terjadwal, belum ada yang dibuka sekarang.',
          cards: [GyroCard(title: 'Ujian Praktikum', rows: rows)],
        );
    }
    return null;
  }

  /// "pakai meja 12" → konfirmasi lalu pesan meja.
  GyroReply? _bookDesk(GyroRequest r, String lab, Map<int, PrakDesk> map) {
    final e = r.e;
    final wantsBook = RegExp(
      r'\b(pakai|ambil|duduk|pesan|booking|book|pilih|mau|tempati)\b',
    ).hasMatch(r.text.toLowerCase());
    if (e.desk != null && wantsBook && map[e.desk!] == PrakDesk.available) {
      final desk = e.desk!;
      final label = 'Meja ${desk.toString().padLeft(2, '0')}';
      return GyroReply(
        '$label di $lab masih kosong. Pakai $label untuk kamu?',
        pending: GyroPendingAction(
          title: 'Pakai $label',
          detail: '$lab • PC-${desk.toString().padLeft(2, '0')}',
          confirmLabel: 'Ya, Pakai',
          run: () async {
            final res = await _desk.bookDesk(
              labName: lab,
              deskNumber: desk,
              userKey: _uid,
              userName: AuthController.instance.userName,
            );
            if (!res.success) {
              return GyroReply(
                'Gagal memakai $label: ${res.errorMessage ?? 'meja sudah terisi'}.',
                navigate: () => nav.pilihMeja(_c),
                navigateLabel: 'Pilih Meja Lain',
              );
            }
            nav.store.bookedDesk = desk;
            return GyroReply(
              'Beres! $label sekarang tercatat atas namamu.',
              happy: true,
              navigate: () => nav.mejaKamu(_c),
              navigateLabel: 'Lihat Meja Kamu',
              autoNavigate: true,
              trace: GyroTrace(
                kind: 'ubah',
                title: 'Gyro memakaikan $label untukmu',
                subtitle: lab,
                changes: [
                  GyroChange('Status meja', 'Dipakai kamu', before: 'Kosong'),
                  GyroChange(
                    'Meja kosong',
                    '${_desk.deskStatusMap(labName: lab).values.where((v) => v == PrakDesk.available).length}',
                    before:
                        '${map.values.where((v) => v == PrakDesk.available).length}',
                  ),
                ],
              ),
            );
          },
        ),
      );
    }
    return null;
  }
}
