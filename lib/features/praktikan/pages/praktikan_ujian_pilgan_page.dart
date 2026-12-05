import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Ujian (UTS / UAS) Tipe 1: Pilihan Ganda (ABC) untuk Praktikan.
/// - Sebelum mulai: menampilkan informasi ujian, jadwal buka/tutup, & tombol Mulai.
/// - Saat mengerjakan: soal pilgan A–D dengan timer countdown & navigasi soal.
/// - Setelah selesai: menampilkan skor, stat benar/salah, dan pembahasan soal.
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

class _PraktikanUjianPilganPageState extends State<PraktikanUjianPilganPage> {
  static const List<String> _letters = ['A', 'B', 'C', 'D'];

  final ExamSyncService _examSync = ExamSyncService.instance;
  final Map<int, int> _answers = {};
  final Map<int, int> _draft = {};

  bool _started = false;
  int _index = 0;
  int _initialSeconds = 60 * 60;
  int _secondsLeft = 60 * 60;
  Timer? _timer;
  bool _submitting = false;

  PraktikumExamRecord get _exam =>
      _examSync.examById(widget.exam.id) ?? widget.exam;

  @override
  void initState() {
    super.initState();
    _examSync.addListener(_onChanged);
    _examSync.refreshFromBackend();
    _initialSeconds = _exam.durationMinutes * 60;
    _secondsLeft = _initialSeconds;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _examSync.removeListener(_onChanged);
    super.dispose();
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
    if (exam.questions.isEmpty) {
      labToast(context, 'Soal ujian belum tersedia. Hubungi asisten lab.');
      return;
    }

    // Sisa waktu maksimal tidak melewati jam tutup ujian
    final untilClose = exam.closeAt.difference(DateTime.now()).inSeconds;
    final configured = exam.durationMinutes * 60;
    final effective = untilClose > 0 && untilClose < configured
        ? untilClose
        : configured;

    setState(() {
      _started = true;
      _index = 0;
      _initialSeconds = effective.clamp(60, configured);
      _secondsLeft = _initialSeconds;
    });

    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_secondsLeft > 1) {
        setState(() => _secondsLeft--);
      } else {
        setState(() => _secondsLeft = 0);
        _timer?.cancel();
        _submitExam(autoSubmit: true);
      }
    });
  }

  int? get _selected => _draft[_index] ?? _answers[_index];

  void _commit() {
    final d = _draft.remove(_index);
    if (d != null) _answers[_index] = d;
  }

  void _go(int index) {
    setState(() {
      _commit();
      _index = index;
    });
  }

  void _prev() {
    if (_index == 0) return;
    _go(_index - 1);
  }

  Future<void> _next() async {
    final total = _exam.questions.length;
    if (_index < total - 1) {
      _go(_index + 1);
      return;
    }
    if (_submitting) return;
    setState(() => _commit());

    final unanswered = <int>[
      for (var n = 0; n < total; n++)
        if (!_answers.containsKey(n)) n + 1,
    ];
    final msg = unanswered.isEmpty
        ? 'Anda telah menjawab semua $total soal. Yakin ingin mengumpulkan ${_exam.kind.shortLabel} sekarang?'
        : 'Anda telah menjawab ${_answers.length} dari $total soal. '
            'Soal nomor ${unanswered.join(', ')} belum dijawab. '
            'Yakin ingin mengumpulkan ${_exam.kind.shortLabel}?';

    final ok = await labShowConfirmDialog(
      context,
      icon: 'triangle_alert',
      title: 'Kumpulkan ${_exam.kind.shortLabel} Sekarang?',
      message: msg,
      cancelLabel: 'Periksa Kembali',
      confirmLabel: 'Ya, Kumpulkan',
    );
    if (!ok || !mounted) return;
    await _submitExam(autoSubmit: false);
  }

  Future<void> _submitExam({required bool autoSubmit}) async {
    if (_submitting) return;
    _timer?.cancel();
    setState(() {
      _commit();
      _submitting = true;
    });

    final auth = AuthController.instance;
    final elapsed = (_initialSeconds - _secondsLeft).clamp(1, _initialSeconds);

    try {
      await _examSync.submitPilganExam(
        exam: _exam,
        userIdentifier: auth.userIdentifier,
        userName: auth.userName,
        answers: _answers,
        durationSeconds: elapsed,
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        labToast(context, e.message);
      }
      return;
    }

    if (!mounted) return;
    setState(() {
      _submitting = false;
      _started = false;
    });
    if (autoSubmit) {
      labToast(context, 'Waktu habis! Jawaban ${_exam.kind.shortLabel} otomatis dikumpulkan.');
    } else {
      labToast(context, '${_exam.kind.shortLabel} berhasil dikumpulkan');
    }
  }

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
              final keyLetter = _letters[q.answer.clamp(0, 3)];
              final picked = sub.answers[i];
              final isOk = picked != null && picked == q.answer;
              final ansSub = picked == null
                  ? 'Tidak dijawab • Kunci $keyLetter (${q.options[q.answer.clamp(0, 3)]})'
                  : 'Jawaban ${_letters[picked.clamp(0, 3)]} • Kunci $keyLetter (${q.options[q.answer.clamp(0, 3)]})';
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
    if (_started) {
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
            '${exam.kind.shortLabel} belum dibuka. Dapat diakses mulai ${ExamDateFormat.dateTime(exam.openAt)} '
            '(${ExamDateFormat.durationBetween(now, exam.openAt)} lagi).',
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
            'Ujian sedang berlangsung. Sisa waktu akses sebelum ditutup: '
            '${ExamDateFormat.durationBetween(now, exam.closeAt)}.',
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
              overline: 'Praktikum ${widget.course.name} • ${widget.course.kelas}',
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
              'Pastikan koneksi stabil. Timer akan berjalan otomatis setelah tombol Mulai ditekan dan hanya dapat dikerjakan 1 kali.',
        ),
        if (exam.isOpenNow)
          LabPrimaryButton(
            icon: 'arrow_right',
            label: 'Mulai Kerjakan ${exam.kind.shortLabel}',
            large: true,
            onTap: _startExam,
          )
        else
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
    final i = _index.clamp(0, total - 1);
    final q = questions[i];
    final answered = _answers.length;
    final percent = ((i + 1) * 100 / total).round();

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        NeuCard(
          children: [
            PrakSpaceRow(
              left: LabTag.red('${exam.kind.shortLabel} • Pilihan Ganda'),
              right: PrakTimerPill(prakClock(_secondsLeft)),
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
                    selected: _selected == o,
                    onTap: () => setState(() => _draft[i] = o),
                  ),
              ],
            ),
          ],
        ),
        Row(
          children: [
            Expanded(
              flex: 180,
              child: NeuOutlineButton(
                icon: 'arrow_left',
                label: 'Sebelumnya',
                large: true,
                onTap: i == 0 ? null : _prev,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 180,
              child: PrakTrailingButton(
                label: _submitting
                    ? 'Mengirim…'
                    : (i == total - 1 ? 'Selesai' : 'Selanjutnya'),
                icon: 'arrow_right',
                large: true,
                onTap: _next,
              ),
            ),
          ],
        ),
        NeuCard(
          children: [
            PrakSpaceRow(
              left: const LabSectionTitle(icon: 'grid', text: 'Navigasi Soal'),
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
                    answered: _answers.containsKey(n),
                    onTap: () => _go(n),
                  ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildResultView(
    PraktikumExamRecord exam,
    ExamSubmissionRecord sub,
  ) {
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
        if (questions.isNotEmpty)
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
                      final keyStr =
                          '${_letters[q.answer.clamp(0, 3)]} • ${q.options[q.answer.clamp(0, 3)]}';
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
