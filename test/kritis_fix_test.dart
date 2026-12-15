import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/core/services/answer_keys.dart';
import 'package:itlg_mobile/core/services/exam_sync_service.dart';
import 'package:itlg_mobile/core/services/file_upload_service.dart';
import 'package:itlg_mobile/core/services/praktikum_sync_service.dart';
import 'package:itlg_mobile/core/services/shift_sync_service.dart';
import 'package:itlg_mobile/features/praktikan/praktikan_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Kode akses asisten', () {
    // 13 Des 2026 08:00 WIB.
    final made = DateTime.utc(2026, 12, 13, 1);
    bool expiredAt(DateTime now, {DateTime? madeAt, String until = '17:00 WIB'}) =>
        ShiftSyncService.isCodeExpiredAt(
            now: now, madeAt: madeAt ?? made, validUntil: until);

    test('berlaku sampai jam yang tertulis, dalam WIB', () {
      expect(expiredAt(DateTime.utc(2026, 12, 13, 3, 30)), isFalse); // 10:30 WIB
      expect(expiredAt(DateTime.utc(2026, 12, 13, 9, 59)), isFalse); // 16:59 WIB
      expect(expiredAt(DateTime.utc(2026, 12, 13, 10, 1)), isTrue); // 17:01 WIB
    });

    test('kode kemarin dan kode tanpa waktu pembuatan dianggap kedaluwarsa', () {
      expect(expiredAt(DateTime.utc(2026, 12, 13, 17, 30), until: '23:59 WIB'),
          isTrue); // 14 Des 00:30 WIB
      expect(
        ShiftSyncService.isCodeExpiredAt(
            now: made, madeAt: null, validUntil: '17:00 WIB'),
        isTrue,
      );
    });
  });

  test('soal kuis tiap pertemuan terpisah', () async {
    final sync = PraktikumSyncService.instance;
    final bawaan = sync.questionsForMeeting('pemob', 4).first.text;
    PrakQuestion q(String t) => PrakQuestion(t, const ['a', 'b', 'c', 'd'], 0);

    await sync.saveQuizQuestionsFromAslab(
        courseId: 'pemob', meetingNumber: 5, questions: [q('lima'), q('lima b')]);
    await sync.saveQuizQuestionsFromAslab(
        courseId: 'pemob', meetingNumber: 6, questions: [q('enam')]);

    expect(sync.questionsForMeeting('pemob', 5).map((e) => e.text),
        ['lima', 'lima b']);
    expect(sync.questionsForMeeting('pemob', 6).map((e) => e.text), ['enam']);
    expect(sync.questionsForMeeting('pemob', 4).first.text, bawaan);
  });

  group('Pencarian berkas di folder', () {
    test('hanya mencocokkan <milidetik>_<nama>, terbaru lebih dulu', () {
      expect(
        FileUploadService.pickObjectName(
            ['9_revisi_laporan.pdf', '3_laporan.pdf', '1_laporan.pdf'],
            'laporan.pdf'),
        '3_laporan.pdf',
      );
    });

    test('folder bersama: nama yang dimiliki lebih dari satu orang tidak ditebak',
        () {
      const names = ['3_laporan.pdf', '1_laporan.pdf'];
      expect(
          FileUploadService.pickObjectName(names, 'laporan.pdf',
              onlyIfSingle: true),
          isNull);
      expect(
          FileUploadService.pickObjectName(['1_laporan.pdf'], 'laporan.pdf',
              onlyIfSingle: true),
          '1_laporan.pdf');
    });
  });

  group('Kunci jawaban dari server', () {
    final keys = AnswerKeys.fromJson({
      'kuis:pemob:5': {'0': 1, '1': 0},
      'ujian:pemob-uts': {'0': 2},
    });
    Map<String, dynamic> examJson({int? answer}) => {
          'id': 'pemob-uts',
          'course_id': 'pemob',
          'exam_kind': 'uts',
          'exam_type': 'pilgan',
          'title': 'UTS',
          'questions_json': [
            {
              'text': 'Soal',
              'options': ['a', 'b', 'c', 'd'],
              if (answer != null) 'answer': answer,
            },
          ],
        };

    test('dicari per kuis dan per ujian', () {
      expect(keys.quiz('pemob', 5, 1), 0);
      expect(keys.quiz('pemob', 6, 0), isNull);
      expect(keys.exam('pemob-uts', 0), 2);
      expect(AnswerKeys.fromJson(null).exam('pemob-uts', 0), isNull);
    });

    test('soal ujian memakai kunci terpisah, atau kunci lama di soalnya', () {
      final baru = PraktikumExamRecord.fromJson(examJson(), keys: keys);
      expect(baru.questions.single.answer, 2);
      final lama = PraktikumExamRecord.fromJson(examJson(answer: 3));
      expect(lama.questions.single.answer, 3);
    });

    test('kunci yang belum dibuka tidak ditebak dan tidak dikirim balik', () {
      final exam = PraktikumExamRecord.fromJson(examJson());
      final q = exam.questions.single;
      expect(q.hasKey, isFalse);
      expect(q.keyLabel, 'belum tersedia');
      final sent = exam.toDbJson()['questions_json'] as List;
      expect((sent.single as Map).containsKey('answer'), isFalse);
    });
  });
}
