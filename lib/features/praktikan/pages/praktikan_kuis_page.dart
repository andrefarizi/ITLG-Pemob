import 'package:flutter/material.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../widgets/praktikan_timed_attempt.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Kuis Pre-Test Praktikan.
class PraktikanKuisPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse? course;
  final PrakMeeting? meeting;

  const PraktikanKuisPage({
    super.key,
    required this.nav,
    this.course,
    this.meeting,
  });

  @override
  State<PraktikanKuisPage> createState() => _PraktikanKuisPageState();
}

class _PraktikanKuisPageState extends State<PraktikanKuisPage>
    with TimedAttempt {
  static const List<String> _letters = ['A', 'B', 'C', 'D'];
  final PraktikumSyncService _sync = PraktikumSyncService.instance;

  PrakCourse get _course => widget.course ?? _sync.courses.first;
  int get _meetingNumber => widget.meeting?.number ?? 4;
  List<PrakQuestion> get _questions =>
      _sync.questionsForMeeting(_course.id, _meetingNumber);

  String get _title => (widget.meeting?.kuisTitle.isNotEmpty ?? false)
      ? widget.meeting!.kuisTitle
      : (widget.meeting != null
            ? 'Kuis ${widget.meeting!.module.replaceFirst(' • ', ' :\n')}'
            : 'Kuis Modul $_meetingNumber :\n${_course.modulTitle}');

  @override
  String get attemptRef => 'kuis:${_course.id}:$_meetingNumber';
  @override
  String get attemptLabel => 'Kuis';
  @override
  int get durationSeconds =>
      (_sync.meetingFor(_course.id, _meetingNumber)?.kuisMinutes ?? 10) * 60;

  @override
  void initState() {
    super.initState();
    final done = _sync.quizAttemptFor(
      _course.id,
      _meetingNumber,
      AuthController.instance.userIdentifier,
    );
    if (done == null) {
      resumeAttempt();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => _openResult());
    }
  }

  void _openResult() {
    if (!mounted) return;
    widget.nav.hasilKuis(
      context,
      course: _course,
      meeting: widget.meeting,
      replace: true,
    );
  }

  @override
  Future<void> sendAttempt(int elapsedSeconds) async {
    final auth = AuthController.instance;
    await _sync.submitKuisAttempt(
      courseId: _course.id,
      meetingNumber: _meetingNumber,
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
    if (auto && lastSubmitReason == AttemptSubmitReason.timeUp) {
      labToast(context, 'Waktu habis. Jawaban kuis dikumpulkan.');
    }
    _openResult();
  }

  Future<void> _home() async {
    if (await confirmLeave()) widget.nav.home();
  }

  void _start() {
    if (NilaiSyncService.instance.isCourseValidated(_course.id)) {
      labToast(
        context,
        'Nilai praktikum ini sudah divalidasi dosen, kuis tidak bisa dikerjakan lagi.',
      );
      return;
    }
    startAttempt();
  }

  void _prev() {
    if (index > 0) goToQuestion(index - 1);
  }

  Future<void> _next() async => index < _questions.length - 1
      ? goToQuestion(index + 1)
      : finishAttempt(_questions.length);

  Widget _intro(int total) => NeuSubPage(
    onLogoTap: widget.nav.home,
    children: [
      NeuCard(
        children: [
          const Align(
            alignment: Alignment.centerLeft,
            child: LabTag.blue('Pre-Test'),
          ),
          LabOverline(overline: 'Praktikum ${_course.name}', title: _title),
          NeuStatRow(
            stats: [
              NeuStat(
                icon: 'clipboard',
                label: 'Jumlah Soal',
                value: '$total Soal',
              ),
              NeuStat(
                icon: 'clock',
                label: 'Durasi',
                value: '${durationSeconds ~/ 60} Menit',
              ),
            ],
          ),
        ],
      ),
      const PrakNotice.info(
        icon: 'info',
        text:
            'Waktu terus berjalan setelah Mulai ditekan. Hanya bisa dikerjakan 1 kali.',
      ),
      AttemptGuardIntroNotice(maxViolations: maxViolations),
      if (attemptLoaded)
        total == 0
            ? const PrakDisabledButton('Soal Belum Tersedia')
            : LabPrimaryButton(
                icon: 'arrow_right',
                label: 'Mulai Kuis',
                large: true,
                onTap: _start,
              ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final questions = _questions;
    final total = questions.length;
    if (!attemptStarted || total == 0) return _intro(total);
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
                left: const Align(
                  alignment: Alignment.centerLeft,
                  child: LabTag.blue('Pre-Test'),
                ),
                right: PrakTimerPill(prakClock(secondsLeft)),
              ),
              LabOverline(overline: 'Praktikum ${_course.name}', title: _title),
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
                    _AnswerOption(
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
                flex: 183,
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
                flex: 175,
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
                    _NumberDot(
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
}

/// Pilihan jawaban: recessed lembut, atau merah muda bergaris merah bila dipilih.
class _AnswerOption extends StatelessWidget {
  final String letter;
  final String text;
  final bool selected;
  final VoidCallback onTap;

  const _AnswerOption({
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
          vertical: selected ? 12 : 12,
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

/// Bulatan nomor soal.
class _NumberDot extends StatelessWidget {
  final int number;
  final bool current;
  final bool answered;
  final VoidCallback onTap;

  const _NumberDot({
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
