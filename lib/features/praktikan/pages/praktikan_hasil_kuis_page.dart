import 'package:flutter/material.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_timed_attempt.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Hasil Kuis Praktikan.
class PraktikanHasilKuisPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse? course;
  final PrakMeeting? meeting;

  const PraktikanHasilKuisPage({
    super.key,
    required this.nav,
    this.course,
    this.meeting,
  });

  @override
  State<PraktikanHasilKuisPage> createState() => _PraktikanHasilKuisPageState();
}

class _PraktikanHasilKuisPageState extends State<PraktikanHasilKuisPage> {
  static const List<String> _letters = ['A', 'B', 'C', 'D'];

  /// Bottom sheet Pembahasan Kuis (Praktikan).
  void _showPembahasanSheet({
    required String kuisTitle,
    required List<PrakQuestion> questions,
    required KuisAttemptRecord attempt,
    required int score,
    required int correct,
  }) {
    final total = questions.length;
    final lulus = score >= 70;
    labShowCustomSheet<void>(
      context,
      title: 'Pembahasan Kuis • Jawaban Kamu',
      subtitle:
          '$kuisTitle • Skor $score • $correct dari $total benar • ${lulus ? 'Lulus' : 'Remedial'}',
      child: LabColumn(
        gap: 8,
        children: [
          for (var i = 0; i < total; i++)
            () {
              final q = questions[i];
              final keyLetter = q.hasKey ? _letters[q.answer] : '-';
              final picked = attempt.answers[i];
              final isOk = picked != null && picked == q.answer;
              final ansSub = picked == null
                  ? 'Tidak dijawab • Kunci $keyLetter'
                  : 'Jawaban ${_letters[picked.clamp(0, _letters.length - 1)]} • Kunci $keyLetter';
              return NeuListItem(
                flat: true,
                leading: Container(
                  width: 36,
                  height: 36,
                  alignment: Alignment.center,
                  decoration: PrakNeu.recessedBox(
                    radius: 10,
                    color: PrakNeu.canvas,
                  ),
                  child: LabIcon(
                    isOk ? 'circle_check' : 'cross',
                    size: 18,
                    color: isOk ? LabColors.green : ItlgColors.primary,
                  ),
                ),
                title: 'Soal ${i + 1} • ${q.text}',
                subtitle: ansSub,
                titleSize: 12,
                trailing: isOk
                    ? const LabChip.live('Benar')
                    : const LabChip.danger('Salah'),
              );
            }(),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Menampilkan $total dari $total soal • geser ke bawah untuk melihat sisanya',
              style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sync = PraktikumSyncService.instance;
    final c = widget.course ?? sync.courses.first;
    final mNum = widget.meeting?.number ?? 4;
    final questions = sync.questionsForMeeting(c.id, mNum);
    final attempt = sync.quizAttemptFor(
      c.id,
      mNum,
      AuthController.instance.userIdentifier,
    );

    if (attempt == null) {
      return NeuSubPage(
        onLogoTap: widget.nav.home,
        children: const [
          LabTitle(
            title: 'Hasil Kuis',
            subtitle: 'Kamu belum mengerjakan kuis pertemuan ini.',
          ),
        ],
      );
    }

    final review = <(String, bool)>[];
    for (var i = 0; i < questions.length; i++) {
      final q = questions[i];
      final picked = attempt.answers[i];
      if (picked == null) {
        review.add(('Belum dijawab • Jawaban benar: ${q.keyLabel}', false));
      } else if (picked == q.answer) {
        review.add((
          'Jawaban anda: ${_letters[picked]} • ${q.options[picked]}',
          true,
        ));
      } else {
        review.add((
          'Jawaban anda: ${_letters[picked]} • Jawaban benar: ${q.keyLabel}',
          false,
        ));
      }
    }

    final score = attempt.score;
    final correct = attempt.correctCount;
    final wrong = attempt.wrongCount;
    final timeStr = prakClock(attempt.durationSeconds);
    final shown = review.length < 4 ? review.length : 4;
    final kuisTitle = (widget.meeting?.kuisTitle.isNotEmpty ?? false)
        ? widget.meeting!.kuisTitle
        : (widget.meeting != null
              ? 'Kuis ${widget.meeting!.module.replaceFirst(' • ', ' : ')}'
              : 'Pre-Test Modul $mNum');

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
          decoration: PrakNeu.card(radius: 24),
          child: Column(
            children: [
              const PrakIconWell('trophy'),
              const SizedBox(height: 13),
              Text(
                'Pre-Test Selesai',
                textAlign: TextAlign.center,
                style: labText(22, w: kBold),
              ),
              const SizedBox(height: 4),
              Text(
                (widget.meeting?.kuisTitle.isNotEmpty ?? false)
                    ? widget.meeting!.kuisTitle
                    : (widget.meeting != null
                          ? 'Kuis ${widget.meeting!.module.replaceFirst(' • ', ' : ')}'
                          : 'Kuis Modul $mNum : ${c.modulTitle}'),
                textAlign: TextAlign.center,
                style: labText(14, c: ItlgColors.textMuted),
              ),
              const SizedBox(height: 13),
              PrakBigScore('$score'),
              const SizedBox(height: 13),
              NeuStatRow(
                stats: [
                  NeuStat(icon: 'check', label: 'Benar', value: '$correct'),
                  NeuStat(icon: 'cross', label: 'Salah', value: '$wrong'),
                  NeuStat(icon: 'clock', label: 'Waktu', value: timeStr),
                ],
              ),
            ],
          ),
        ),
        if (attempt.violationCount > 0 || attempt.autoSubmittedByViolation)
          AttemptViolationResultNotice(
            attemptLabel: 'Kuis',
            violationCount: attempt.violationCount,
            autoSubmittedByViolation: attempt.autoSubmittedByViolation,
          ),
        NeuCard(
          children: [
            PrakSpaceRow(
              left: const LabSectionTitle(
                icon: 'clipboard',
                text: 'Pembahasan',
              ),
              right: PrakSideLink(
                'Lihat Semua',
                onTap: () => _showPembahasanSheet(
                  kuisTitle: kuisTitle,
                  questions: questions,
                  attempt: attempt,
                  score: score,
                  correct: correct,
                ),
              ),
            ),
            LabColumn(
              gap: 8,
              children: [
                for (var i = 0; i < shown; i++)
                  NeuListItem(
                    flat: true,
                    leading: PrakNumberTile('${i + 1}'),
                    title: 'Soal ${i + 1}',
                    subtitle: review[i].$1,
                    titleSize: 12,
                    trailing: review[i].$2
                        ? const LabIcon(
                            'circle_check',
                            size: 18,
                            color: LabColors.green,
                          )
                        : const LabIcon(
                            'cross',
                            size: 18,
                            color: ItlgColors.primary,
                          ),
                    onTap: () => _showPembahasanSheet(
                      kuisTitle: kuisTitle,
                      questions: questions,
                      attempt: attempt,
                      score: score,
                      correct: correct,
                    ),
                  ),
              ],
            ),
          ],
        ),
        ListenableBuilder(
          listenable: NilaiSyncService.instance,
          builder: (_, __) {
            final bobot = NilaiSyncService.instance.weightsFor(c.id).kuis;
            return PrakNotice.info(
              icon: 'info',
              text: bobot > 0
                  ? 'Rata-rata kuis bernilai $bobot% dari nilai akhir.'
                  : 'Nilai kuis tidak masuk ke nilai akhir.',
            );
          },
        ),
        LabPrimaryButton(
          icon: 'book_open',
          label: 'Lanjut ke Materi Modul $mNum',
          large: true,
          onTap: () => widget.nav.detailMateri(
            context,
            course: c,
            meeting: widget.meeting,
            replace: true,
          ),
        ),
      ],
    );
  }
}
