import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/praktikan/widgets/course_filter.dart';

void main() {
  // Selasa 15 Des 2026, 15:00 WIB (weekday 2 → indeks 1).
  final now = DateTime.utc(2026, 12, 15, 15, 0);

  group('Jadwal untuk filter', () {
    test('menit sampai praktikum berikutnya', () {
      // Kamis 08:00 → 2 hari − 7 jam
      expect(
        CourseFacts.minutesUntil(3, '08:00', '09:40', now),
        2 * 1440 - 420,
      );
      // sedang berlangsung → 0
      expect(CourseFacts.minutesUntil(1, '14:00', '15:40', now), 0);
      // sudah lewat hari ini → minggu depan
      expect(
        CourseFacts.minutesUntil(1, '08:00', '09:40', now),
        7 * 1440 - 420,
      );
      expect(CourseFacts.minutesUntil(1, '??', '09:40', now), isNull);
    });

    test('hari dari teks jadwal di kartu', () {
      expect(CourseFacts.dayOfText('Rab • C1 10:00 | C2 13:00'), 2);
      expect(CourseFacts.dayOfText('Sen, 08:00–09:40'), 0);
      expect(CourseFacts.dayOfText('—'), isNull);
    });
  });

  group('Saring dan urutkan', () {
    final facts = {
      'ml': const CourseFacts(
        name: 'Machine Learning',
        days: {3},
        minutesUntilNext: 2400,
        room: 'Lab Jaringan 3',
        group: 'Kom C',
        meetings: 5,
      ),
      'pemob': const CourseFacts(
        name: 'Pemrograman Mobile',
        days: {0},
        minutesUntilNext: 5000,
        room: 'Lab Jaringan 1',
        group: 'Kom C',
        meetings: 7,
      ),
      'desain': const CourseFacts(
        name: 'Desain Interaksi',
        days: {1},
        room: 'Lab Jaringan 1',
        group: 'Kom A',
        meetings: 3,
      ),
    };
    final ids = facts.keys.toList();
    List<String> run(CourseFilter f) =>
        applyCourseFilter(ids, (id) => facts[id]!, f);

    test('filter bawaan tidak mengubah urutan', () {
      expect(run(const CourseFilter()), ['ml', 'pemob', 'desain']);
      expect(const CourseFilter().isDefault, isTrue);
    });

    test('jadwal terdekat: tanpa jadwal paling belakang', () {
      expect(run(const CourseFilter(sort: CourseSort.next)), [
        'ml',
        'pemob',
        'desain',
      ]);
    });

    test('urut pertemuan dan nama', () {
      expect(run(const CourseFilter(sort: CourseSort.mostMeetings)), [
        'pemob',
        'ml',
        'desain',
      ]);
      expect(run(const CourseFilter(sort: CourseSort.fewestMeetings)), [
        'desain',
        'ml',
        'pemob',
      ]);
      expect(run(const CourseFilter(sort: CourseSort.az)), [
        'desain',
        'ml',
        'pemob',
      ]);
      expect(run(const CourseFilter(sort: CourseSort.za)), [
        'pemob',
        'ml',
        'desain',
      ]);
    });

    test('hari, ruangan, dan kelas menyaring', () {
      expect(run(const CourseFilter(days: {0, 3})), ['ml', 'pemob']);
      expect(run(const CourseFilter(rooms: {'Lab Jaringan 1'})), [
        'pemob',
        'desain',
      ]);
      expect(run(const CourseFilter(groups: {'Kom A'})), ['desain']);
      expect(
        run(const CourseFilter(rooms: {'Lab Jaringan 1'}, groups: {'Kom C'})),
        ['pemob'],
      );
      expect(run(const CourseFilter(days: {3}, groups: {'Kom A'})), isEmpty);
      expect(const CourseFilter(sort: CourseSort.az).narrows, isFalse);
      expect(const CourseFilter(rooms: {'Lab Jaringan 2'}).narrows, isTrue);
    });
  });

  group('Lembar filter', () {
    Future<CourseFilter? Function()> pumpPanel(
      WidgetTester tester, {
      CourseFilter initial = const CourseFilter(),
      Set<int> days = const {0, 1, 3},
      Set<String> rooms = const {'Lab Jaringan 1', 'Lab Jaringan 2'},
      Set<String> groups = const {'Kom C'},
    }) async {
      CourseFilter? applied;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CourseFilterPanel(
              initial: initial,
              sorts: const [
                CourseFilterOption(CourseSort.standard, 'Urutan Default'),
                CourseFilterOption(CourseSort.next, 'Jadwal Terdekat'),
              ],
              days: days,
              rooms: rooms,
              groups: groups,
              onApply: (f) => applied = f,
            ),
          ),
        ),
      );
      return () => applied;
    }

    testWidgets('memilih urutan, hari, dan ruangan lalu Terapkan', (
      tester,
    ) async {
      final applied = await pumpPanel(tester);
      // kelas hanya satu pilihan → tidak ditampilkan
      expect(find.text('Kelas'), findsNothing);
      expect(find.text('Hari'), findsOneWidget);
      expect(find.text('Ruangan'), findsOneWidget);

      await tester.tap(find.text('Jadwal Terdekat'));
      await tester.tap(find.text('Kam'));
      await tester.tap(find.text('Lab Jaringan 2'));
      await tester.pump();
      await tester.tap(find.text('Terapkan'));
      await tester.pump();

      final f = applied();
      expect(f, isNotNull);
      expect(f!.sort, CourseSort.next);
      expect(f.days, {3});
      expect(f.rooms, {'Lab Jaringan 2'});
    });

    testWidgets('Reset mengosongkan pilihan', (tester) async {
      final applied = await pumpPanel(
        tester,
        initial: const CourseFilter(sort: CourseSort.next, days: {1}),
      );
      await tester.tap(find.text('Reset'));
      await tester.pump();
      await tester.tap(find.text('Terapkan'));
      await tester.pump();
      expect(applied()?.isDefault, isTrue);
    });

    testWidgets('bagian dengan satu pilihan disembunyikan', (tester) async {
      await pumpPanel(tester, days: const {2}, rooms: const {'Lab 1'});
      expect(find.text('Hari'), findsNothing);
      expect(find.text('Ruangan'), findsNothing);
    });
  });
}
