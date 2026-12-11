import 'package:flutter/material.dart';

import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/list_filter.dart';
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

  /// Gaya chip.
  final int chip;
  final KuisAttemptRecord? attempt;
  const _Result(this.student, this.score, this.benar, this.waktu, this.chip,
      {this.attempt});

  bool get lulus => score >= 70;
}

class _AslabHasilKuisPageState extends State<AslabHasilKuisPage> {
  static const List<_Result> _all = [
    _Result(kRina, 90, '9 / 10 benar', '7 menit', 0),
    _Result(kDimas, 60, '6 / 10 benar', '10 menit', 1),
    _Result(kMaya, 100, '10 / 10 benar', '5 menit', 2),
  ];

  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// 0 Semua, 1 Lulus, 2 Remedial.
  int _tab = 0;

  /// 0 Urutan Default, 1 Skor Tertinggi, 2 Skor Terendah,
  /// 3 Waktu Tercepat, 4 Nama A–Z.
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

  static int _minutes(String waktu) =>
      int.tryParse(RegExp(r'\d+').firstMatch(waktu)?.group(0) ?? '') ?? 1 << 20;

  List<_Result> _sorted(List<_Result> list) {
    switch (_sort) {
      case 1:
        list.sort((a, b) => b.score.compareTo(a.score));
      case 2:
        list.sort((a, b) => a.score.compareTo(b.score));
      case 3:
        list.sort((a, b) => _minutes(a.waktu).compareTo(_minutes(b.waktu)));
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
    switch (r.chip) {
      case 1:
        return LabChip.warn(text);
      default:
        return LabChip.live(text);
    }
  }

  _Result _resultFromAttempt(KuisAttemptRecord q) {
    final parts = q.userName.trim().split(RegExp(r'\s+'));
    final initials = parts.length >= 2
        ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
        : (q.userName.isNotEmpty
            ? q.userName.substring(0, 1).toUpperCase()
            : 'PR');
    final mins = (q.durationSeconds / 60).ceil().clamp(1, 60);
    final chip = q.score >= 70 ? 2 : 1;
    return _Result(
      AslabStudent(initials, q.userName, q.userIdentifier),
      q.score,
      '${q.correctCount} / ${q.correctCount + q.wrongCount} benar',
      '$mins menit',
      chip,
      attempt: q,
    );
  }

  void _showAnswerBreakdown(_Result r, String kuisTitle) {
    final questions =
        PraktikumSyncService.instance.questionsForCourse(widget.courseId);
    final total = questions.length;
    final attempt = r.attempt;
    const letters = ['A', 'B', 'C', 'D'];
    final correctCount = attempt?.correctCount ??
        ((r.score / 100) * total).round().clamp(0, total);

    labShowCustomSheet<void>(
      context,
      title: 'Rincian Jawaban • ${r.student.name}',
      subtitle:
          '$kuisTitle • Skor ${r.score} • $correctCount dari $total benar • ${r.lulus ? 'Lulus' : 'Remedial'}',
      child: LabColumn(
        gap: 8,
        children: [
          for (var idx = 0; idx < total; idx++)
            () {
              final q = questions[idx];
              final keyLetter = letters[q.answer.clamp(0, letters.length - 1)];
              final bool isOk;
              final String ansText;
              if (attempt != null) {
                final picked = attempt.answers[idx];
                isOk = picked != null && picked == q.answer;
                if (picked == null) {
                  ansText = 'Tidak dijawab • Kunci $keyLetter';
                } else {
                  final pickedLetter =
                      letters[picked.clamp(0, letters.length - 1)];
                  ansText = 'Jawaban $pickedLetter • Kunci $keyLetter';
                }
              } else {
                isOk = idx < correctCount;
                final fallbackWrong =
                    letters[(q.answer + 1) % letters.length];
                ansText = isOk
                    ? 'Jawaban $keyLetter • Kunci $keyLetter'
                    : 'Jawaban $fallbackWrong • Kunci $keyLetter';
              }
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
              attempt != null
                  ? 'Data jawaban tersinkron dari Supabase ($total soal)'
                  : 'Menampilkan $total dari $total soal • geser untuk melihat rincian',
              textAlign: TextAlign.center,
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
        final dynamicResults = [
          for (final q in liveAttempts) _resultFromAttempt(q),
        ];
        final combined = [...dynamicResults, ..._all];
        final items = _sorted(combined.where(_match).toList());
        final totalCount = (22 + dynamicResults.length).clamp(0, 24);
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
                const PrakSpaceRow(
                  left: LabTag.red('Kuis'),
                  right: LabMeta(
                      icon: 'clock', text: 'Ditutup 28 Sep 2026, 08:10 WIB'),
                ),
                Text(kuisTitle,
                    style: labText(16, w: kBold, c: Colors.black)),
                NeuStatRow(
                  stats: [
                    NeuStat(
                      icon: 'file',
                      label: 'Mengerjakan',
                      value: '$totalCount / 24',
                    ),
                    NeuStat(
                      icon: 'check',
                      label: 'Rata-rata',
                      value: avgLabel,
                    ),
                    NeuStat(
                      icon: 'clock',
                      label: 'Tertinggi',
                      value: '$maxScore',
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
                    ],
                  ),
                ],
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('Tidak ada hasil.',
                    textAlign: TextAlign.center,
                    style: labText(12, c: ItlgColors.textSubtle)),
              ),
          ],
        );
      },
    );
  }
}
