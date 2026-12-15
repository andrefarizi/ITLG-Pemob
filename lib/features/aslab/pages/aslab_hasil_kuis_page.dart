import 'package:flutter/material.dart';

import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/list_filter.dart';
import '../../praktikan/widgets/praktikan_timed_attempt.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Hasil Kuis Asisten Lab.
class AslabHasilKuisPage extends StatefulWidget {
  final AslabNav nav;
  final String courseId;
  final int meetingNumber;
  const AslabHasilKuisPage({
    super.key,
    required this.nav,
    this.courseId = 'pemob',
    this.meetingNumber = 4,
  });

  @override
  State<AslabHasilKuisPage> createState() => _AslabHasilKuisPageState();
}

class _Result {
  final AslabStudent student;
  final int score;
  final String benar;
  final String waktu;
  final KuisAttemptRecord attempt;
  const _Result(
    this.student,
    this.score,
    this.benar,
    this.waktu,
    this.attempt,
  );

  bool get lulus => score >= 70;
}

class _AslabHasilKuisPageState extends State<AslabHasilKuisPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// 0 Semua, 1 Lulus, 2 Remedial.
  int _tab = 0;

  /// Urutan: 0 default, 1 skor tertinggi, 2 skor terendah, 3 tercepat, 4 nama A–Z.
  int _sort = 0;

  static const List<String> _sorts = [
    'Urutan Default',
    'Skor Tertinggi',
    'Skor Terendah',
    'Waktu Tercepat',
    'Nama A–Z',
  ];

  Future<void> _openFilter(List<String> statusLabels) async {
    final v = await showListFilterSheet(
      context,
      title: 'Filter Hasil Kuis',
      sections: [
        FilterSection('Status', statusLabels),
        const FilterSection('Urutkan', _sorts),
      ],
      current: [
        {_tab},
        {_sort},
      ],
    );
    if (v == null || !mounted) return;
    setState(() {
      _tab = v[0].first;
      _sort = v[1].first;
    });
  }

  List<_Result> _sorted(List<_Result> list) {
    switch (_sort) {
      case 1:
        list.sort((a, b) => b.score.compareTo(a.score));
      case 2:
        list.sort((a, b) => a.score.compareTo(b.score));
      case 3:
        list.sort(
          (a, b) =>
              a.attempt.durationSeconds.compareTo(b.attempt.durationSeconds),
        );
      case 4:
        list.sort(
          (a, b) => a.student.name.toLowerCase().compareTo(
            b.student.name.toLowerCase(),
          ),
        );
    }
    return list;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _match(_Result r) {
    if (_tab == 1 && !r.lulus) return false;
    if (_tab == 2 && r.lulus) return false;
    final q = _query.trim().toLowerCase();
    return q.isEmpty ||
        r.student.name.toLowerCase().contains(q) ||
        r.student.nim.contains(q);
  }

  Widget _chip(_Result r) {
    final text = '${r.lulus ? 'Lulus' : 'Remedial'} • ${r.score}';
    return r.lulus ? LabChip.live(text) : LabChip.warn(text);
  }

  _Result _resultFromAttempt(KuisAttemptRecord q) {
    final parts = q.userName.trim().split(RegExp(r'\s+'));
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (q.userName.isNotEmpty
            ? q.userName.substring(0, 1).toUpperCase()
            : 'PR');
    final mins = (q.durationSeconds / 60).ceil().clamp(1, 60);
    return _Result(
      AslabStudent(initials, q.userName, q.userIdentifier),
      q.score,
      '${q.correctCount} / ${q.correctCount + q.wrongCount} benar',
      '$mins menit',
      q,
    );
  }

  void _showAnswerBreakdown(_Result r, String kuisTitle) {
    final questions =
        PraktikumSyncService.instance
            .questionsForMeeting(widget.courseId, widget.meetingNumber);
    final total = questions.length;
    final attempt = r.attempt;
    const letters = ['A', 'B', 'C', 'D'];
    final correctCount = attempt.correctCount;

    labShowCustomSheet<void>(
      context,
      title: 'Rincian Jawaban • ${r.student.name}',
      subtitle:
          '$kuisTitle • Skor ${r.score} • $correctCount dari $total benar • ${r.lulus ? 'Lulus' : 'Remedial'}',
      child: LabColumn(
        gap: 8,
        children: [
          if (attempt.violationCount > 0 || attempt.autoSubmittedByViolation)
            AttemptViolationResultNotice(
              attemptLabel: 'Kuis',
              violationCount: attempt.violationCount,
              autoSubmittedByViolation: attempt.autoSubmittedByViolation,
            ),
          for (var idx = 0; idx < total; idx++)
            () {
              final q = questions[idx];
              final keyLetter = letters[q.answer.clamp(0, letters.length - 1)];
              final picked = attempt.answers[idx];
              final isOk = picked != null && picked == q.answer;
              final ansText = picked == null
                  ? 'Tidak dijawab • Kunci $keyLetter'
                  : 'Jawaban ${letters[picked.clamp(0, letters.length - 1)]} • Kunci $keyLetter';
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
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final sync = PraktikumSyncService.instance;
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final course = sync.courseById(widget.courseId);
        final meeting = sync.meetingFor(course.id, widget.meetingNumber);
        final liveAttempts = sync.allQuizAttempts
            .where((q) =>
                q.courseId == course.id &&
                q.meetingNumber == widget.meetingNumber)
            .toList();
        final combined = [for (final q in liveAttempts) _resultFromAttempt(q)];
        final items = _sorted(combined.where(_match).toList());
        // Jumlah mahasiswa praktikum ini, minimal sebanyak yang mengerjakan.
        final known = PresensiSyncService.instance.knownStudentCount(course.id);
        final denom = known > combined.length ? known : combined.length;
        // Angka di tab/filter = jumlah kartu yang benar-benar tampil.
        final passCount = combined.where((r) => r.lulus).length;
        final failCount = combined.length - passCount;
        final statusLabels = [
          'Semua (${combined.length})',
          'Lulus ($passCount)',
          'Remedial ($failCount)',
        ];
        final maxScore = combined.fold<int>(
            0, (m, r) => r.score > m ? r.score : m);
        final avgNum = combined.isEmpty
            ? 0.0
            : combined.fold<int>(0, (acc, r) => acc + r.score) /
                combined.length;
        final avgLabel = avgNum.toStringAsFixed(1).replaceAll('.', ',');
        final kuisTitle = (meeting != null && meeting.kuisTitle.isNotEmpty)
            ? meeting.kuisTitle
            : course.preTest;

        return NeuSubPage(
          onLogoTap: widget.nav.home,
          children: [
            LabTitle(
              title: 'Hasil Kuis',
              subtitle: 'Praktikum ${course.name} - ${course.kelas}',
            ),
            PrakSearchField(
              hint: 'Cari nama atau NIM praktikan...',
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              filterActive: _tab != 0 || _sort != 0,
              onFilter: () => _openFilter(statusLabels),
            ),
            NeuCard(
              children: [
                PrakSpaceRow(
                  left: const LabTag.red('Kuis'),
                  right: LabMeta(
                    icon: 'calendar',
                    text:
                        meeting?.date.split(' • ').first ??
                        'Pertemuan ${widget.meetingNumber}',
                  ),
                ),
                Text(kuisTitle,
                    style: labText(16, w: kBold, c: Colors.black)),
                NeuStatRow(
                  stats: [
                    NeuStat(
                      icon: 'file',
                      label: 'Peserta',
                      value: '${combined.length} / $denom',
                    ),
                    NeuStat(
                      icon: 'check',
                      label: 'Rata-rata',
                      value: combined.isEmpty ? '-' : avgLabel,
                    ),
                    NeuStat(
                      icon: 'clock',
                      label: 'Tertinggi',
                      value: combined.isEmpty ? '-' : '$maxScore',
                    ),
                  ],
                ),
              ],
            ),
            NeuTabs(
              labels: statusLabels,
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            for (final r in items)
              NeuCard(
                onTap: () => _showAnswerBreakdown(r, kuisTitle),
                children: [
                  Row(
                    children: [
                      LabAvatar(r.student.initials),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabColumn(
                          gap: 2,
                          children: [
                            Text(r.student.name, style: labText(14, w: kBold)),
                            Text(r.student.nim,
                                style: labText(11,
                                    w: kMedium, c: ItlgColors.textSubtle)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _chip(r),
                    ],
                  ),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      AslabFilePill(icon: 'circle_check', text: r.benar),
                      AslabFilePill(icon: 'clock', text: r.waktu),
                      if (r.attempt.autoSubmittedByViolation)
                        LabChip.danger(
                          'Keluar ${(r.attempt.violationCount > 0 ? r.attempt.violationCount : 3)}x • Otomatis',
                        )
                      else if (r.attempt.violationCount > 0)
                        LabChip.warn('Keluar ${r.attempt.violationCount}x'),
                    ],
                  ),
                ],
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(combined.isEmpty ? 'Belum ada yang mengerjakan.' : 'Tidak ada hasil.',
                    textAlign: TextAlign.center,
                    style: labText(12, c: ItlgColors.textSubtle)),
              ),
          ],
        );
      },
    );
  }
}
