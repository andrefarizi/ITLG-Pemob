import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/exam_sync_service.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ExamSyncService & UTS/UAS flow', () {
    test('examsForCourse selalu mengurutkan UTS terlebih dahulu lalu UAS',
        () async {
      final sync = ExamSyncService.instance;
      final now = DateTime.now();

      final uas = PraktikumExamRecord(
        id: PraktikumExamRecord.buildId('pemob', ExamKind.uas),
        courseId: 'pemob',
        kind: ExamKind.uas,
        type: ExamType.project,
        title: 'UAS Project Pemrograman Mobile',
        description: 'Buat aplikasi Flutter lengkap.',
        openAt: now.subtract(const Duration(hours: 1)),
        closeAt: now.add(const Duration(days: 5)),
        maxFiles: 3,
        maxFileSizeMb: 15,
        allowedExtensions: const ['pdf', 'zip'],
        allowProjectLinks: true,
        createdAt: now,
        updatedAt: now,
      );

      final uts = PraktikumExamRecord(
        id: PraktikumExamRecord.buildId('pemob', ExamKind.uts),
        courseId: 'pemob',
        kind: ExamKind.uts,
        type: ExamType.pilgan,
        title: 'UTS Pilihan Ganda Pemrograman Mobile',
        description: 'Jawab semua soal.',
        openAt: now.subtract(const Duration(hours: 2)),
        closeAt: now.add(const Duration(days: 2)),
        durationMinutes: 60,
        questions: const [
          PrakQuestion('Widget immutable di Flutter?',
              ['StatefulWidget', 'StatelessWidget', 'Container', 'Column'], 1),
          PrakQuestion('Bahasa pemrograman Flutter?',
              ['Dart', 'Kotlin', 'Swift', 'Java'], 0),
        ],
        createdAt: now,
        updatedAt: now,
      );

      // Simpan UAS lebih dulu, baru UTS
      await sync.saveExamFromAslab(uas);
      await sync.saveExamFromAslab(uts);

      final list = sync.examsForCourse('pemob');
      expect(list.length, 2);
      expect(list[0].kind, ExamKind.uts);
      expect(list[1].kind, ExamKind.uas);
      expect(list[0].isOpenNow, isTrue);

      // Submit Pilihan Ganda
      final pilganSub = await sync.submitPilganExam(
        exam: uts,
        userIdentifier: '241402105',
        userName: 'Andre Al Farizi Sebayang',
        answers: const {0: 1, 1: 0},
        durationSeconds: 120,
      );
      expect(pilganSub.score, 100);
      expect(pilganSub.correctCount, 2);
      expect(pilganSub.wrongCount, 0);
      expect(pilganSub.isGraded, isTrue);

      // Submit & Nilai Project
      final projSub = await sync.submitProjectExam(
        exam: uas,
        userIdentifier: '241402105',
        userName: 'Andre Al Farizi Sebayang',
        projectName: 'Aplikasi Kasir Flutter',
        files: const [PrakFile('project.zip', 'ZIP • 4 MB')],
        githubUrl: 'https://github.com/example/kasir',
        figmaUrl: 'https://figma.com/file/xyz',
        note: 'Sudah lengkap dengan README',
      );
      expect(projSub.isGraded, isFalse);
      expect(projSub.githubUrl, 'https://github.com/example/kasir');
      expect(projSub.figmaUrl, 'https://figma.com/file/xyz');

      await sync.gradeProjectSubmission(
        exam: uas,
        userIdentifier: '241402105',
        userName: 'Andre Al Farizi Sebayang',
        score: 92,
        feedback: 'Implementasi dan UI sangat baik!',
      );
      final graded = sync.submissionForStudent(uas.id, '241402105');
      expect(graded?.isGraded, isTrue);
      expect(graded?.score, 92);
      expect(graded?.feedback, 'Implementasi dan UI sangat baik!');

      // Bersihkan state
      await sync.deleteExamFromAslab(uts.id);
      await sync.deleteExamFromAslab(uas.id);
      expect(sync.examsForCourse('pemob'), isEmpty);
    });

    test('ExamWindowStatus menghitung upcoming, open, dan closed dengan benar',
        () {
      final now = DateTime.now();
      final upcoming = PraktikumExamRecord(
        id: 'test-uts-1',
        courseId: 'desain',
        kind: ExamKind.uts,
        type: ExamType.pilgan,
        title: 'UTS',
        openAt: now.add(const Duration(hours: 2)),
        closeAt: now.add(const Duration(hours: 5)),
        createdAt: now,
        updatedAt: now,
      );
      final closed = PraktikumExamRecord(
        id: 'test-uts-2',
        courseId: 'desain',
        kind: ExamKind.uts,
        type: ExamType.pilgan,
        title: 'UTS',
        openAt: now.subtract(const Duration(hours: 5)),
        closeAt: now.subtract(const Duration(hours: 1)),
        createdAt: now,
        updatedAt: now,
      );

      expect(upcoming.windowStatus, ExamWindowStatus.upcoming);
      expect(closed.windowStatus, ExamWindowStatus.closed);
    });
  });
}
