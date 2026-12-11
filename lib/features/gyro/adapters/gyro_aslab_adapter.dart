// Kemampuan Gyro untuk peran Asisten Lab.
import 'package:flutter/widgets.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/services/shift_sync_service.dart';
import '../../aslab/aslab_nav.dart';
import '../../aslab/aslab_store.dart';
import '../../aslab/pages/aslab_pindai_qr_laboran_page.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/praktikan_store.dart';
import '../agent/gyro_common.dart';
import '../agent/gyro_drafts.dart';
import '../agent/gyro_handoff.dart';
import '../agent/gyro_host.dart';
import '../agent/gyro_types.dart';
import '../brain/gyro_entities.dart';
import '../brain/gyro_match.dart';

class GyroAslabAdapter extends GyroRoleAdapter {
  final AslabNav nav;
  final BuildContext Function() rootContext;
  GyroAslabAdapter({required this.nav, required this.rootContext});

  @override
  String get role => 'aslab';

  BuildContext get _c => rootContext();
  PraktikumSyncService get _prak => PraktikumSyncService.instance;
  PresensiSyncService get _presensi => PresensiSyncService.instance;
  ShiftSyncService get _shift => ShiftSyncService.instance;

  List<AslabCourse> get _courses => _prak.aslabCourses;

  @override
  List<GyroCourseRef> get courses => [
    for (final c in _courses) GyroCourseRef(c.id, c.name),
  ];

  @override
  List<String> get starterSuggestions => const [
    'Jadwal mengajar hari ini',
    'Ada izin yang menunggu?',
    'Tugas yang belum dinilai',
    'Buka sesi presensi',
    'Presensi mengajar',
  ];

  @override
  String get capabilitySummary =>
      'cek jadwal mengajar, permintaan tukar jadwal, izin praktikan, tugas yang belum dinilai, '
      'sanggahan nilai dan sesi presensi; membuka sesi presensi, presensi mengajar (pindai QR Laboran), '
      'penilaian, hasil kuis, pengumuman, materi, ujian, serta laporan kendala lab';

  @override
  void openTab(int tab) => nav.goTab(tab);

  @override
  Future<void> openNotifications() => nav.notifikasi(_c);

  @override
  Future<void> openChangePassword() => nav.ubahKataSandi(_c);

  AslabCourse? _course(GyroEntities e) {
    if (e.courseId != null) {
      for (final c in _courses) {
        if (c.id == e.courseId) return c;
      }
    }
    final s = _presensi.activeSession;
    if (s.isActive) {
      for (final c in _courses) {
        if (c.id == s.courseId) return c;
      }
    }
    if (_courses.length == 1) return _courses.first;
    return null;
  }

  int _meetingFor(AslabCourse c, GyroEntities e) {
    if (e.meeting != null) return e.meeting!;
    final s = _presensi.activeSession;
    if (s.isActive && s.courseId == c.id) return s.meetingNumber;
    var latest = 1;
    for (final m in c.meetings) {
      if (m.number > latest) latest = m.number;
    }
    return latest;
  }

  /// Pertemuan yang judulnya (modul/tugas/kuis) disebut di ucapan, misalnya
  /// "nilai tugas state management" → kelas & pertemuan dengan tugas itu.
  (AslabCourse, AslabMeeting)? _byTitle(GyroRequest r, {int? kind}) {
    final e = r.e;
    return GyroMatch.find<(AslabCourse, AslabMeeting)>(
      r.text,
      [
        for (final c in _courses)
          if (e.courseId == null || c.id == e.courseId)
            for (final m in c.meetings)
              if (e.meeting == null || m.number == e.meeting) (c, m),
      ],
      (x) => [
        x.$2.title,
        for (final it in x.$2.items)
          if (kind == null || it.kind == kind) it.title,
      ],
      ignore: e.courseName,
    ).best?.item;
  }

  GyroReply _askCourse(String what) {
    final names = _courses.map((c) => c.name).toList();
    return GyroReply(
      'Untuk $what, kelas praktikum yang mana? ${names.isEmpty ? '' : 'Pilihannya: ${names.join(', ')}.'}',
      suggestions: [for (final n in names.take(4)) '$what $n'],
    );
  }

  @override
  Future<GyroReply?> handle(GyroRequest r) async {
    final e = r.e;
    switch (r.intent) {
      case 'a_jadwal_mengajar':
        final me = AuthController.instance.userName;
        final day = e.dayIndex ?? GyroCommon.todayIndex();
        final label =
            e.dayLabel ?? GyroCommon.dayNames[day.clamp(0, 6).toInt()];
        final mine = _shift.allShifts.where((s) => s.asistenName == me).toList()
          ..sort((a, b) => a.dayIndex.compareTo(b.dayIndex));
        final rows = [
          for (final s
              in (e.weekScope ? mine : mine.where((s) => s.dayIndex == day)))
            GyroInfoRow(
              icon: 'calendar',
              title: s.courseName,
              subtitle: '${s.dayLabel} • ${s.timeRange}',
              trailing: s.room,
            ),
        ];
        if (rows.isEmpty) {
          return GyroReply(
            e.weekScope
                ? 'Minggu ini kamu tidak punya jadwal mengajar.'
                : '$label kamu tidak ada jadwal mengajar.',
            navigate: () => nav.shiftJaga(_c),
            navigateLabel: 'Buka Jadwal Mengajar',
            suggestions: const ['Jadwal mengajar minggu ini'],
          );
        }
        final f = rows.first;
        return GyroReply(
          e.weekScope
              ? 'Minggu ini kamu mengajar ${rows.length} kali.'
              : '$label kamu mengajar ${f.title}, ${f.subtitle!.split('•').last.trim()} di ${f.trailing}.',
          cards: [GyroCard(title: 'Jadwal Mengajar', rows: rows)],
          navigate: () => nav.shiftJaga(_c),
          navigateLabel: 'Buka Jadwal Mengajar',
        );

      case 'a_tukar_jadwal':
        return GyroReply(
          'Aku buka form Tukar Jadwal. Pilih jadwalmu dan asisten pengganti ya.',
          navigate: () => nav.ajukanTukarShift(_c),
          navigateLabel: 'Tukar Jadwal',
          autoNavigate: true,
        );

      case 'a_riwayat_tukar':
        final pending = _shift.pendingIncomingSwaps;
        return GyroReply(
          pending.isEmpty
              ? 'Tidak ada permintaan tukar jadwal yang menunggu keputusanmu.'
              : 'Ada ${pending.length} permintaan tukar jadwal menunggu, dari ${pending.first.requesterName}.',
          cards: [
            if (pending.isNotEmpty)
              GyroCard(
                title: 'Menunggu Keputusan',
                rows: [
                  for (final s in pending.take(4))
                    GyroInfoRow(
                      icon: 'arrow_right_left',
                      title: s.requesterName,
                      subtitle: s.metaNote,
                    ),
                ],
              ),
          ],
          navigate: () => nav.riwayatTukarShift(_c),
          navigateLabel: 'Buka Riwayat Tukar',
        );

      case 'a_presensi_mengajar':
        return GyroReply(
          'Membuka pemindai QR Laboran untuk presensi mengajar.',
          navigate: () =>
              labPush(_c, AslabPindaiQrLaboranPage(onLogoTap: nav.home)),
          navigateLabel: 'Pindai QR Laboran',
          autoNavigate: true,
        );

      case 'a_persetujuan_izin':
        final waiting = _presensi.leaves.where((l) => l.status == 0).toList();
        final decision = _leaveDecision(r);
        if (decision != null) return decision;
        return GyroReply(
          waiting.isEmpty
              ? 'Tidak ada pengajuan izin yang menunggu.'
              : 'Ada ${waiting.length} izin menunggu persetujuan, yang terbaru dari ${waiting.first.userName}.',
          cards: [
            if (waiting.isNotEmpty)
              GyroCard(
                title: 'Izin Menunggu',
                rows: [
                  for (final l in waiting.take(5))
                    GyroInfoRow(
                      icon: 'envelope',
                      title: l.userName,
                      subtitle: '${l.leaveType} • ${l.pertemuanLabel}',
                    ),
                ],
              ),
          ],
          navigate: () => nav.persetujuanIzin(_c),
          navigateLabel: 'Buka Persetujuan Izin',
          autoNavigate:
              waiting.isNotEmpty && r.text.toLowerCase().contains('buka'),
        );

      case 'a_buat_sesi':
        final active = _presensi.activeSession;
        // Sesi aktif hanya menghalangi bila untuk mata kuliah yang sama (atau
        // mata kuliahnya tidak disebut). Sesi mata kuliah lain tidak
        // menghalangi: halaman Buat Sesi juga tidak.
        final asked = e.courseId;
        if (active.isActive && (asked == null || asked == active.courseId)) {
          final s = active;
          return GyroReply(
            'Masih ada sesi presensi aktif (${_prak.courseById(s.courseId).name} pertemuan ${s.meetingNumber}). Aku buka sesinya ya.',
            navigate: () => nav.sesiAktif(_c),
            navigateLabel: 'Lihat Sesi Aktif',
            autoNavigate: true,
          );
        }
        final c = _course(e);
        if (c == null) return _askCourse('buka sesi presensi');
        final m = e.meeting;
        final other = active.isActive
            ? ' Sesi ${_prak.courseById(active.courseId).name} pertemuan ${active.meetingNumber} masih terbuka, tutup lewat Sesi Aktif kalau sudah selesai.'
            : '';
        return GyroReply(
          'Aku siapkan sesi presensi ${c.name}${m != null ? ' pertemuan $m' : ''}. Cek pengaturannya lalu tekan Mulai ya.$other',
          navigate: () => nav.buatSesi(_c, courseId: c.id, meetingNumber: m),
          navigateLabel: 'Buat Sesi',
          autoNavigate: true,
        );

      case 'a_sesi_aktif':
        final s = _presensi.activeSession;
        if (!s.isActive) {
          return const GyroReply(
            'Belum ada sesi presensi yang aktif.',
            suggestions: ['Buka sesi presensi'],
          );
        }
        final recs = _presensi.recordsForMeeting(s.courseId, s.meetingNumber);
        final hadir = recs.where((x) => x.status == PrakAttend.hadir).length;
        return GyroReply(
          'Sesi ${_prak.courseById(s.courseId).name} pertemuan ${s.meetingNumber} aktif di ${s.labName}. $hadir praktikan sudah hadir.',
          navigate: () => nav.sesiAktif(_c),
          navigateLabel: 'Lihat Sesi Aktif',
        );

      case 'a_akhiri_sesi':
        final s = _presensi.activeSession;
        if (!s.isActive)
          return const GyroReply('Tidak ada sesi presensi yang sedang aktif.');
        final name = _prak.courseById(s.courseId).name;
        return GyroReply(
          'Akhiri sesi presensi $name pertemuan ${s.meetingNumber}? Praktikan tidak bisa presensi lagi dan meja yang masih dipakai dikosongkan.',
          pending: GyroPendingAction(
            title: 'Akhiri sesi presensi',
            detail: '$name • Pertemuan ${s.meetingNumber} • ${s.labName}',
            confirmLabel: 'Akhiri Sesi',
            run: () async {
              try {
                await _presensi.endActiveSession();
              } on StateError catch (err) {
                return GyroReply('Sesi belum bisa diakhiri: ${err.message}');
              }
              return GyroReply(
                'Sesi presensi $name sudah diakhiri.',
                happy: true,
                navigate: () async => nav.goTab(AslabTab.absensi),
                navigateLabel: 'Buka Absensi',
              );
            },
          ),
        );

      case 'a_evaluasi_tugas':
        final tq = _byTitle(r, kind: 1);
        if (tq != null) {
          final (tc, tm) = tq;
          final waiting = _prak
              .submissionsForCourse(tc.id, tm.number)
              .where((x) => x.isSubmitted && x.status != 'graded')
              .length;
          return GyroReply(
            'Membuka penilaian tugas ${tc.name} pertemuan ${tm.number} (${tm.title}). '
            '${waiting == 0 ? 'Semua yang masuk sudah dinilai.' : '$waiting tugas belum dinilai.'}',
            navigate: () => nav.evaluasiTugas(
              _c,
              courseId: tc.id,
              meetingNumber: tm.number,
            ),
            navigateLabel: 'Buka Penilaian Tugas',
            autoNavigate: true,
          );
        }
        final target = e.courseId != null
            ? _courses.where((c) => c.id == e.courseId).toList()
            : _courses;
        final rows = <GyroInfoRow>[];
        AslabCourse? firstCourse;
        int? firstMeeting;
        for (final c in target) {
          for (final m in c.meetings) {
            if (e.meeting != null && m.number != e.meeting) continue;
            final waiting = _prak
                .submissionsForCourse(c.id, m.number)
                .where((x) => x.isSubmitted && x.status != 'graded')
                .length;
            if (waiting == 0) continue;
            firstCourse ??= c;
            firstMeeting ??= m.number;
            rows.add(
              GyroInfoRow(
                icon: 'clipboard',
                title: c.name,
                subtitle: 'Pertemuan ${m.number}',
                trailing: '$waiting belum dinilai',
              ),
            );
          }
        }
        final fc = firstCourse ?? _course(e);
        if (fc == null) return _askCourse('nilai tugas');
        final fm = firstMeeting ?? _meetingFor(fc, e);
        return GyroReply(
          rows.isEmpty
              ? 'Semua tugas yang masuk sudah kamu nilai. 👍'
              : 'Ada ${rows.length} pertemuan dengan tugas yang belum dinilai. Aku mulai dari ${fc.name} pertemuan $fm.',
          speech: rows.isEmpty
              ? 'Semua tugas yang masuk sudah kamu nilai.'
              : null,
          cards: [
            if (rows.isNotEmpty)
              GyroCard(
                title: 'Tugas Belum Dinilai',
                rows: rows.take(6).toList(),
              ),
          ],
          navigate: () =>
              nav.evaluasiTugas(_c, courseId: fc.id, meetingNumber: fm),
          navigateLabel: 'Buka Penilaian Tugas',
        );

      case 'a_hasil_kuis':
        final kq = _byTitle(r, kind: 2);
        final c = kq?.$1 ?? _course(e);
        if (c == null) return _askCourse('lihat hasil kuis');
        final m = kq?.$2.number ?? _meetingFor(c, e);
        return GyroReply(
          'Membuka hasil kuis ${c.name} pertemuan $m.',
          navigate: () => nav.hasilKuis(_c, courseId: c.id, meetingNumber: m),
          navigateLabel: 'Hasil Kuis',
          autoNavigate: true,
        );

      case 'a_buat_pengumuman':
        const kategori = ['Perubahan Jadwal', 'Umum', 'Penting'];
        final d = GyroDrafts.announcement(r.text);
        GyroHandoff.instance.put(GyroHandoff.aslabPengumuman, {
          'kat': d.kategori,
          'judul': d.judul,
          if (d.isi.isNotEmpty) 'isi': d.isi,
        });
        return GyroReply(
          d.isi.isEmpty
              ? 'Aku buka form pengumuman dan sudah aku isi kategori "${kategori[d.kategori]}" serta judulnya. Tinggal tulis isinya ya.'
              : 'Aku buka form pengumuman dan sudah aku isi kategori, judul, dan isinya dari ucapanmu. '
                    '${d.kategori == 0 ? 'Pilih jadwal tujuan dan jadwal barunya, ' : ''}cek lagi lalu kirim ya.',
          navigate: () => nav.buatPengumuman(_c),
          navigateLabel: 'Buat Pengumuman',
          autoNavigate: true,
          trace: GyroTrace(
            kind: 'isi',
            title: 'Gyro mengisi form Buat Pengumuman',
            changes: [
              GyroChange('Kategori', kategori[d.kategori]),
              GyroChange('Judul', d.judul),
              if (d.isi.isNotEmpty) GyroChange('Isi', d.isi),
            ],
          ),
        );

      case 'a_lapor_kendala':
        const kategori = ['PC', 'Proyektor', 'AC', 'Jaringan', 'Software'];
        final kat = GyroDrafts.labIssueCategory(r.text);
        final detail = GyroDrafts.core(r.text);
        final desc = detail.split(' ').where((w) => w.isNotEmpty).length >= 2
            ? '${detail[0].toUpperCase()}${detail.substring(1)}.'
            : '';
        GyroHandoff.instance.put(GyroHandoff.aslabKendala, {
          'kat': kat,
          if (e.labNumber != null) 'lab': e.labNumber! - 1,
          if (e.desk != null) 'pc': 'PC-${e.desk.toString().padLeft(2, '0')}',
          if (desc.isNotEmpty) 'deskripsi': desc,
        });
        return GyroReply(
          'Aku buka form Lapor Kendala dan sudah aku isi kategori "${kategori[kat]}"'
          '${e.labName != null ? ' di ${e.labName}' : ''}. Cek lagi lalu kirim ke Laboran ya.',
          navigate: () => nav.laporKendala(_c),
          navigateLabel: 'Lapor Kendala',
          autoNavigate: true,
          trace: GyroTrace(
            kind: 'isi',
            title: 'Gyro mengisi form Lapor Kendala',
            changes: [
              GyroChange('Kategori', kategori[kat]),
              if (e.labName != null) GyroChange('Lab', e.labName!),
              if (e.desk != null)
                GyroChange(
                  'Perangkat',
                  'PC-${e.desk.toString().padLeft(2, '0')}',
                ),
              if (desc.isNotEmpty) GyroChange('Deskripsi', desc),
            ],
          ),
        );

      case 'a_praktikum_saya':
        final c = e.courseId != null ? _course(e) : null;
        if (c != null) {
          return GyroReply(
            'Membuka praktikum ${c.name}.',
            navigate: () => nav.detailPraktikum(_c, c),
            navigateLabel: 'Buka ${c.name}',
            autoNavigate: true,
          );
        }
        return GyroReply(
          'Kamu mengajar ${_courses.length} kelas praktikum.',
          cards: [
            GyroCard(
              title: 'Praktikum Saya',
              rows: [
                for (final x in _courses)
                  GyroInfoRow(
                    icon: 'book_open',
                    title: x.name,
                    subtitle: '${x.kelas} • ${x.jadwal}',
                    trailing: x.room,
                  ),
              ],
            ),
          ],
          navigate: () async => nav.goTab(AslabTab.praktikum),
          navigateLabel: 'Buka Praktikum Saya',
        );

      case 'a_tambah_materi':
        final mq = _byTitle(r);
        final c = mq?.$1 ?? _course(e);
        if (c == null) return _askCourse('tambah materi');
        final t = r.text.toLowerCase();
        final kind = t.contains('kuis') || t.contains('soal')
            ? 2
            : (t.contains('tugas') ? 1 : 0);
        const kindName = ['modul', 'tugas', 'kuis'];
        return GyroReply(
          'Membuka form tambah ${kindName[kind]} untuk ${c.name}${(e.meeting ?? mq?.$2.number) != null ? ' pertemuan ${e.meeting ?? mq?.$2.number}' : ''}.',
          navigate: () => nav.tambahMateri(
            _c,
            kind: kind,
            courseId: c.id,
            meetingNumber: e.meeting ?? mq?.$2.number,
          ),
          navigateLabel: 'Tambah ${kindName[kind]}',
          autoNavigate: true,
        );

      case 'a_sanggahan':
        var total = 0;
        final rows = <GyroInfoRow>[];
        for (final c in _courses) {
          final list = NilaiSyncService.instance.pendingAppealsForCourse(c.id);
          total += list.length;
          if (list.isNotEmpty) {
            rows.add(
              GyroInfoRow(
                icon: 'triangle_alert',
                title: c.name,
                trailing: '${list.length} sanggahan',
              ),
            );
          }
        }
        return GyroReply(
          total == 0
              ? 'Tidak ada sanggahan nilai yang menunggu.'
              : 'Ada $total sanggahan nilai yang perlu kamu tinjau.',
          cards: [
            if (rows.isNotEmpty)
              GyroCard(title: 'Sanggahan Menunggu', rows: rows),
          ],
          navigate: () async => nav.goTab(AslabTab.penilaian),
          navigateLabel: 'Buka Penilaian',
        );

      case 'a_ujian':
        final c = _course(e);
        if (c == null) return _askCourse('ujian');
        final t = r.text.toLowerCase();
        final exams = ExamSyncService.instance.examsForCourse(c.id);
        final wantsResult =
            t.contains('hasil') || t.contains('koreksi') || t.contains('nilai');
        if (wantsResult && exams.isNotEmpty) {
          final x = exams.first;
          return GyroReply(
            'Membuka hasil ${x.kind.shortLabel} ${c.name}.',
            navigate: () => nav.hasilUjian(_c, exam: x),
            navigateLabel: 'Hasil Ujian',
            autoNavigate: true,
          );
        }
        final kind = t.contains('uas') ? ExamKind.uas : ExamKind.uts;
        return GyroReply(
          'Membuka form ${kind.shortLabel} ${c.name}.',
          navigate: () => nav.buatUjian(_c, courseId: c.id, initialKind: kind),
          navigateLabel: 'Buat ${kind.shortLabel}',
          autoNavigate: true,
        );
    }
    return null;
  }

  /// "setujui izin Budi" / "tolak izinnya Sari" / "acc semua izin".
  GyroReply? _leaveDecision(GyroRequest r) {
    final t = ' ${r.text.toLowerCase()} ';
    final reject = RegExp(
      r'\b(tolak|tolakin|ditolak|jangan (di)?setujui)\b',
    ).hasMatch(t);
    final approve =
        !reject &&
        RegExp(
          r'\b(setujui|setujuin|disetujui|terima|acc|approve|izinkan|ijinkan|oke kan)\b',
        ).hasMatch(t);
    if (!reject && !approve) return null;
    final waiting = _presensi.leaves.where((l) => l.status == 0).toList();
    if (waiting.isEmpty) {
      return const GyroReply(
        'Tidak ada pengajuan izin yang menunggu keputusan.',
      );
    }
    final all = RegExp(r'\b(semua|semuanya|seluruh)\b').hasMatch(t);
    final words = t
        .split(RegExp(r'[^a-z]+'))
        .where((w) => w.length >= 3)
        .toSet();
    List<LeaveRequestRecord> picked;
    if (all) {
      picked = waiting;
    } else {
      picked = [
        for (final l in waiting)
          if (l.userName
              .toLowerCase()
              .split(RegExp(r'\s+'))
              .any((n) => n.length >= 3 && words.contains(n)))
            l,
      ];
      if (picked.isEmpty && waiting.length == 1) picked = waiting;
    }
    if (picked.isEmpty) {
      return GyroReply(
        'Izin siapa yang mau ${approve ? 'disetujui' : 'ditolak'}? Yang menunggu: '
        '${waiting.take(5).map((l) => l.userName).join(', ')}.',
        suggestions: [
          for (final l in waiting.take(3))
            '${approve ? 'Setujui' : 'Tolak'} izin ${l.userName.split(' ').first}',
        ],
        navigate: () => nav.persetujuanIzin(_c),
        navigateLabel: 'Buka Persetujuan Izin',
      );
    }
    final verb = approve ? 'Setujui' : 'Tolak';
    final result = approve ? 'Disetujui' : 'Ditolak';
    final names = picked.map((l) => l.userName).join(', ');
    return GyroReply(
      '$verb izin $names? (${picked.length} pengajuan)',
      cards: [
        GyroCard(
          title: 'Akan $result',
          rows: [
            for (final l in picked.take(6))
              GyroInfoRow(
                icon: 'envelope',
                title: l.userName,
                subtitle: '${l.leaveType} • ${l.pertemuanLabel}',
              ),
          ],
        ),
      ],
      pending: GyroPendingAction(
        title: '$verb ${picked.length} izin',
        detail: names,
        confirmLabel: 'Ya, $verb',
        run: () async {
          final done = <LeaveRequestRecord>[];
          for (final l in picked) {
            try {
              await _presensi.decideLeaveRequest(
                leave: l,
                approve: approve,
                decidedBy: AuthController.instance.userName,
              );
              done.add(l);
            } catch (_) {}
          }
          final failed = picked.length - done.length;
          return GyroReply(
            failed == 0
                ? 'Selesai! ${done.length} izin sudah ${result.toLowerCase()}.'
                : '${done.length} izin berhasil, $failed gagal diproses. Coba cek lagi koneksinya.',
            happy: failed == 0,
            navigate: () => nav.persetujuanIzin(_c),
            navigateLabel: 'Lihat Persetujuan Izin',
            autoNavigate: true,
            trace: GyroTrace(
              kind: 'ubah',
              title:
                  'Gyro ${approve ? 'menyetujui' : 'menolak'} ${done.length} izin',
              changes: [
                for (final l in done)
                  GyroChange(
                    '${l.userName} • ${l.pertemuanLabel}',
                    result,
                    before: 'Menunggu',
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
