import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/list_filter.dart';
import '../../praktikan/widgets/praktikan_timed_attempt.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../../shared/lab_actions.dart';
import '../aslab_nav.dart';
import '../widgets/aslab_ui.dart';

/// Halaman hasil & evaluasi UTS/UAS (pilihan ganda atau project).
class AslabHasilUjianPage extends StatefulWidget {
  final AslabNav nav;
  final PraktikumExamRecord exam;

  const AslabHasilUjianPage({super.key, required this.nav, required this.exam});

  @override
  State<AslabHasilUjianPage> createState() => _AslabHasilUjianPageState();
}

class _AslabHasilUjianPageState extends State<AslabHasilUjianPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// Indeks chip filter status.
  int _tab = 0;

  /// Urutan (lihat [_sortLabels]).
  int _sort = 0;

  /// Project: jenis kiriman yang tampil sebagai pil (kosong = semua).
  Set<int> _kindSel = {};

  static List<String> _sortLabels(bool pilgan) => pilgan
      ? const [
          'Urutan Default',
          'Skor Tertinggi',
          'Skor Terendah',
          'Waktu Tercepat',
          'Nama A–Z',
        ]
      : const [
          'Urutan Default',
          'Nilai Tertinggi',
          'Nilai Terendah',
          'Nama A–Z',
        ];

  bool get _filterActive => _tab != 0 || _sort != 0 || _kindSel.isNotEmpty;

  Future<void> _openFilter(
    PraktikumExamRecord exam,
    List<String> statusLabels,
  ) async {
    final pilgan = exam.type == ExamType.pilgan;
    final v = await showListFilterSheet(
      context,
      title: 'Filter Hasil ${exam.kind.shortLabel}',
      sections: [
        FilterSection('Status', statusLabels),
        if (!pilgan)
          const FilterSection('Kiriman', ['Berkas', 'Tautan'], multi: true),
        FilterSection('Urutkan', _sortLabels(pilgan)),
      ],
      current: [
        {_tab},
        if (!pilgan) _kindSel,
        {_sort},
      ],
    );
    if (v == null || !mounted) return;
    setState(() {
      _tab = v.first.first;
      _sort = v.last.first;
      if (!pilgan) _kindSel = v[1];
    });
  }

  List<ExamSubmissionRecord> _sorted(
    List<ExamSubmissionRecord> list,
    bool pilgan,
  ) {
    int byName(ExamSubmissionRecord a, ExamSubmissionRecord b) =>
        a.userName.toLowerCase().compareTo(b.userName.toLowerCase());
    final label = _sortLabels(
      pilgan,
    )[_sort.clamp(0, _sortLabels(pilgan).length - 1)];
    switch (label) {
      case 'Skor Tertinggi' || 'Nilai Tertinggi':
        list.sort((a, b) => (b.score ?? -1).compareTo(a.score ?? -1));
      case 'Skor Terendah' || 'Nilai Terendah':
        // Yang belum dinilai di belakang.
        list.sort((a, b) => (a.score ?? 1 << 20).compareTo(b.score ?? 1 << 20));
      case 'Waktu Tercepat':
        list.sort((a, b) => a.durationSeconds.compareTo(b.durationSeconds));
      case 'Nama A–Z':
        list.sort(byName);
    }
    return list;
  }

  @override
  void initState() {
    super.initState();
    ExamSyncService.instance.refreshFromBackend();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _showPilganBreakdown(
    PraktikumExamRecord exam,
    ExamSubmissionRecord sub,
  ) {
    const letters = ['A', 'B', 'C', 'D'];
    final total = exam.questions.length;
    final score = sub.score ?? 0;

    labShowCustomSheet<void>(
      context,
      title: 'Rincian Jawaban • ${sub.userName}',
      subtitle:
          '${exam.title} • Skor $score • ${sub.correctCount} dari $total benar • ${sub.isPassed ? 'Lulus' : 'Remedial'}',
      child: LabColumn(
        gap: 8,
        children: [
          if (sub.violationCount > 0 || sub.autoSubmittedByViolation)
            AttemptViolationResultNotice(
              attemptLabel: exam.kind.shortLabel,
              violationCount: sub.violationCount,
              autoSubmittedByViolation: sub.autoSubmittedByViolation,
            ),
          for (var idx = 0; idx < total; idx++)
            () {
              final q = exam.questions[idx];
              final keyLetter = letters[q.answer.clamp(0, 3)];
              final picked = sub.answers[idx];
              final isOk = picked != null && picked == q.answer;
              final ansText = picked == null
                  ? 'Tidak dijawab • Kunci $keyLetter'
                  : 'Jawaban ${letters[picked.clamp(0, 3)]} • Kunci $keyLetter';
              return NeuListItem(
                flat: true,
                leading: NeuIconTile(
                  isOk ? 'circle_check' : 'cross',
                  color: isOk ? LabColors.green : ItlgColors.primary,
                ),
                title: 'Soal ${idx + 1} • ${q.text}',
                subtitle: ansText,
                titleSize: 12,
                trailing: isOk
                    ? const LabChip.live('Benar')
                    : const LabChip.danger('Salah'),
              );
            }(),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Dikumpulkan pada ${ExamDateFormat.dateTime(sub.submittedAt)}',
              textAlign: TextAlign.center,
              style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
            ),
          ),
        ],
      ),
    );
  }

  Widget _windowChip(PraktikumExamRecord exam) {
    switch (exam.windowStatus) {
      case ExamWindowStatus.open:
        return const LabChip.live('Berlangsung');
      case ExamWindowStatus.upcoming:
        return const LabChip.warn('Belum Dibuka');
      case ExamWindowStatus.closed:
        return const LabChip.idle('Ditutup');
    }
  }

  @override
  Widget build(BuildContext context) {
    final examSync = ExamSyncService.instance;
    final prakSync = PraktikumSyncService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([examSync, prakSync]),
      builder: (context, _) {
        final exam = examSync.examById(widget.exam.id) ?? widget.exam;
        final course = prakSync.courseById(exam.courseId);
        final allSubs = examSync.submissionsForExam(exam.id);
        final totalStudents = PresensiSyncService.instance.knownStudentCount(
          course.id,
        );
        final denom = totalStudents > allSubs.length
            ? totalStudents
            : allSubs.length;
        final q = _query.trim().toLowerCase();

        final filtered = allSubs.where((s) {
          if (exam.type == ExamType.pilgan) {
            if (_tab == 1 && !s.isPassed) return false;
            if (_tab == 2 && s.isPassed) return false;
          } else {
            if (_tab == 1 && s.isGraded) return false;
            if (_tab == 2 && !s.isGraded) return false;
            if (_kindSel.isNotEmpty) {
              final hasFile = s.files.isNotEmpty;
              final hasLink =
                  s.githubUrl.isNotEmpty ||
                  s.figmaUrl.isNotEmpty ||
                  s.projectUrl.isNotEmpty;
              if (!((_kindSel.contains(0) && hasFile) ||
                  (_kindSel.contains(1) && hasLink))) {
                return false;
              }
            }
          }
          return q.isEmpty ||
              s.userName.toLowerCase().contains(q) ||
              s.userIdentifier.toLowerCase().contains(q) ||
              s.projectName.toLowerCase().contains(q);
        }).toList();
        _sorted(filtered, exam.type == ExamType.pilgan);

        final passCount = allSubs.where((s) => s.isPassed).length;
        final failCount = allSubs.where((s) => !s.isPassed).length;
        final gradedCount = allSubs.where((s) => s.isGraded).length;
        final waitingCount = allSubs.where((s) => !s.isGraded).length;
        final maxScore = allSubs.fold<int>(
          0,
          (m, s) => (s.score ?? 0) > m ? (s.score ?? 0) : m,
        );
        final scoredList = allSubs.where((s) => s.score != null).toList();
        final avgLabel = scoredList.isEmpty
            ? '-'
            : (scoredList.fold<int>(0, (acc, s) => acc + s.score!) /
                      scoredList.length)
                  .toStringAsFixed(1)
                  .replaceAll('.', ',');

        final tabLabels = exam.type == ExamType.pilgan
            ? [
                'Semua (${allSubs.length})',
                'Lulus ($passCount)',
                'Remedial ($failCount)',
              ]
            : [
                'Semua (${allSubs.length})',
                'Belum Dinilai ($waitingCount)',
                'Sudah Dinilai ($gradedCount)',
              ];

        return NeuSubPage(
          onLogoTap: widget.nav.home,
          children: [
            LabTitle(
              title: exam.type == ExamType.pilgan
                  ? 'Hasil ${exam.kind.shortLabel}'
                  : 'Evaluasi Project ${exam.kind.shortLabel}',
              subtitle: 'Praktikum ${course.name} • ${course.kelas}',
            ),
            PrakSearchField(
              hint: exam.type == ExamType.pilgan
                  ? 'Cari nama atau NIM praktikan...'
                  : 'Cari nama, NIM, atau nama project...',
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              filterActive: _filterActive,
              onFilter: () => _openFilter(exam, tabLabels),
            ),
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
                  right: _windowChip(exam),
                ),
                Text(
                  exam.title,
                  style: labText(16, w: kBold, c: Colors.black),
                ),
                LabMeta(icon: 'clock', text: exam.scheduleSummary),
                NeuStatRow(
                  stats: exam.type == ExamType.pilgan
                      ? [
                          NeuStat(
                            icon: 'file',
                            label: 'Peserta',
                            value: '${allSubs.length} / $denom',
                          ),
                          NeuStat(
                            icon: 'check',
                            label: 'Rata-rata',
                            value: avgLabel,
                          ),
                          NeuStat(
                            icon: 'trophy',
                            label: 'Tertinggi',
                            value: allSubs.isEmpty ? '-' : '$maxScore',
                          ),
                        ]
                      : [
                          NeuStat(
                            icon: 'file',
                            label: 'Terkumpul',
                            value: '${allSubs.length} / $denom',
                          ),
                          NeuStat(
                            icon: 'check',
                            label: 'Dinilai',
                            value: '$gradedCount',
                          ),
                          NeuStat(
                            icon: 'clock',
                            label: 'Menunggu',
                            value: '$waitingCount',
                          ),
                        ],
                ),
                NeuOutlineButton(
                  icon: 'pencil',
                  label: 'Edit Pengaturan ${exam.kind.shortLabel}',
                  onTap: () => widget.nav.buatUjian(
                    context,
                    courseId: exam.courseId,
                    existing: exam,
                  ),
                ),
              ],
            ),
            NeuTabs(
              labels: tabLabels,
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            for (final sub in filtered)
              exam.type == ExamType.pilgan
                  ? _pilganResultCard(exam, sub)
                  : _projectSubmissionCard(exam, sub),
            if (filtered.isEmpty)
              NeuCard(
                children: [
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      children: [
                        const NeuIconTile('clipboard'),
                        const SizedBox(height: 10),
                        Text(
                          allSubs.isEmpty
                              ? 'Belum ada praktikan yang mengumpulkan ${exam.kind.shortLabel}.'
                              : 'Tidak ada data yang cocok dengan filter pencarian.',
                          textAlign: TextAlign.center,
                          style: labText(12, c: ItlgColors.textSubtle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }

  Widget _pilganResultCard(PraktikumExamRecord exam, ExamSubmissionRecord sub) {
    final score = sub.score ?? 0;
    final mins = (sub.durationSeconds / 60).ceil().clamp(1, 300);
    final totalQ = sub.correctCount + sub.wrongCount;

    return NeuCard(
      onTap: () => _showPilganBreakdown(exam, sub),
      children: [
        Row(
          children: [
            LabAvatar(sub.initials),
            const SizedBox(width: 10),
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text(sub.userName, style: labText(14, w: kBold)),
                  Text(
                    sub.userIdentifier,
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            sub.isPassed
                ? LabChip.live('Lulus • $score')
                : LabChip.warn('Remedial • $score'),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            AslabFilePill(
              icon: 'circle_check',
              text: '${sub.correctCount} / $totalQ benar',
            ),
            AslabFilePill(icon: 'clock', text: '$mins menit'),
            if (sub.autoSubmittedByViolation)
              LabChip.danger(
                'Keluar ${sub.violationCount > 0 ? sub.violationCount : 3}x • Otomatis',
              )
            else if (sub.violationCount > 0)
              LabChip.warn('Keluar ${sub.violationCount}x'),
          ],
        ),
      ],
    );
  }

  Widget _projectSubmissionCard(
    PraktikumExamRecord exam,
    ExamSubmissionRecord sub,
  ) {
    return NeuCard(
      children: [
        Row(
          children: [
            LabAvatar(sub.initials),
            const SizedBox(width: 10),
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text(sub.userName, style: labText(14, w: kBold)),
                  Text(
                    sub.userIdentifier,
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            sub.isGraded
                ? LabChip.live('Dinilai • ${sub.score}')
                : const LabChip.warn('Belum Dinilai'),
          ],
        ),
        if (sub.projectName.isNotEmpty)
          Text(
            sub.projectName,
            style: labText(13, w: kBold, c: Colors.black),
          ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in sub.files)
              AslabFilePill(icon: 'file', text: f.name),
            if (sub.githubUrl.isNotEmpty)
              AslabFilePill(icon: 'link_chain', text: sub.githubUrl),
            if (sub.figmaUrl.isNotEmpty)
              AslabFilePill(icon: 'link_chain', text: sub.figmaUrl),
            if (sub.projectUrl.isNotEmpty)
              AslabFilePill(icon: 'link_chain', text: sub.projectUrl),
          ],
        ),
        LabButtonPair(
          left: NeuOutlineButton(
            icon: 'download',
            label: 'Lihat Berkas',
            onTap: () {
              if (sub.files.isNotEmpty) {
                final first = sub.files.first;
                labShowFilePreview(
                  context,
                  name: first.name,
                  size: first.meta,
                  source: '${exam.kind.shortLabel} • ${sub.userName}',
                  remotePath: first.path ?? '',
                );
              } else {
                widget.nav.penilaianUjianProject(
                  context,
                  exam: exam,
                  submission: sub,
                );
              }
            },
          ),
          right: LabPrimaryButton(
            icon: 'pencil',
            label: sub.isGraded ? 'Ubah Nilai' : 'Beri Nilai',
            onTap: () => widget.nav.penilaianUjianProject(
              context,
              exam: exam,
              submission: sub,
            ),
          ),
        ),
      ],
    );
  }
}
