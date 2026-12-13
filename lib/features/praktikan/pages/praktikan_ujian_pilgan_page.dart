import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../widgets/praktikan_timed_attempt.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman ujian pilihan ganda (UTS/UAS) praktikan.
class PraktikanUjianPilganPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse course;
  final PraktikumExamRecord exam;

  const PraktikanUjianPilganPage({
    super.key,
    required this.nav,
    required this.course,
    required this.exam,
  });

  @override
  State<PraktikanUjianPilganPage> createState() =>
      _PraktikanUjianPilganPageState();
}

class _PraktikanUjianPilganPageState extends State<PraktikanUjianPilganPage>
    with TimedAttempt {
  static const List<String> _letters = ['A', 'B', 'C', 'D'];

  final ExamSyncService _examSync = ExamSyncService.instance;
  PraktikumExamRecord get _exam =>
      _examSync.examById(widget.exam.id) ?? widget.exam;

  @override
  void initState() {
    super.initState();
    _examSync.addListener(_onChanged);
    _examSync.refreshFromBackend();
    if (_examSync.submissionForStudent(
          widget.exam.id,
          AuthController.instance.userIdentifier,
        ) ==
        null) {
      resumeAttempt();
    }
  }

  @override
  void dispose() {
    _examSync.removeListener(_onChanged);
    super.dispose();
  }

  @override
  String get attemptRef => 'ujian:${widget.exam.id}';
  @override
  String get attemptLabel => _exam.kind.shortLabel;
  @override
  int get durationSeconds => _exam.durationMinutes * 60;
  @override
  DateTime? get closesAt => _exam.closeAt;

  @override
  Future<void> sendAttempt(int elapsedSeconds) async {
    final auth = AuthController.instance;
    await _examSync.submitPilganExam(
      exam: _exam,
      userIdentifier: auth.userIdentifier,
      userName: auth.userName,
      answers: answers,
      durationSeconds: elapsedSeconds,
      violationCount: violationCount,
      autoSubmittedByViolation: autoSubmittedByViolation,
    );
  }

  @override
  void onAttemptSent({required bool auto}) {
    if (lastSubmitReason == AttemptSubmitReason.violationLimit) return;
    labToast(
      context,
      auto
          ? 'Waktu habis! Jawaban $attemptLabel otomatis dikumpulkan.'
          : '$attemptLabel berhasil dikumpulkan',
    );
  }

  Future<void> _home() async {
    if (await confirmLeave()) widget.nav.home();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _startExam() {
    final exam = _exam;
    if (!exam.isOpenNow) {
      labToast(
        context,
        exam.isUpcoming
            ? 'Ujian belum dibuka. Tunggu hingga jadwal pembukaan.'
            : 'Waktu pengerjaan ujian sudah ditutup.',
      );
      return;
    }
    if (NilaiSyncService.instance.isCourseValidated(exam.courseId)) {
      labToast(
        context,
        'Nilai praktikum ini sudah divalidasi dosen, ujian tidak bisa dikerjakan lagi.',
      );
      return;
    }
    if (exam.questions.isEmpty) {
      labToast(context, 'Soal ujian belum tersedia. Hubungi asisten lab.');
      return;
    }

    startAttempt();
  }

  void _prev() {
    if (index > 0) goToQuestion(index - 1);
  }

  Future<void> _next() async => index < _exam.questions.length - 1
      ? goToQuestion(index + 1)
      : finishAttempt(_exam.questions.length);

  void _showPembahasanSheet(
    PraktikumExamRecord exam,
    ExamSubmissionRecord sub,
  ) {
    final questions = exam.questions;
    final total = questions.length;
    final score = sub.score ?? 0;

    labShowCustomSheet<void>(
      context,
      title: 'Pembahasan ${exam.kind.shortLabel} • Jawaban Kamu',
      subtitle:
          '${exam.title} • Skor $score • ${sub.correctCount} dari $total benar • ${sub.isPassed ? 'Lulus' : 'Remedial'}',
      child: LabColumn(
        gap: 8,
        children: [
          for (var i = 0; i < total; i++)
            () {
              final q = questions[i];
              final picked = sub.answers[i];
              final isOk = picked != null && picked == q.answer;
              final ansSub = picked == null
                  ? 'Tidak dijawab • Kunci ${q.keyLabel}'
                  : 'Jawaban ${_letters[picked.clamp(0, 3)]} • Kunci ${q.keyLabel}';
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final exam = _exam;
    final userId = AuthController.instance.userIdentifier;
    final existing = _examSync.submissionForStudent(exam.id, userId);

    if (existing != null) {
      return _buildResultView(exam, existing);
    }
    if (attemptStarted && exam.questions.isNotEmpty) {
      return _buildQuizView(exam);
    }
    return _buildIntroView(exam);
  }

  Widget _buildIntroView(PraktikumExamRecord exam) {
    final status = exam.windowStatus;
    final now = DateTime.now();

    Widget notice;
    if (status == ExamWindowStatus.upcoming) {
      notice = PrakNotice.warn(
        icon: 'clock',
        text:
            'Dibuka ${ExamDateFormat.dateTime(exam.openAt)} (${ExamDateFormat.durationBetween(now, exam.openAt)} lagi).',
      );
    } else if (status == ExamWindowStatus.closed) {
      notice = PrakNotice.danger(
        icon: 'triangle_alert',
        text:
            'Waktu pengerjaan ${exam.kind.shortLabel} sudah ditutup pada ${ExamDateFormat.dateTime(exam.closeAt)}.',
      );
    } else {
      notice = PrakNotice.info(
        icon: 'clock',
        text:
            'Ditutup dalam ${ExamDateFormat.durationBetween(now, exam.closeAt)}.',
      );
    }

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        NeuCard(
          children: [
            PrakSpaceRow(
              left: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  LabTag.red(exam.kind.shortLabel),
                  LabTag.blue(exam.type.label),
                ],
              ),
              right: status == ExamWindowStatus.open
                  ? const LabChip.live('Berlangsung')
                  : (status == ExamWindowStatus.upcoming
                        ? const LabChip.warn('Belum Dibuka')
                        : const LabChip.idle('Ditutup')),
            ),
            LabOverline(
              overline:
                  'Praktikum ${widget.course.name} • ${widget.course.kelas}',
              title: exam.title,
            ),
            if (exam.description.isNotEmpty)
              Text(
                exam.description,
                style: labText(12, c: ItlgColors.textMuted),
              ),
            NeuStatRow(
              stats: [
                NeuStat(
                  icon: 'clipboard',
                  label: 'Jumlah Soal',
                  value: '${exam.questions.length} Soal',
                ),
                NeuStat(
                  icon: 'clock',
                  label: 'Durasi',
                  value: '${exam.durationMinutes} Menit',
                ),
              ],
            ),
            LabColumn(
              gap: 6,
              children: [
                LabMeta(
                  icon: 'calendar',
                  text: 'Dibuka: ${ExamDateFormat.dateTime(exam.openAt)}',
                ),
                LabMeta(
                  icon: 'clock',
                  text: 'Ditutup: ${ExamDateFormat.dateTime(exam.closeAt)}',
                  color: ItlgColors.primary,
                ),
              ],
            ),
          ],
        ),
        notice,
        const PrakNotice.info(
          icon: 'info',
          text:
              'Waktu terus berjalan setelah Mulai ditekan. Hanya bisa dikerjakan 1 kali.',
        ),
        AttemptGuardIntroNotice(maxViolations: maxViolations),
        if (exam.isOpenNow && attemptLoaded)
          LabPrimaryButton(
            icon: 'arrow_right',
            label: 'Mulai Kerjakan ${exam.kind.shortLabel}',
            large: true,
            onTap: _startExam,
          )
        else if (!exam.isOpenNow)
          PrakDisabledButton(
            exam.isUpcoming
                ? '${exam.kind.shortLabel} Belum Dibuka'
                : '${exam.kind.shortLabel} Ditutup',
          ),
      ],
    );
  }

  Widget _buildQuizView(PraktikumExamRecord exam) {
    final questions = exam.questions;
    final total = questions.length;
    final i = index.clamp(0, total - 1);
    final q = questions[i];
    final answered = answers.length;
    final percent = ((i + 1) * 100 / total).round();

    return attemptScope(
      NeuSubPage(
        onLogoTap: _home,
        examGuard: true,
        children: [
          NeuCard(
            children: [
              PrakSpaceRow(
                left: LabTag.red('${exam.kind.shortLabel} • Pilihan Ganda'),
                right: PrakTimerPill(prakClock(secondsLeft)),
              ),
              LabOverline(
                overline: 'Praktikum ${widget.course.name}',
                title: exam.title,
              ),
              NeuProgress(
                label: 'Soal ${i + 1} dari $total',
                value: '$percent%',
                fraction: (i + 1) / total,
                color: ItlgColors.primary,
              ),
              AttemptGuardBanner(
                violationCount: violationCount,
                maxViolations: maxViolations,
              ),
            ],
          ),
          NeuCard(
            children: [
              Text(
                'Soal ${i + 1}',
                style: labText(12, w: kBold, c: ItlgColors.primary),
              ),
              Text(q.text, style: labText(14, c: Colors.black)),
              LabColumn(
                gap: 10,
                children: [
                  for (var o = 0; o < q.options.length; o++)
                    _ExamAnswerOption(
                      letter: _letters[o],
                      text: q.options[o],
                      selected: answers[i] == o,
                      onTap: () => pickAnswer(o),
                    ),
                ],
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                flex: 180,
                child: Opacity(
                  opacity: i == 0 ? 0.4 : 1,
                  child: NeuOutlineButton(
                    icon: 'arrow_left',
                    label: 'Sebelumnya',
                    large: true,
                    onTap: i == 0 ? null : _prev,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 180,
                child: PrakTrailingButton(
                  label: submitting
                      ? 'Mengirim…'
                      : (timeUp || isViolationLocked || i == total - 1
                            ? 'Selesai'
                            : 'Selanjutnya'),
                  icon: 'arrow_right',
                  large: true,
                  onTap: (timeUp || isViolationLocked)
                      ? () => finishAttempt(total)
                      : _next,
                ),
              ),
            ],
          ),
          NeuCard(
            children: [
              PrakSpaceRow(
                left: const LabSectionTitle(
                  icon: 'grid',
                  text: 'Navigasi Soal',
                ),
                right: PrakSideLink('$answered terjawab'),
              ),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var n = 0; n < total; n++)
                    _ExamNumberDot(
                      number: n + 1,
                      current: n == i,
                      answered: answers.containsKey(n),
                      onTap: () => goToQuestion(n),
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildResultView(PraktikumExamRecord exam, ExamSubmissionRecord sub) {
    final questions = exam.questions;
    final score = sub.score ?? 0;
    final timeStr = prakClock(sub.durationSeconds);
    final shown = questions.length < 4 ? questions.length : 4;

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
                '${exam.kind.shortLabel} Selesai',
                textAlign: TextAlign.center,
                style: labText(22, w: kBold),
              ),
              const SizedBox(height: 4),
              Text(
                exam.title,
                textAlign: TextAlign.center,
                style: labText(14, c: ItlgColors.textMuted),
              ),
              const SizedBox(height: 13),
              PrakBigScore('$score'),
              const SizedBox(height: 13),
              NeuStatRow(
                stats: [
                  NeuStat(
                    icon: 'check',
                    label: 'Benar',
                    value: '${sub.correctCount}',
                  ),
                  NeuStat(
                    icon: 'cross',
                    label: 'Salah',
                    value: '${sub.wrongCount}',
                  ),
                  NeuStat(icon: 'clock', label: 'Waktu', value: timeStr),
                ],
              ),
            ],
          ),
        ),
        if (sub.violationCount > 0 || sub.autoSubmittedByViolation)
          AttemptViolationResultNotice(
            attemptLabel: exam.kind.shortLabel,
            violationCount: sub.violationCount,
            autoSubmittedByViolation: sub.autoSubmittedByViolation,
            maxViolations: maxViolations,
          ),
        if (!exam.isClosed)
          PrakNotice.info(
            icon: 'info',
            text:
                'Pembahasan dibuka setelah ${exam.kind.shortLabel} ditutup, ${ExamDateFormat.dateTime(exam.closeAt)}.',
          )
        else if (questions.isNotEmpty && questions.every((q) => q.hasKey))
          NeuCard(
            children: [
              PrakSpaceRow(
                left: const LabSectionTitle(
                  icon: 'clipboard',
                  text: 'Pembahasan Jawaban',
                ),
                right: PrakSideLink(
                  'Lihat Semua',
                  onTap: () => _showPembahasanSheet(exam, sub),
                ),
              ),
              LabColumn(
                gap: 8,
                children: [
                  for (var i = 0; i < shown; i++)
                    () {
                      final q = questions[i];
                      final picked = sub.answers[i];
                      final isOk = picked != null && picked == q.answer;
                      final keyStr = q.keyLabel;
                      final desc = picked == null
                          ? 'Tidak dijawab • Kunci: $keyStr'
                          : (isOk
                                ? 'Jawaban anda: ${_letters[picked.clamp(0, 3)]} • ${q.options[picked.clamp(0, 3)]}'
                                : 'Jawaban anda: ${_letters[picked.clamp(0, 3)]} • Kunci: $keyStr');
                      return NeuListItem(
                        flat: true,
                        leading: PrakNumberTile('${i + 1}'),
                        title: 'Soal ${i + 1}',
                        subtitle: desc,
                        titleSize: 12,
                        trailing: isOk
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
                        onTap: () => _showPembahasanSheet(exam, sub),
                      );
                    }(),
                ],
              ),
            ],
          ),
        LabPrimaryButton(
          icon: 'arrow_left',
          label: 'Kembali ke Detail Praktikum',
          large: true,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}

class _ExamAnswerOption extends StatelessWidget {
  final String letter;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _ExamAnswerOption({
    required this.letter,
    required this.text,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        padding: EdgeInsets.symmetric(
          horizontal: selected ? 12.5 : 14,
          vertical: 12,
        ),
        decoration: selected
            ? BoxDecoration(
                color: LabColors.tagRedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: ItlgColors.primary, width: 1.5),
              )
            : PrakNeu.subCard(radius: 12),
        child: Row(
          children: [
            selected
                ? Container(
                    width: 28,
                    height: 28,
                    alignment: Alignment.center,
                    decoration: const BoxDecoration(
                      color: ItlgColors.primary,
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      letter,
                      style: labText(12, w: kBold, c: Colors.white),
                    ),
                  )
                : NeuSubWell(
                    width: 28,
                    height: 28,
                    radius: 14,
                    child: Center(
                      child: Text(
                        letter,
                        style: labText(12, w: kBold, c: ItlgColors.text),
                      ),
                    ),
                  ),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: labText(14))),
          ],
        ),
      ),
    );
  }
}

class _ExamNumberDot extends StatelessWidget {
  final int number;
  final bool current;
  final bool answered;
  final VoidCallback onTap;

  const _ExamNumberDot({
    required this.number,
    required this.current,
    required this.answered,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = Text(
      '$number',
      style: labText(
        12,
        w: kBold,
        c: current
            ? Colors.white
            : (answered ? ItlgColors.primary : ItlgColors.textSubtle),
      ),
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: current || answered
          ? Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: current ? ItlgColors.primary : LabColors.tagRedBg,
                shape: BoxShape.circle,
              ),
              child: label,
            )
          : NeuSubWell(
              width: 28,
              height: 28,
              radius: 14,
              child: Center(child: label),
            ),
    );
  }
}
