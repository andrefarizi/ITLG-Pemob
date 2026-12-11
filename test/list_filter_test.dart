import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/praktikan/widgets/list_filter.dart';

void main() {
  const sections = [
    FilterSection('Status', ['Belum Dinilai', 'Sudah Dinilai', 'Semua']),
    FilterSection('Jenis Kiriman', [
      'Berkas',
      'Tautan',
      'Sanggahan',
    ], multi: true),
    FilterSection('Urutkan', ['Urutan Default', 'Nama A–Z']),
  ];

  test('bawaan dan deteksi filter aktif', () {
    final d = filterDefaults(sections);
    expect(d, [
      {0},
      <int>{},
      {0},
    ]);
    expect(filterIsDefault(sections, d), isTrue);
    expect(
      filterIsDefault(sections, [
        {0},
        {1},
        {0},
      ]),
      isFalse,
    );
    expect(
      filterIsDefault(sections, [
        {2},
        <int>{},
        {0},
      ]),
      isFalse,
    );
  });

  Future<List<Set<int>>? Function()> pumpPanel(
    WidgetTester tester, {
    List<FilterSection> sections = sections,
    List<Set<int>>? initial,
  }) async {
    List<Set<int>>? applied;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListFilterPanel(
            sections: sections,
            initial: initial ?? filterDefaults(sections),
            onApply: (v) => applied = v,
          ),
        ),
      ),
    );
    return () => applied;
  }

  testWidgets('pilih tunggal menggantikan, pilih ganda menumpuk', (
    tester,
  ) async {
    final applied = await pumpPanel(tester);
    await tester.tap(find.text('Sudah Dinilai'));
    await tester.tap(find.text('Berkas'));
    await tester.tap(find.text('Sanggahan'));
    await tester.tap(find.text('Nama A–Z'));
    await tester.pump();
    await tester.tap(find.text('Terapkan'));
    await tester.pump();
    expect(applied(), [
      {1},
      {0, 2},
      {1},
    ]);
  });

  testWidgets('ketuk lagi pada pilihan ganda melepasnya', (tester) async {
    final applied = await pumpPanel(
      tester,
      initial: [
        {0},
        {1},
        {0},
      ],
    );
    await tester.tap(find.text('Tautan'));
    await tester.pump();
    await tester.tap(find.text('Terapkan'));
    await tester.pump();
    expect(applied()![1], isEmpty);
  });

  testWidgets('Reset kembali ke bawaan', (tester) async {
    final applied = await pumpPanel(
      tester,
      initial: [
        {2},
        {0, 1},
        {1},
      ],
    );
    await tester.tap(find.text('Reset'));
    await tester.pump();
    await tester.tap(find.text('Terapkan'));
    await tester.pump();
    expect(filterIsDefault(sections, applied()!), isTrue);
  });

  testWidgets('pilihan ganda dengan satu opsi disembunyikan', (tester) async {
    await pumpPanel(
      tester,
      sections: const [
        FilterSection('Status', ['Semua', 'Lulus']),
        FilterSection('Label', ['Umum'], multi: true),
      ],
    );
    expect(find.text('Status'), findsOneWidget);
    expect(find.text('Label'), findsNothing);
  });
}
