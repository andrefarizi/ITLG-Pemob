import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/nilai_sync_service.dart';
import 'package:itlg_mobile/core/services/praktikum_sync_service.dart';
import 'package:itlg_mobile/core/services/presensi_sync_service.dart';
import 'package:itlg_mobile/features/aslab/aslab_nav.dart';
import 'package:itlg_mobile/features/aslab/aslab_store.dart';
import 'package:itlg_mobile/features/aslab/pages/aslab_bobot_nilai_page.dart';
import 'package:itlg_mobile/features/aslab/pages/aslab_hasil_kuis_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    NilaiSyncService.instance.resetGradeWeightsForTest();
  });

  group('Model GradeWeights & Perhitungan Nilai Berbobot', () {
    test('bobot bawaan bernilai 25/0/25/25/25 dengan total 100%', () {
      final w = GradeWeights.defaultsFor('pemob');
      expect(w.tugas, 25);
      expect(w.kuis, 0);
      expect(w.uts, 25);
      expect(w.uas, 25);
      expect(w.presensi, 25);
      expect(w.total, 100);
      expect(w.isValid, isTrue);
      expect(w.summaryLabel, 'Tugas 25% • UTS 25% • UAS 25% • Presensi 25%');
    });

    test('validasi menolak total bukan 100% atau angka negatif', () {
      expect(
        const GradeWeights(
          tugas: 30,
          kuis: 10,
          uts: 20,
          uas: 20,
          presensi: 10,
        ).isValid,
        isFalse,
      );
      expect(
        const GradeWeights(
          tugas: 40,
          kuis: 20,
          uts: 20,
          uas: 20,
          presensi: 10,
        ).isValid,
        isFalse,
      );
      expect(
        const GradeWeights(
          tugas: -10,
          kuis: 30,
          uts: 30,
          uas: 30,
          presensi: 20,
        ).isValid,
        isFalse,
      );
    });

    test('fromJson membaca bobot valid dan fallback aman jika total salah', () {
      final ok = GradeWeights.fromJson({
        'course_id': 'pemob',
        'tugas_pct': 30,
        'kuis_pct': 15,
        'uts_pct': 20,
        'uas_pct': 25,
        'presensi_pct': 10,
        'updated_by': 'Abbil Rizki',
      });
      expect(ok.isValid, isTrue);
      expect(ok.tugas, 30);
      expect(ok.kuis, 15);
      expect(ok.uts, 20);
      expect(ok.uas, 25);
      expect(ok.presensi, 10);
      expect(ok.updatedBy, 'Abbil Rizki');

      final bad = GradeWeights.fromJson({
        'course_id': 'desain',
        'tugas_pct': 50,
        'kuis_pct': 50,
        'uts_pct': 50,
        'uas_pct': 0,
        'presensi_pct': 0,
      });
      expect(bad, GradeWeights.defaultsFor('desain'));
    });

    test('computeFinal menghitung bobot kustom Tugas, Kuis, UTS, UAS, Presensi', () {
      const w = GradeWeights(
        tugas: 30,
        kuis: 15,
        uts: 20,
        uas: 25,
        presensi: 10,
      );
      // 80*0.30 + 100*0.15 + 70*0.20 + 90*0.25 + 100*0.10
      // = 24 + 15 + 14 + 22.5 + 10 = 85.5 -> 86
      expect(
        NilaiSyncService.computeFinal(
          tugas: const [80],
          kuis: const [100],
          uts: 70,
          uas: 90,
          presensi: 100,
          weights: w,
        ),
        86,
      );

      // Tanpa UAS (belum dilaksanakan): normalisasi proporsional atas bobot 75%
      // (80*30 + 100*15 + 70*20 + 100*10) / 75 = (2400+1500+1400+1000)/75 = 84
      expect(
        NilaiSyncService.computeFinal(
          tugas: const [80],
          kuis: const [100],
          uts: 70,
          uas: null,
          presensi: 100,
          weights: w,
        ),
        84,
      );

      // Tanpa komponen akademik sama sekali (hanya presensi) -> null
      expect(
        NilaiSyncService.computeFinal(
          tugas: const [],
          kuis: const [],
          uts: null,
          uas: null,
          presensi: 100,
          weights: w,
        ),
        isNull,
      );
    });

    test('computeFinal dengan presensi 0% mengabaikan kehadiran', () {
      const w = GradeWeights(
        tugas: 40,
        kuis: 20,
        uts: 20,
        uas: 20,
        presensi: 0,
      );
      // 80*0.40 + 90*0.20 + 70*0.20 + 100*0.20 = 32 + 18 + 14 + 20 = 84
      expect(
        NilaiSyncService.computeFinal(
          tugas: const [80],
          kuis: const [90],
          uts: 70,
          uas: 100,
          presensi: 0,
          weights: w,
        ),
        84,
      );
    });
  });

  group('Penyimpanan & Sinkronisasi NilaiSyncService', () {
    test('saveGradeWeights menyimpan lokal dan bisa dimuat ulang', () async {
      final nilai = NilaiSyncService.instance;
      const custom = GradeWeights(
        courseId: 'pemob',
        tugas: 30,
        kuis: 15,
        uts: 20,
        uas: 25,
        presensi: 10,
      );

      await nilai.saveGradeWeights(custom, updatedBy: 'Abbil Rizki');
      expect(nilai.weightsFor('pemob').tugas, 30);
      expect(nilai.weightsFor('pemob').kuis, 15);
      expect(nilai.formulaLabelFor('pemob'), contains('Kuis 15%'));

      // Reset memori lalu muat ulang dari SharedPreferences
      nilai.resetGradeWeightsForTest();
      expect(nilai.weightsFor('pemob').kuis, 0);
      await nilai.loadLocalWeights();
      expect(nilai.weightsFor('pemob').tugas, 30);
      expect(nilai.weightsFor('pemob').kuis, 15);
      expect(nilai.weightsFor('pemob').uas, 25);
    });

    test('saveGradeWeights menolak total != 100% dan kelas tervalidasi', () async {
      final nilai = NilaiSyncService.instance;
      await expectLater(
        nilai.saveGradeWeights(
          const GradeWeights(
            courseId: 'pemob',
            tugas: 40,
            kuis: 20,
            uts: 20,
            uas: 20,
            presensi: 20,
          ),
          updatedBy: 'Aslab',
        ),
        throwsA(isA<StateError>()),
      );

      // 'adj' seeded sebagai 'validated'
      await expectLater(
        nilai.saveGradeWeights(
          const GradeWeights(
            courseId: 'adj',
            tugas: 30,
            kuis: 10,
            uts: 25,
            uas: 25,
            presensi: 10,
          ),
          updatedBy: 'Aslab',
        ),
        throwsA(isA<StateError>()),
      );
    });

    test('seluruh nilai tugas dirata-ratakan dulu sebelum masuk ke persentase tugas', () async {
      final prak = PraktikumSyncService.instance;
      final nilai = NilaiSyncService.instance;
      const nim = '241402998';

      // 3 tugas dengan nilai 70, 80, 90 -> rata-rata = 80
      await prak.gradeTugasSubmission(
        courseId: 'pemob',
        meetingNumber: 1,
        userIdentifier: nim,
        userName: 'Uji Rekap Tugas',
        score: 70,
        feedback: 'Cukup',
      );
      await prak.gradeTugasSubmission(
        courseId: 'pemob',
        meetingNumber: 2,
        userIdentifier: nim,
        userName: 'Uji Rekap Tugas',
        score: 80,
        feedback: 'Baik',
      );
      await prak.gradeTugasSubmission(
        courseId: 'pemob',
        meetingNumber: 3,
        userIdentifier: nim,
        userName: 'Uji Rekap Tugas',
        score: 90,
        feedback: 'Bagus',
      );

      // Verifikasi langsung via computeFinal untuk 4 tugas [70, 80, 90, 100] (rata-rata 85)
      // + 2 kuis [70, 90] (rata-rata 80) + UTS 82 + UAS 88 + Presensi 100
      // Bobot 30/10/25/25/10 -> 25.5 + 8 + 20.5 + 22 + 10 = 86.0
      expect(
        NilaiSyncService.computeFinal(
          tugas: const [70, 80, 90, 100],
          kuis: const [70, 90],
          uts: 82,
          uas: 88,
          presensi: 100,
          weights: const GradeWeights(
            tugas: 30,
            kuis: 10,
            uts: 25,
            uas: 25,
            presensi: 10,
          ),
        ),
        86,
      );

      // Bobot 100% Tugas -> nilai akhir harus sama persis dengan rata-rata seluruh tugas
      await nilai.saveGradeWeights(
        const GradeWeights(
          courseId: 'pemob',
          tugas: 100,
          kuis: 0,
          uts: 0,
          uas: 0,
          presensi: 0,
        ),
        updatedBy: 'Andi Pratama',
      );
      final g = nilai.finalGradeFor('pemob', nim);
      // Tugas 1=70, Tugas 2=80, Tugas 3=90 (plus tugas 4/5 yang sudah lewat batas -> 0)
      final expectedScores = prak.countedTaskScores('pemob', nim);
      final expectedAvg =
          (expectedScores.reduce((a, b) => a + b) / expectedScores.length)
              .round();
      expect(g.tugasCount, expectedScores.length);
      expect(g.tugasCount, greaterThanOrEqualTo(3));
      expect(g.tugas, expectedAvg);
      expect(g.akhir, expectedAvg);
    });

    test('perubahan bobot kuis langsung mengubah finalGradeFor praktikan', () async {
      final prak = PraktikumSyncService.instance;
      final nilai = NilaiSyncService.instance;
      const nim = '241402999';

      await prak.gradeTugasSubmission(
        courseId: 'desain',
        meetingNumber: 4,
        userIdentifier: nim,
        userName: 'Uji Bobot',
        score: 80,
        feedback: 'Baik',
      );
      await prak.submitKuisAttempt(
        courseId: 'desain',
        meetingNumber: 4,
        userIdentifier: nim,
        userName: 'Uji Bobot',
        answers: {
          for (var i = 0; i < prak.questionsForMeeting('desain', 4).length; i++)
            i: prak.questionsForMeeting('desain', 4)[i].answer,
        },
        durationSeconds: 60,
      );

      // Tugas 50% + Kuis 50% (Tugas=80, Kuis=100) -> Akhir = 90
      await nilai.saveGradeWeights(
        const GradeWeights(
          courseId: 'desain',
          tugas: 50,
          kuis: 50,
          uts: 0,
          uas: 0,
          presensi: 0,
        ),
        updatedBy: 'Feri Gunawan',
      );
      final g = nilai.finalGradeFor('desain', nim);
      expect(g.tugas, 80);
      expect(g.kuis, 100);
      expect(g.akhir, 90);
    });
  });

  testWidgets('Hasil Kuis hanya berisi mahasiswa yang benar mengerjakan', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390 * 2, 1600 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.reset);

    final sync = PraktikumSyncService.instance;
    final nav = AslabNav(store: AslabStore(), goTab: (_) {});
    await tester.pumpWidget(
      MaterialApp(
        home: AslabHasilKuisPage(nav: nav, courseId: 'adj', meetingNumber: 3),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Belum ada yang mengerjakan.'), findsOneWidget);
    expect(find.text('Semua (0)'), findsOneWidget);

    await sync.submitKuisAttempt(
      courseId: 'adj',
      meetingNumber: 3,
      userIdentifier: '249900009',
      userName: 'Uji Hasil',
      answers: const {},
      durationSeconds: 61,
      violationCount: 3,
      autoSubmittedByViolation: true,
    );
    await tester.pumpAndSettle();
    expect(find.text('Semua (1)'), findsOneWidget);
    expect(find.text('Uji Hasil'), findsOneWidget);
    expect(find.text('Keluar 3x • Otomatis'), findsOneWidget);
    expect(find.text('Rina Novita'), findsNothing);
  });

  test('status sanggahan mengikuti keputusan dosen', () {
    String label(String status) => GradeAppealRecord(
      id: '1',
      courseId: 'pemob',
      modul: 4,
      userIdentifier: '1',
      userName: 'A',
      components: const ['Tugas 4'],
      reason: '-',
      status: status,
      createdAt: DateTime(2026),
    ).statusLabel;
    expect(label('pending'), 'Diajukan');
    expect(label('recommended_approve'), 'Diajukan');
    expect(label('approved'), 'Disetujui');
    expect(label('resolved'), 'Disetujui');
    expect(label('rejected'), 'Ditolak');
  });

  group('Widget AslabBobotNilaiPage', () {
    Widget buildPage({String courseId = 'pemob'}) {
      final nav = AslabNav(store: AslabStore(), goTab: (_) {});
      return MaterialApp(
        home: AslabBobotNilaiPage(nav: nav, initialCourseId: courseId),
      );
    }

    Future<void> scrollToCenter(WidgetTester tester, Finder finder) async {
      await Scrollable.ensureVisible(
        tester.element(finder),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('Aslab dapat input persentase custom & menyimpan saat total 100%', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildPage(courseId: 'pemob'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Bobot Nilai Akhir'), findsOneWidget);
      expect(find.byKey(const Key('bobot_total_text')), findsOneWidget);
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Pas 100%'), findsOneWidget);

      // Ubah input ke Tugas 30%, Kuis 15%, UTS 20%, UAS 25%, Presensi 10%
      Future<void> setField(String key, String value) async {
        final finder = find.byKey(Key('bobot_input_$key'));
        await scrollToCenter(tester, finder);
        await tester.enterText(finder, value);
        await tester.pump();
      }

      await setField('tugas', '30');
      await setField('kuis', '15');
      expect(tester.takeException(), isNull, reason: 'after tugas+kuis');
      // Sekarang total = 30+15+25+25+25 = 120% (Lebih 20%)
      expect(find.text('120%'), findsOneWidget);
      expect(find.text('Lebih 20%'), findsOneWidget);

      // Coba simpan saat total 120% -> tidak tersimpan
      final saveBtn = find.byKey(const Key('bobot_save_button'));
      await scrollToCenter(tester, saveBtn);
      await tester.tap(saveBtn);
      await tester.pump();
      expect(tester.takeException(), isNull, reason: 'after invalid save');
      expect(NilaiSyncService.instance.weightsFor('pemob').kuis, 0);

      // Lengkapi ke 100%: UTS 20, UAS 25, Presensi 10
      await setField('uts', '20');
      await setField('uas', '25');
      await setField('presensi', '10');
      expect(tester.takeException(), isNull, reason: 'after uts+uas+presensi');
      expect(find.text('100%'), findsOneWidget);
      expect(find.text('Pas 100%'), findsOneWidget);

      // Simpan bobot valid
      await scrollToCenter(tester, saveBtn);
      await tester.tap(saveBtn);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull, reason: 'after valid save');

      expect(find.text('Bobot Nilai Tersimpan'), findsOneWidget);
      final saved = NilaiSyncService.instance.weightsFor('pemob');
      expect(saved.tugas, 30);
      expect(saved.kuis, 15);
      expect(saved.uts, 20);
      expect(saved.uas, 25);
      expect(saved.presensi, 10);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tombol stepper +5 / -5 dan preset cepat memperbarui total', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildPage(courseId: 'pemob'));
      await tester.pumpAndSettle();

      // Tekan preset "Dengan Kuis" (30/10/25/25/10)
      final preset = find.text('Dengan Kuis');
      await scrollToCenter(tester, preset);
      await tester.tap(preset);
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);
      expect(
        (tester.widget<TextField>(find.byKey(const Key('bobot_input_kuis'))))
            .controller
            ?.text,
        '10',
      );

      // Naikkan kuis +5 dan turunkan presensi -5
      final plusKuis = find.byKey(const Key('bobot_plus_kuis'));
      await scrollToCenter(tester, plusKuis);
      await tester.tap(plusKuis);
      await tester.pump();
      expect(find.text('105%'), findsOneWidget);

      final minusPresensi = find.byKey(const Key('bobot_minus_presensi'));
      await scrollToCenter(tester, minusPresensi);
      await tester.tap(minusPresensi);
      await tester.pump();
      expect(find.text('100%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('praktikum yang sudah divalidasi dosen mengunci pengubahan bobot', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      // 'adj' sudah divalidasi pada seed default
      await tester.pumpWidget(buildPage(courseId: 'adj'));
      await tester.pumpAndSettle();

      expect(find.textContaining('sudah divalidasi dosen'), findsOneWidget);
      expect(find.byKey(const Key('bobot_save_button')), findsNothing);
      final tugasField = tester.widget<TextField>(
        find.byKey(const Key('bobot_input_tugas')),
      );
      expect(tugasField.enabled, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('keluar dengan bobot belum disimpan ditanya dulu', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(buildPage(courseId: 'pemob'));
      await tester.pumpAndSettle();
      final plus = find.byKey(const Key('bobot_plus_kuis'));
      await scrollToCenter(tester, plus);
      await tester.tap(plus);
      await tester.pump();

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Buang Perubahan?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(find.text('105%'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  test('tidak presensi di pertemuan yang diadakan dihitung alpa', () async {
    final prak = PraktikumSyncService.instance;
    final pres = PresensiSyncService.instance;
    const hadir = AslabStudent('A', 'Hadir Terus', '249900001');
    const bolos = AslabStudent('B', 'Sering Bolos', '249900002');
    Future<void> catat(int pertemuan, List<AslabStudent> siswa) =>
        pres.saveManualStatuses(
          courseId: 'desain',
          meetingNumber: pertemuan,
          presences: [for (final s in siswa) AslabPresence(s, AslabAttend.hadir)],
          updatedBy: 'Uji',
        );
    await catat(1, [hadir, bolos]);
    await catat(2, [hadir]);

    final course = prak.courseById('desain');
    // Harinya belum lewat: belum dihitung alpa.
    final awal = pres.summaryForCourse(
      course,
      bolos.nim,
      now: DateTime(2026, 9, 1),
    );
    expect((awal.hadir, awal.alpa), (1, 0));
    final akhir = pres.summaryForCourse(
      course,
      bolos.nim,
      now: DateTime(2027),
    );
    expect(akhir.hadir, 1);
    expect(akhir.alpa, greaterThanOrEqualTo(1));
    final rajin = pres.summaryForCourse(course, hadir.nim, now: DateTime(2027));
    expect(rajin.hadir, 2);
    expect(rajin.alpa, akhir.alpa - 1);
  });

  test('kuis yang dilewati dihitung 0 setelah hari pertemuannya lewat', () async {
    final prak = PraktikumSyncService.instance;
    const nim = '241402997';
    await prak.submitKuisAttempt(
      courseId: 'ml',
      meetingNumber: 4,
      userIdentifier: nim,
      userName: 'Uji Kuis',
      answers: {
        for (var i = 0; i < prak.questionsForMeeting('ml', 4).length; i++)
          i: prak.questionsForMeeting('ml', 4)[i].answer,
      },
      durationSeconds: 60,
    );
    expect(
      prak.countedQuizScores('ml', nim, now: DateTime(2026, 9, 1)),
      [100],
    );
    final lewat = prak.countedQuizScores('ml', nim, now: DateTime(2027));
    final jumlahKuis = prak
        .courseById('ml')
        .meetings
        .where((m) => m.number == 4 || m.kuisTitle.isNotEmpty)
        .length;
    expect(lewat.length, jumlahKuis);
    expect(lewat.where((s) => s == 0).length, jumlahKuis - 1);
  });
}
