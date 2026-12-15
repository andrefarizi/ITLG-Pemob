import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../shared/profil_data.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Detail Nilai Praktikan.
class PraktikanDetailNilaiPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse course;

  const PraktikanDetailNilaiPage({
    super.key,
    required this.nav,
    required this.course,
  });

  @override
  State<PraktikanDetailNilaiPage> createState() =>
      _PraktikanDetailNilaiPageState();
}

class _PraktikanDetailNilaiPageState extends State<PraktikanDetailNilaiPage> {
  /// 0 Semua, 1 Sudah Dinilai, 2 Menunggu.
  int _tab = 0;

  bool _match(PrakGrade g) {
    if (_tab == 1) return g.score != null;
    if (_tab == 2) return g.score == null && g.submitted;
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final sync = PraktikumSyncService.instance;
    final nilaiSync = NilaiSyncService.instance;
    final nim = ProfilData.praktikan.idValue;
    return ListenableBuilder(
      listenable: Listenable.merge([
        sync,
        nilaiSync,
        PresensiSyncService.instance,
        ExamSyncService.instance,
      ]),
      builder: (context, _) {
        final c = sync.courseById(widget.course.id);
        final validated = nilaiSync.isCourseValidated(c.id);
        final allGrades = sync.effectiveGradesForCourse(
          c,
          nim,
          now: nilaiSync.rekapAt(c.id),
        );
        final finalGrade = nilaiSync.finalGradeFor(c.id, nim);
        final weights = nilaiSync.weightsFor(c.id);
        final graded = allGrades.where((g) => g.score != null).length;
        final items = allGrades.where(_match).toList();
        final avgLabel = sync.effectiveAverageForCourse(c, nim);
        final totalPoints = allGrades.fold<double>(
          0,
          (sum, g) =>
              sum +
              (g.score != null
                  ? (double.tryParse(g.score!.replaceAll(',', '.')) ?? 0)
                  : 0),
        );
        final akumulasiText =
            '${totalPoints % 1 == 0 ? totalPoints.toInt() : totalPoints.toStringAsFixed(1).replaceAll('.', ',')} / ${graded * 100}';
        return NeuSubPage(
          onLogoTap: widget.nav.home,
          children: [
            NeuCard(
              children: [
                LabColumn(
                  gap: 6,
                  children: [
                    Text(
                      c.kelas,
                      style: labText(16, w: kBold, c: ItlgColors.primaryDark),
                    ),
                    Text(
                      'Praktikum\n${c.name}',
                      style: labText(22, w: kBold, c: Colors.black),
                    ),
                  ],
                ),
                NeuInsetBox(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Rata-rata Nilai Tugas',
                        style: labText(12, c: ItlgColors.textSubtle),
                      ),
                      const SizedBox(height: 4),
                      PrakBigScore(avgLabel),
                      const SizedBox(height: 4),
                      LabMeta(
                        icon: 'clipboard',
                        text: 'Dari $graded modul yang sudah dinilai',
                      ),
                    ],
                  ),
                ),
                NeuStatRow(
                  gap: 13,
                  stats: [
                    NeuStat(
                      icon: 'trophy',
                      label: 'Akumulasi Nilai',
                      value: graded > 0 ? akumulasiText : '-',
                    ),
                    NeuStat(
                      icon: 'clipboard',
                      label: 'Modul Dinilai',
                      value: '$graded / 12',
                    ),
                  ],
                ),
              ],
            ),
            NeuCard(
              children: [
                PrakSpaceRow(
                  left: const LabSectionTitle(
                    icon: 'trophy',
                    text: 'Nilai Akhir',
                  ),
                  right: validated
                      ? const LabChip.live('Tervalidasi')
                      : const LabChip.warn('Belum Divalidasi'),
                ),
                if (!validated || finalGrade.akhir == null)
                  Text(
                    validated
                        ? 'Belum ada tugas, kuis, UTS, atau UAS yang dinilai.'
                        : 'Nilai akhir tampil setelah divalidasi dosen.',
                    style: labText(12, c: ItlgColors.textMuted),
                  )
                else ...[
                  PrakBigScore(
                    '${finalGrade.akhir} '
                    '(${NilaiSyncService.letterForScore(finalGrade.akhir!)})',
                  ),
                  NeuStatRow(
                    stats: [
                      NeuStat(
                        icon: 'clipboard',
                        label: 'Tugas (${weights.tugas}%)',
                        value: finalGrade.tugas == null
                            ? '-'
                            : '${finalGrade.tugas} (${finalGrade.tugasCount} tugas)',
                      ),
                      NeuStat(
                        icon: 'question',
                        label: 'Kuis (${weights.kuis}%)',
                        value: finalGrade.kuis == null
                            ? '-'
                            : '${finalGrade.kuis} (${finalGrade.kuisCount} kuis)',
                      ),
                    ],
                  ),
                  NeuStatRow(
                    stats: [
                      NeuStat(
                        icon: 'trophy',
                        label: 'UTS (${weights.uts}%)',
                        value: '${finalGrade.uts ?? '-'}',
                      ),
                      NeuStat(
                        icon: 'book_open',
                        label: 'UAS (${weights.uas}%)',
                        value: '${finalGrade.uas ?? '-'}',
                      ),
                    ],
                  ),
                  NeuStatRow(
                    stats: [
                      NeuStat(
                        icon: 'check',
                        label: 'Presensi (${weights.presensi}%)',
                        value: finalGrade.presensi == null
                            ? 'Izin'
                            : '${finalGrade.presensi}%',
                      ),
                    ],
                  ),
                ],
                Text(
                  nilaiSync.formulaLabelFor(c.id),
                  style: labText(11, c: ItlgColors.textSubtle),
                ),
              ],
            ),
            NeuTabs(
              labels: const ['Semua', 'Sudah Dinilai', 'Menunggu'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            // Semua nilai di dalam satu "Kartu Daftar".
            if (items.isNotEmpty)
              NeuListCard(
                children: [
                  for (final g in items)
                    Builder(
                      builder: (_) {
                        final appeal = nilaiSync.appealFor(c.id, g.modul, nim);
                        final sanggahLabel = validated
                            ? 'Nilai Tervalidasi'
                            : (appeal == null
                                  ? 'Sanggah Nilai'
                                  : 'Sanggahan ${appeal.statusLabel}');
                        return _GradeCard(
                          grade: g,
                          asisten: c.asisten,
                          sanggahLabel: sanggahLabel,
                          onSanggah: () => widget.nav.sanggah(context, c, g),
                        );
                      },
                    ),
                ],
              ),
          ],
        );
      },
    );
  }
}

class _GradeCard extends StatelessWidget {
  final PrakGrade grade;
  final String asisten;
  final String sanggahLabel;
  final VoidCallback onSanggah;

  const _GradeCard({
    required this.grade,
    required this.asisten,
    this.sanggahLabel = 'Sanggah Nilai',
    required this.onSanggah,
  });

  @override
  Widget build(BuildContext context) {
    final waiting = grade.score == null;
    return NeuRowCard(
      gap: 16,
      children: [
        PrakSpaceRow(
          left: LabMeta(icon: 'calendar', text: grade.date),
          right: waiting
              ? (grade.submitted
                    ? const LabChip.warn('Menunggu Penilaian')
                    : LabChip.danger(
                        grade.missed ? 'Terlewat' : 'Belum Dikumpulkan',
                      ))
              : const LabChip.live('Sudah Dinilai'),
        ),
        Row(
          children: [
            PrakNumberTile('${grade.modul}'),
            const SizedBox(width: 13),
            Expanded(
              child: LabColumn(
                gap: 4,
                cross: CrossAxisAlignment.start,
                children: [
                  LabTag.red('Modul ${grade.modul} • Tugas ${grade.modul}'),
                  Text(
                    grade.title,
                    style: labText(16, w: kBold, c: Colors.black),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 13),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  grade.score ?? (grade.missed ? '0' : '–'),
                  style: labText(
                    22,
                    w: kBold,
                    c: waiting && !grade.missed
                        ? LabColors.divider
                        : ItlgColors.primary,
                  ),
                ),
                Text(
                  '/ 100',
                  style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                ),
              ],
            ),
          ],
        ),
        if (waiting)
          NeuInsetBox(
            child: Row(
              children: [
                const LabIcon('clock', size: 14, color: LabColors.warnText),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    grade.submitted
                        ? 'Nilai dan feedback akan muncul setelah asisten '
                              'selesai memeriksa.'
                        : grade.missed
                        ? 'Lewat batas waktu, dihitung 0 di nilai akhir.'
                        : 'Tugas modul ini belum kamu kumpulkan.',
                    style: labText(12, c: ItlgColors.textMuted),
                  ),
                ),
              ],
            ),
          )
        else
          NeuInsetBox(
            child: LabColumn(
              gap: 10,
              children: [
                Row(
                  children: [
                    const LabIcon(
                      'chat_bubble',
                      size: 14,
                      color: ItlgColors.secondary,
                    ),
                    const SizedBox(width: 6),
                    Text('Catatan Asisten', style: labText(12, w: kBold)),
                  ],
                ),
                Text(grade.note ?? '', style: labText(12, c: Colors.black)),
                PrakSpaceRow(
                  left: LabMeta(icon: 'person', text: '$asisten • Asisten Lab'),
                  right: PrakSideLink(sanggahLabel, onTap: onSanggah),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
