import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/file_download_service.dart';
import 'package:itlg_mobile/core/services/jadwal_sync_service.dart';
import 'package:itlg_mobile/core/services/praktikum_sync_service.dart';
import 'package:itlg_mobile/core/services/shift_sync_service.dart';
import 'package:itlg_mobile/features/auth/auth_controller.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_drafts.dart';
import 'package:itlg_mobile/features/laboran/laboran_store.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_store.dart';
import 'package:itlg_mobile/features/praktikan/widgets/praktikan_timed_attempt.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Perubahan jadwal', () {
    final sync = JadwalSyncService.instance;
    String jadwal() {
      final s = sync.schedules.firstWhere((s) => s.id == 'sched-ml');
      return '${s.dayShort} ${s.startTime} ${s.room}';
    }

    // Jumat minggu depan, supaya tanggalnya belum lewat.
    final now = DateTime.now();
    final jumat = now.add(Duration(days: 12 - now.weekday));
    const bulan = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', //
      'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des',
    ];
    final tanggal = 'Jum, ${jumat.day} ${bulan[jumat.month - 1]} ${jumat.year}';

    Future<RoomBookingRecord> ajukan() async {
      await sync.requestScheduleChange(
        scheduleId: 'sched-ml',
        title: 'Pindah sesi',
        body: 'Lab dipakai seminar',
        author: 'Rizky Harahap',
        dateLabel: tanggal,
        startTime: '08:00',
        endTime: '09:40',
        room: 'Lab Jaringan 3',
      );
      return sync.roomRequests.first;
    }

    test('baru berlaku setelah laboran menyetujui', () async {
      final awal = jadwal();
      final jumlah = sync.announcements.length;

      final ditolak = await ajukan();
      expect(jadwal(), awal);
      await sync.decideRoomRequest(
          requestId: ditolak.id, status: RoomStatus.ditolak);
      expect(jadwal(), awal);
      expect(sync.announcements.length, jumlah);

      final disetujui = await ajukan();
      expect(
        await sync.decideRoomRequest(
            requestId: disetujui.id, status: RoomStatus.disetujui),
        isNull,
      );
      expect(jadwal(), 'Jum 08:00 Lab Jaringan 3');
      // Jadwal mengajar asisten untuk sesi yang sama ikut pindah.
      final mengajar = ShiftSyncService.instance.allShifts
          .where((s) => s.courseName.contains('Machine Learning'))
          .map((s) => '${s.dayIndex} ${s.timeRange}')
          .toList()
        ..sort();
      expect(mengajar, ['3 15:00–16:40 WIB', '4 08:00–09:40 WIB']);
      expect(sync.announcements.length, jumlah + 1);
    });
  });

  test('pengumuman libur tidak memindah jadwal', () {
    final d = GyroDrafts.announcement(
        'buat pengumuman besok praktikum pemrograman mobile libur');
    expect(d.kategori, isNot(0));
  });

  group('Tukar shift', () {
    ShiftRecord shift(String id, String a, String b) => ShiftRecord(
          id: id,
          dayIndex: 0,
          dayLabel: 'Sen',
          shiftLabel: 'C1',
          courseName: 'X',
          timeRange: '08:00–09:40 WIB',
          room: 'Lab',
          asistenName: a,
          asistenInitials: 'A',
          partnerName: b,
        );
    String? cek(ShiftRecord from, ShiftRecord to) => ShiftSyncService.swapProblem(
        from: from, to: to, requester: 'Abbil', target: 'Andi');

    test('hanya antara pemilik kedua jadwal', () {
      expect(cek(shift('1', 'Abbil', 'Sinta'), shift('2', 'Andi', 'Feri')),
          isNull);
      expect(cek(shift('1', 'Abbil', 'Sinta'), shift('2', 'Feri', 'Sinta')),
          isNotNull);
      expect(cek(shift('1', 'Abbil', 'Andi'), shift('2', 'Andi', 'Feri')),
          contains('sudah bertugas'));
    });

    test('presensi minggu lalu tidak terbawa', () {
      final senin = DateTime.utc(2026, 12, 14, 2); // 09:00 WIB
      bool berlaku(int tgl) => ShiftRecord.isAttendanceCurrent(
          DateTime(2026, 12, tgl),
          now: senin);
      expect(berlaku(14), isTrue);
      expect(berlaku(11), isFalse);
      expect(ShiftRecord.isAttendanceCurrent(null, now: senin), isFalse);
    });
  });

  test('lampiran tugas dari asisten tersimpan di pertemuan', () async {
    final sync = PraktikumSyncService.instance;
    const files = [
      PrakFile('soal.pdf', 'PDF', path: 'materi/pemob/tugas/1_soal.pdf'),
      PrakFile('data.zip', 'ZIP', path: 'materi/pemob/tugas/2_data.zip'),
    ];
    await sync.upsertMeetingContentFromAslab(
      courseId: 'pemob',
      meetingNumber: 4,
      dateLabel: 'x',
      kind: 1,
      title: 'Tugas 4',
      description: 'Kerjakan sesuai lampiran',
      files: files,
    );
    final m = sync.meetingFor('pemob', 4)!;
    expect(m.tugasFiles.map((f) => f.path), files.map((f) => f.path));
    expect(m.materiFile, isNot('soal.pdf'));
    expect(PrakFile.fromJson(files.first.toJson()).path, files.first.path);
  });

  test('PDF panjang dibagi beberapa halaman', () {
    final pdf = latin1.decode(FileDownloadService.buildPdfBytes(
        [for (var i = 0; i < 100; i++) 'Baris nomor $i']));
    expect(RegExp(r'/Type\s*/Page\b').allMatches(pdf).length, 3);
    expect(pdf, contains('Baris nomor 99'));
  });

  group('Waktu kuis dan ujian', () {
    final key =
        'pengerjaan.${AuthController.instance.userIdentifier}.kuis:uji:1';
    void mulai(Duration lalu) => SharedPreferences.setMockInitialValues({
          key: jsonEncode({
            'started':
                DateTime.now().subtract(lalu).millisecondsSinceEpoch,
            'answers': {'0': 2, '3': 1},
          }),
        });

    Future<_AttemptState> buka(WidgetTester t) async {
      await t.pumpWidget(const MaterialApp(home: _Attempt()));
      await t.pump();
      await t.pump();
      return t.state(find.byType(_Attempt));
    }

    testWidgets('tetap berjalan saat halaman ditutup', (t) async {
      mulai(const Duration(minutes: 4));
      final s = await buka(t);
      expect(s.secondsLeft, inInclusiveRange(355, 360));
      expect(s.answers, {0: 2, 3: 1});
      expect(s.sent, isNull);
      await t.pumpWidget(const SizedBox());
    });

    testWidgets('habis: jawaban tersimpan dikirim otomatis', (t) async {
      mulai(const Duration(minutes: 30));
      final s = await buka(t);
      expect(s.sent, {0: 2, 3: 1});
      expect(s.auto, isTrue);
      expect((await SharedPreferences.getInstance()).getString(key), isNull);
    });

    testWidgets('tombol kembali minta konfirmasi', (t) async {
      mulai(const Duration(minutes: 1));
      await buka(t);
      await t.binding.handlePopRoute();
      await t.pump(const Duration(milliseconds: 400));
      expect(find.text('Keluar dari Kuis?'), findsOneWidget);
      await t.pumpWidget(const SizedBox());
    });
  });
}

class _Attempt extends StatefulWidget {
  const _Attempt();
  @override
  State<_Attempt> createState() => _AttemptState();
}

class _AttemptState extends State<_Attempt> with TimedAttempt {
  Map<int, int>? sent;
  bool? auto;

  @override
  void initState() {
    super.initState();
    resumeAttempt();
  }

  @override
  String get attemptRef => 'kuis:uji:1';
  @override
  String get attemptLabel => 'Kuis';
  @override
  int get durationSeconds => 600;
  @override
  Future<void> sendAttempt(int elapsedSeconds) async => sent = {...answers};
  @override
  void onAttemptSent({required bool auto}) => this.auto = auto;

  @override
  Widget build(BuildContext context) => attemptScope(const Scaffold());
}
