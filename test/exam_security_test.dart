import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/exam_sync_service.dart';
import 'package:itlg_mobile/core/services/praktikum_sync_service.dart';
import 'package:itlg_mobile/features/auth/auth_controller.dart';
import 'package:itlg_mobile/features/praktikan/pages/praktikan_kuis_page.dart';
import 'package:itlg_mobile/features/praktikan/pages/praktikan_ujian_pilgan_page.dart';
import 'package:itlg_mobile/features/praktikan/pages/praktikan_ujian_project_page.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_nav.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final sampleQuestions = [
    const PrakQuestion(
      'Widget dasar untuk membuat layout vertikal di Flutter adalah?',
      ['Row', 'Column', 'Stack', 'Container'],
      1,
    ),
    const PrakQuestion(
      'Perintah untuk menjalankan pengujian Flutter adalah?',
      ['flutter build', 'flutter test', 'flutter clean', 'flutter doctor'],
      1,
    ),
  ];

  PraktikumExamRecord makeExam({
    required String id,
    required ExamKind kind,
    ExamType type = ExamType.pilgan,
  }) {
    final now = DateTime.now();
    return PraktikumExamRecord(
      id: id,
      courseId: 'pemob',
      kind: kind,
      type: type,
      title: '${kind.shortLabel} Pemrograman Mobile ($id)',
      description: 'Uji pengamanan soal',
      openAt: now.subtract(const Duration(hours: 1)),
      closeAt: now.add(const Duration(hours: 3)),
      durationMinutes: 30,
      questions: type == ExamType.pilgan ? sampleQuestions : const [],
      createdAt: now,
      updatedAt: now,
    );
  }

  Widget wrapApp(Widget Function(PraktikanNav nav) builder) {
    return MaterialApp(
      home: Builder(
        builder: (context) {
          final nav = PraktikanNav(
            store: PraktikanStore(),
            goTab: (_) {},
            rootContext: () => context,
          );
          return builder(nav);
        },
      ),
    );
  }

  Future<void> scrollToCenter(WidgetTester tester, Finder finder) async {
    await Scrollable.ensureVisible(
      tester.element(finder),
      alignment: 0.5,
    );
    await tester.pumpAndSettle();
  }

  Future<void> leaveAndReturn(
    WidgetTester tester, {
    bool fullCycle = false,
  }) async {
    if (fullCycle) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump();
    if (fullCycle) {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      await tester.pump();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      await tester.pump();
    }
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
  }

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Pengamanan anti-keluar aplikasi pada Kuis & UTS/UAS soal', () {
    testWidgets(
      'Kuis: peringatan 1/3 & 2/3, lalu otomatis selesai & kumpulkan di pelanggaran ke-3',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        const meetingNum = 11;
        final prakSync = PraktikumSyncService.instance;
        await prakSync.saveQuizQuestionsFromAslab(
          courseId: 'pemob',
          meetingNumber: meetingNum,
          questions: sampleQuestions,
        );
        final course = prakSync.courseById('pemob');
        final meeting = PrakMeeting(
          number: meetingNum,
          module: 'Pertemuan $meetingNum • Pengamanan',
          date: '14 Des 2026',
          status: PrakAttend.hadir,
          kuisTitle: 'Pre-Test Pertemuan $meetingNum',
          kuisMinutes: 10,
        );

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanKuisPage(
              nav: nav,
              course: course,
              meeting: meeting,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Intro menampilkan informasi pengamanan aktif
        expect(find.textContaining('Pengamanan Aktif'), findsOneWidget);
        expect(find.text('Mulai Kuis'), findsOneWidget);

        // Mulai Kuis
        await scrollToCenter(tester, find.text('Mulai Kuis'));
        await tester.tap(find.text('Mulai Kuis'));
        await tester.pumpAndSettle();

        // Mode Ujian aktif (Tanya Gyro disembunyikan) & status pengamanan 0/3
        expect(find.byKey(const Key('topbar_exam_guard_pill')), findsOneWidget);
        expect(find.text('Tanya Gyro'), findsNothing);
        expect(find.text('0/3'), findsOneWidget);

        // Pilih jawaban soal 1 ("Column" = indeks 1, benar)
        await scrollToCenter(tester, find.text('Column'));
        await tester.tap(find.text('Column'));
        await tester.pump();

        // Keluar aplikasi 1x dengan siklus penuh inactive -> hidden -> paused -> resumed
        // Harus dihitung tepat 1 pelanggaran (tidak double-count)
        await leaveAndReturn(tester, fullCycle: true);
        expect(
          find.byKey(const Key('attempt_violation_warning_dialog')),
          findsOneWidget,
        );
        expect(find.text('Peringatan 1 dari 3'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('attempt_violation_continue_btn')));
        await tester.pumpAndSettle();
        expect(find.text('1/3'), findsOneWidget);

        // Keluar aplikasi 2x -> Peringatan Terakhir 2/3
        await leaveAndReturn(tester);
        expect(
          find.byKey(const Key('attempt_violation_warning_dialog')),
          findsOneWidget,
        );
        expect(find.text('Peringatan Terakhir • 2/3'), findsOneWidget);

        await tester.tap(find.byKey(const Key('attempt_violation_continue_btn')));
        await tester.pumpAndSettle();
        expect(find.text('2/3'), findsOneWidget);

        // Keluar aplikasi 3x -> otomatis selesai & kumpulkan!
        await leaveAndReturn(tester);
        expect(
          find.byKey(const Key('attempt_auto_submitted_dialog')),
          findsOneWidget,
        );
        expect(find.text('Kuis Dihentikan & Dikumpulkan'), findsOneWidget);

        // Tutup dialog -> masuk ke halaman Hasil Kuis
        await tester.tap(find.byKey(const Key('attempt_auto_submitted_ok_btn')));
        await tester.pumpAndSettle();

        expect(find.text('Pre-Test Selesai'), findsOneWidget);
        expect(
          find.textContaining('dihentikan dan dikumpulkan otomatis'),
          findsOneWidget,
        );

        final saved = prakSync.quizAttemptFor(
          'pemob',
          meetingNum,
          AuthController.instance.userIdentifier,
        );
        expect(saved, isNotNull);
        expect(saved!.violationCount, 3);
        expect(saved.autoSubmittedByViolation, isTrue);
        expect(saved.answers[0], 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'UTS Pilihan Ganda: 3x keluar aplikasi otomatis kumpulkan dan tampilkan hasil',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uts-guard-1', kind: ExamKind.uts);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianPilganPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('Pengamanan Aktif'), findsOneWidget);

        await scrollToCenter(tester, find.text('Mulai Kerjakan UTS'));
        await tester.tap(find.text('Mulai Kerjakan UTS'));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('topbar_exam_guard_pill')), findsOneWidget);
        expect(find.text('0/3'), findsOneWidget);

        // Jawab soal 1
        await scrollToCenter(tester, find.text('Column'));
        await tester.tap(find.text('Column'));
        await tester.pump();

        // Pelanggaran 1/3
        await leaveAndReturn(tester);
        expect(find.text('Peringatan 1 dari 3'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_violation_continue_btn')));
        await tester.pumpAndSettle();

        // Pelanggaran 2/3
        await leaveAndReturn(tester);
        expect(find.text('Peringatan Terakhir • 2/3'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_violation_continue_btn')));
        await tester.pumpAndSettle();

        // Pelanggaran 3/3 -> auto-submit
        await leaveAndReturn(tester);
        expect(find.text('UTS Dihentikan & Dikumpulkan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_auto_submitted_ok_btn')));
        await tester.pumpAndSettle();

        expect(find.text('UTS Selesai'), findsOneWidget);
        expect(
          find.textContaining('UTS dihentikan dan dikumpulkan otomatis'),
          findsOneWidget,
        );

        final sub = ExamSyncService.instance.submissionForStudent(
          exam.id,
          AuthController.instance.userIdentifier,
        );
        expect(sub, isNotNull);
        expect(sub!.violationCount, 3);
        expect(sub.autoSubmittedByViolation, isTrue);
        expect(sub.correctCount, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'UAS Pilihan Ganda: 3x keluar aplikasi otomatis kumpulkan dengan label UAS',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uas-guard-1', kind: ExamKind.uas);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianPilganPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await scrollToCenter(tester, find.text('Mulai Kerjakan UAS'));
        await tester.tap(find.text('Mulai Kerjakan UAS'));
        await tester.pumpAndSettle();

        for (var k = 0; k < 2; k++) {
          await leaveAndReturn(tester);
          await tester.tap(
            find.byKey(const Key('attempt_violation_continue_btn')),
          );
          await tester.pumpAndSettle();
        }

        await leaveAndReturn(tester);
        expect(find.text('UAS Dihentikan & Dikumpulkan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_auto_submitted_ok_btn')));
        await tester.pumpAndSettle();

        expect(find.text('UAS Selesai'), findsOneWidget);
        final sub = ExamSyncService.instance.submissionForStudent(
          exam.id,
          AuthController.instance.userIdentifier,
        );
        expect(sub, isNotNull);
        expect(sub!.violationCount, 3);
        expect(sub.autoSubmittedByViolation, isTrue);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets('Layar dijaga menyala selama pengerjaan UTS', (tester) async {
      tester.view.physicalSize = const Size(390 * 2, 844 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(tester.view.reset);
      final layar = <Object?>[];
      const channel = MethodChannel('com.example.itlg_mobile/config');
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (
        call,
      ) async {
        if (call.method == 'keepScreenOn') layar.add(call.arguments);
        return null;
      });
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          channel,
          null,
        ),
      );

      final exam = makeExam(id: 'test-uts-layar-1', kind: ExamKind.uts);
      await ExamSyncService.instance.saveExamFromAslab(exam);
      await tester.pumpWidget(
        wrapApp(
          (nav) => PraktikanUjianPilganPage(
            nav: nav,
            course: PraktikumSyncService.instance.courseById('pemob'),
            exam: exam,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(layar, isEmpty);
      await scrollToCenter(tester, find.text('Mulai Kerjakan UTS'));
      await tester.tap(find.text('Mulai Kerjakan UTS'));
      await tester.pumpAndSettle();
      expect(layar, [true]);
      await tester.pumpWidget(const SizedBox());
      expect(layar, [true, false]);
    });

    testWidgets(
      'Status inactive singkat (< 2 detik) tidak dianggap pelanggaran, >= 2 detik dihitung 1x',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uts-inactive-1', kind: ExamKind.uts);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianPilganPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await scrollToCenter(tester, find.text('Mulai Kerjakan UTS'));
        await tester.tap(find.text('Mulai Kerjakan UTS'));
        await tester.pumpAndSettle();

        // Gangguan singkat 500ms (mis. tarik notifikasi) -> bukan pelanggaran
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump(const Duration(milliseconds: 500));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(find.text('0/3'), findsOneWidget);
        expect(
          find.byKey(const Key('attempt_violation_warning_dialog')),
          findsNothing,
        );

        // Split-screen / floating app selama 2,5 detik -> dihitung 1 pelanggaran
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
        await tester.pump(const Duration(milliseconds: 2500));
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('attempt_violation_warning_dialog')),
          findsOneWidget,
        );
        expect(find.text('Peringatan 1 dari 3'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'Anti-bypass kill app: pelanggaran 2x yang tersimpan dilanjutkan & ke-3 langsung kumpulkan',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uts-persist-1', kind: ExamKind.uts);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');
        final key =
            'pengerjaan.${AuthController.instance.userIdentifier}.ujian:${exam.id}';

        SharedPreferences.setMockInitialValues({
          key: jsonEncode({
            'started': DateTime.now()
                .subtract(const Duration(minutes: 2))
                .millisecondsSinceEpoch,
            'answers': {'0': 1},
            'violations': 2,
            'pendingNotice': false,
          }),
        });

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianPilganPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Langsung lanjut di status 2/3
        expect(find.text('2/3'), findsOneWidget);

        // Keluar 1x lagi -> langsung capai 3/3 & kumpulkan otomatis
        await leaveAndReturn(tester);
        expect(find.text('UTS Dihentikan & Dikumpulkan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_auto_submitted_ok_btn')));
        await tester.pumpAndSettle();

        final sub = ExamSyncService.instance.submissionForStudent(
          exam.id,
          AuthController.instance.userIdentifier,
        );
        expect(sub, isNotNull);
        expect(sub!.violationCount, 3);
        expect(sub.autoSubmittedByViolation, isTrue);
        expect(sub.answers[0], 1);
      },
    );

    testWidgets(
      'Anti-bypass kill app di pelanggaran ke-3: buka ulang langsung dikumpulkan otomatis',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uts-persist-3', kind: ExamKind.uts);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');
        final key =
            'pengerjaan.${AuthController.instance.userIdentifier}.ujian:${exam.id}';

        SharedPreferences.setMockInitialValues({
          key: jsonEncode({
            'started': DateTime.now()
                .subtract(const Duration(minutes: 2))
                .millisecondsSinceEpoch,
            'answers': {'0': 1, '1': 1},
            'violations': 3,
            'pendingNotice': true,
          }),
        });

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianPilganPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('UTS Dihentikan & Dikumpulkan'), findsOneWidget);
        await tester.tap(find.byKey(const Key('attempt_auto_submitted_ok_btn')));
        await tester.pumpAndSettle();

        expect(find.text('UTS Selesai'), findsOneWidget);
        final sub = ExamSyncService.instance.submissionForStudent(
          exam.id,
          AuthController.instance.userIdentifier,
        );
        expect(sub, isNotNull);
        expect(sub!.violationCount, 3);
        expect(sub.autoSubmittedByViolation, isTrue);
        expect(sub.correctCount, 2);
      },
    );

    testWidgets(
      'Tombol kembali saat mengerjakan soal: batal tidak menambah pelanggaran, keluar mencatat pelanggaran',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(id: 'test-uts-back-1', kind: ExamKind.uts);
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) {
                final nav = PraktikanNav(
                  store: PraktikanStore(),
                  goTab: (_) {},
                  rootContext: () => context,
                );
                return Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => PraktikanUjianPilganPage(
                            nav: nav,
                            course: course,
                            exam: exam,
                          ),
                        ),
                      ),
                      child: const Text('Buka Ujian'),
                    ),
                  ),
                );
              },
            ),
          ),
        );

        await tester.tap(find.text('Buka Ujian'));
        await tester.pumpAndSettle();

        await scrollToCenter(tester, find.text('Mulai Kerjakan UTS'));
        await tester.tap(find.text('Mulai Kerjakan UTS'));
        await tester.pumpAndSettle();

        // Tekan tombol back -> batal ("Lanjutkan") -> tetap 0/3
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('Keluar dari UTS?'), findsOneWidget);
        expect(find.textContaining('pelanggaran (1/3)'), findsOneWidget);

        await tester.tap(find.text('Lanjutkan'));
        await tester.pumpAndSettle();
        expect(find.text('0/3'), findsOneWidget);

        // Tekan tombol back -> konfirmasi "Tetap Keluar" -> tercatat 1 pelanggaran
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tetap Keluar'));
        await tester.pumpAndSettle();

        // Kembali ke halaman pembuka & pelanggaran 1 tersimpan di SharedPreferences
        expect(find.text('Buka Ujian'), findsOneWidget);
        final prefs = await SharedPreferences.getInstance();
        final raw = prefs.getString(
          'pengerjaan.${AuthController.instance.userIdentifier}.ujian:${exam.id}',
        );
        expect(raw, isNotNull);
        final map = jsonDecode(raw!) as Map<String, dynamic>;
        expect(map['violations'], 1);
      },
    );

    testWidgets(
      'Ujian Project (bukan soal): keluar aplikasi tidak memicu peringatan maupun auto-submit',
      (tester) async {
        tester.view.physicalSize = const Size(390 * 2, 844 * 2);
        tester.view.devicePixelRatio = 2.0;
        addTearDown(tester.view.reset);

        final exam = makeExam(
          id: 'test-project-noguard-1',
          kind: ExamKind.uas,
          type: ExamType.project,
        );
        await ExamSyncService.instance.saveExamFromAslab(exam);
        final course = PraktikumSyncService.instance.courseById('pemob');

        await tester.pumpWidget(
          wrapApp(
            (nav) => PraktikanUjianProjectPage(
              nav: nav,
              course: course,
              exam: exam,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tidak ada Mode Ujian lock ataupun banner pengamanan
        expect(find.byKey(const Key('topbar_exam_guard_pill')), findsNothing);
        expect(find.byKey(const Key('attempt_guard_banner')), findsNothing);

        // Keluar aplikasi 4 kali (mis. buka GitHub/Figma/File Manager)
        for (var k = 0; k < 4; k++) {
          await leaveAndReturn(tester, fullCycle: true);
        }

        expect(
          find.byKey(const Key('attempt_violation_warning_dialog')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('attempt_auto_submitted_dialog')),
          findsNothing,
        );
        expect(
          ExamSyncService.instance.submissionForStudent(
            exam.id,
            AuthController.instance.userIdentifier,
          ),
          isNull,
        );
        expect(tester.takeException(), isNull);
      },
    );
  });
}
