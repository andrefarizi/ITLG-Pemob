import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/jadwal_sync_service.dart';
import 'package:itlg_mobile/core/services/presensi_sync_service.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_session_window.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_store.dart';
import 'package:itlg_mobile/features/praktikan/widgets/desk_map.dart';

/// Jam dinding WIB → DateTime UTC yang sesuai.
DateTime wib(int y, int m, int d, int h, int min) =>
    DateTime.utc(y, m, d, h, min).subtract(const Duration(hours: 7));

AttendanceSessionRecord session(
  DateTime startedAt, {
  String status = 'active',
}) => AttendanceSessionRecord(
  id: 'QA-ml-p4',
  courseId: 'ml',
  meetingNumber: 4,
  labName: 'Lab Jaringan 1',
  lat: 0,
  lng: 0,
  radiusMeters: 50,
  allowQr: true,
  allowButton: true,
  requireSignature: false,
  durationMinutes: 15,
  status: status,
  startedBy: 'QA Asisten',
  startedAt: startedAt,
);

PraktikumScheduleRecord schedule(String sesi, String start, String end) =>
    PraktikumScheduleRecord(
      id: 'QA-ml-$sesi',
      courseId: 'ml',
      courseName: 'Machine Learning',
      kelas: 'TIF 3004 - Kom C (Sesi ${sesi.toUpperCase()})',
      dayIndex: 3, // Kamis
      dayShort: 'Kam',
      startTime: start,
      endTime: end,
      room: 'Lab Jaringan 1',
      asisten: 'QA Asisten',
      updatedAt: DateTime.utc(2026),
    );

void main() {
  // 10 Des 2026 = Kamis, 8 Des 2026 = Selasa
  final jadwal = [
    schedule('c1', '13:00', '14:40'),
    schedule('c2', '15:00', '16:40'),
  ];

  group('Jendela sesi presensi', () {
    test('sesi Kamis yang lupa ditutup tidak tampil di hari Selasa', () {
      final s = session(wib(2026, 12, 3, 13, 5)); // Kamis minggu lalu
      final w = PrakSessionWindow.of(s, jadwal);
      final selasa = wib(2026, 12, 8, 9, 31);
      expect(w.showOnBeranda(selasa), isFalse);
      expect(w.isOpen(s, selasa), isFalse);
    });

    test('sesi hari ini: jam selesai & label diambil dari jadwal', () {
      final s = session(wib(2026, 12, 10, 12, 50)); // dibuka 10 menit awal
      final w = PrakSessionWindow.of(s, jadwal);
      expect(w.endLabel, '14:40');
      expect(w.sessionLabel, 'Kom C • Sesi C1');
      expect(w.showOnBeranda(wib(2026, 12, 10, 13, 30)), isTrue);
      expect(w.isOpen(s, wib(2026, 12, 10, 13, 30)), isTrue);
      // lewat jam selesai → dianggap ditutup walau status masih aktif
      expect(w.isOpen(s, wib(2026, 12, 10, 14, 41)), isFalse);
      expect(w.showOnBeranda(wib(2026, 12, 10, 14, 41)), isTrue);
    });

    test('sesi C2 dikenali dari jam buka', () {
      final s = session(wib(2026, 12, 10, 15, 2));
      final w = PrakSessionWindow.of(s, jadwal);
      expect(w.endLabel, '16:40');
      expect(w.sessionLabel, 'Kom C • Sesi C2');
    });

    test('tanpa jadwal cocok → 1 jam 40 menit sejak dibuka', () {
      final s = session(wib(2026, 12, 8, 9, 0)); // Selasa, bukan jadwal ML
      final w = PrakSessionWindow.of(s, jadwal);
      expect(w.endLabel, '10:40');
      expect(w.sessionLabel, isNull);
    });

    test('sesi yang ditutup asisten tidak aktif', () {
      final s = session(wib(2026, 12, 10, 13, 0), status: 'closed');
      final w = PrakSessionWindow.of(s, jadwal);
      expect(w.isOpen(s, wib(2026, 12, 10, 13, 30)), isFalse);
    });
  });

  testWidgets('denah mode pindah: meja kosong bisa dipilih', (tester) async {
    final desks = {
      for (var i = 1; i <= 30; i++)
        i: i == 1
            ? PrakDesk.taken
            : i == 2
            ? PrakDesk.taken
            : i == 3
            ? PrakDesk.broken
            : PrakDesk.available,
    };
    final tapped = <int>[];
    Future<void> show({int? selected}) => tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: PrakDeskMap(
              desks: desks,
              selected: selected ?? 1,
              origin: 1,
              choosing: true,
              onTap: tapped.add,
            ),
          ),
        ),
      ),
    );

    await show();
    // meja asal bergoyang (animasi berulang) → pakai pump, bukan pumpAndSettle
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(RotationTransition), findsWidgets);
    await tester.tap(find.text('07'));
    expect(tapped, [7]);

    // tujuan dipilih → meja asal berhenti bergoyang
    await show(selected: 7);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.ancestor(
        of: find.text('01'),
        matching: find.byType(RotationTransition),
      ),
      findsNothing,
    );
  });
}
