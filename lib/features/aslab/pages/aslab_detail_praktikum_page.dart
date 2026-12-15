import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Detail Praktikum Saya Asisten Lab.
class AslabDetailPraktikumPage extends StatefulWidget {
  final AslabNav nav;
  final AslabCourse course;

  const AslabDetailPraktikumPage({
    super.key,
    required this.nav,
    required this.course,
  });

  @override
  State<AslabDetailPraktikumPage> createState() =>
      _AslabDetailPraktikumPageState();
}

class _AslabDetailPraktikumPageState extends State<AslabDetailPraktikumPage> {
  /// 0 Semua, 1 Modul, 2 Tugas, 3 Kuis.
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    ExamSyncService.instance.refreshFromBackend();
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final sync = PraktikumSyncService.instance;
    final examSync = ExamSyncService.instance;
    final nilaiSync = NilaiSyncService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([sync, examSync, nilaiSync]),
      builder: (context, _) {
        final c = sync.aslabCourses.firstWhere(
          (x) => x.id == widget.course.id,
          orElse: () => widget.course,
        );
        final nextMeetingNumber = c.meetings.fold<int>(
              0,
              (latest, meeting) =>
                  meeting.number > latest ? meeting.number : latest,
            ) +
            1;
        final exams = examSync.examsForCourse(c.id);
        final hasUts = exams.any((e) => e.kind == ExamKind.uts);
        final hasUas = exams.any((e) => e.kind == ExamKind.uas);
        final canCreateExam = !hasUts || !hasUas;
        final nextExamKind = !hasUts ? ExamKind.uts : ExamKind.uas;
        final createExamLabel = !hasUts && !hasUas
            ? 'Buat UTS / UAS'
            : (!hasUts ? 'Buat UTS' : 'Buat UAS');

        return NeuSubPage(
          onLogoTap: nav.home,
          children: [
            NeuCard(
              children: [
                AslabClassTitle(kelas: c.kelas, name: c.name),
                NeuStatRow(
                  gap: 13,
                  stats: [
                    NeuStat(
                      icon: 'people_group',
                      label: 'Praktikan',
                      value: () {
                        final n = PresensiSyncService.instance
                            .knownStudentCount(c.id);
                        return n == 0 ? '-' : '$n Orang';
                      }(),
                    ),
                    NeuStat(icon: 'clock', label: 'Waktu', value: c.jadwal),
                  ],
                ),
                NeuProgress(
                  label: 'Pertemuan',
                  value: '${c.meetings.length} / 12',
                  fraction: (c.meetings.length / 12).clamp(0.0, 1.0),
                  color: ItlgColors.primary,
                ),
              ],
            ),

            // ── Pintasan Bobot Persentase Nilai ────────────────────────────
            NeuListItem(
              leading: const NeuIconTile('chart_bar'),
              title: 'Bobot Nilai Akhir',
              subtitle: nilaiSync.weightsFor(c.id).summaryLabel,
              trailing: const LabIcon(
                'chevron_right',
                size: 16,
                color: ItlgColors.primary,
              ),
              onTap: () => nav.bobotNilai(context, courseId: c.id),
            ),

            // ── Section Ujian (UTS & UAS) khusus Asisten Lab ───────────────
            _AslabExamSection(
              courseId: c.id,
              exams: exams,
              canCreate: canCreateExam,
              createLabel: createExamLabel,
              nextKind: nextExamKind,
              nav: nav,
            ),

            NeuOutlineButton(
              icon: 'calendar',
              label: 'Tambah Pertemuan',
              large: true,
              onTap: nextMeetingNumber > 12
                  ? null
                  : () => nav.tambahPertemuan(
                      context,
                      courseId: c.id,
                      meetingNumber: nextMeetingNumber,
                    ),
            ),
            LabPrimaryButton(
              icon: 'plus',
              label: 'Tambah Materi Baru',
              large: true,
              onTap: () => nav.tambahMateri(context, courseId: c.id),
            ),
            NeuTabs(
              labels: const ['Semua', 'Modul', 'Tugas', 'Kuis'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            for (final m in c.meetings)
              if (_tab == 0 || m.items.any((it) => it.kind == _tab - 1))
                _MeetingCard(meeting: m, tab: _tab, nav: nav, courseId: c.id),
          ],
        );
      },
    );
  }
}

/// Bagian UTS & UAS di Detail Praktikum Aslab.
class _AslabExamSection extends StatelessWidget {
  final String courseId;
  final List<PraktikumExamRecord> exams;
  final bool canCreate;
  final String createLabel;
  final ExamKind nextKind;
  final AslabNav nav;

  const _AslabExamSection({
    required this.courseId,
    required this.exams,
    required this.canCreate,
    required this.createLabel,
    required this.nextKind,
    required this.nav,
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 12,
      children: [
        Row(
          children: [
            const Expanded(
              child: LabSectionTitle(icon: 'trophy', text: 'Ujian (UTS & UAS)'),
            ),
            Text(
              '${exams.length} / 2 dibuat',
              style: labText(12, w: kMedium, c: LabColors.textGrey),
            ),
          ],
        ),
        if (exams.isEmpty)
          NeuCard(
            children: [
              Row(
                children: [
                  const NeuIconTile('trophy'),
                  const SizedBox(width: 12),
                  Expanded(
                    child: LabColumn(
                      gap: 3,
                      children: [
                        Text(
                          'Belum Ada UTS / UAS',
                          style: labText(14, w: kBold, c: Colors.black),
                        ),
                        Text(
                          'Buat UTS atau UAS dengan tipe Pilihan Ganda (ABC) maupun Project lengkap dengan jadwal buka & tutup.',
                          style: labText(11, c: ItlgColors.textSubtle),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              LabPrimaryButton(
                icon: 'plus',
                label: createLabel,
                large: true,
                onTap: () => nav.buatUjian(
                  context,
                  courseId: courseId,
                  initialKind: nextKind,
                ),
              ),
            ],
          )
        else ...[
          for (final exam in exams)
            _AslabExamCard(exam: exam, nav: nav),
          if (canCreate)
            NeuOutlineButton(
              icon: 'add_outline',
              label: createLabel,
              large: true,
              onTap: () => nav.buatUjian(
                context,
                courseId: courseId,
                initialKind: nextKind,
              ),
            ),
        ],
      ],
    );
  }
}

/// Kartu item UTS/UAS di layar Aslab — desain konsisten dengan [_MeetingCard].
class _AslabExamCard extends StatelessWidget {
  final PraktikumExamRecord exam;
  final AslabNav nav;

  const _AslabExamCard({required this.exam, required this.nav});

  Widget _statusChip() {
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
    final submissions = ExamSyncService.instance.submissionsForExam(exam.id);
    final isPilgan = exam.type == ExamType.pilgan;
    final subCountText = isPilgan
        ? '${submissions.length} mengerjakan'
        : '${submissions.length} terkumpul';

    return NeuCard(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => nav.hasilUjian(context, exam: exam),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PrakSpaceRow(
                left: LabMeta(
                  icon: 'calendar',
                  text: 'Buka ${ExamDateFormat.dateTime(exam.openAt)}',
                ),
                right: _statusChip(),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: exam.kind == ExamKind.uts
                          ? ItlgColors.primary
                          : ItlgColors.secondary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      exam.kind.shortLabel,
                      style: labText(12, w: kBold, c: Colors.white),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      exam.title,
                      style: labText(15, w: kBold, c: Colors.black),
                    ),
                  ),
                  const LabIcon(
                    'arrow_right',
                    size: 16,
                    color: LabColors.filterIcon,
                  ),
                ],
              ),
            ],
          ),
        ),
        NeuInsetBox(
          child: LabColumn(
            gap: 10,
            children: [
              Row(
                children: [
                  NeuIconTile(isPilgan ? 'question' : 'code_tags'),
                  const SizedBox(width: 10),
                  Expanded(
                    child: LabColumn(
                      gap: 4,
                      cross: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 4,
                          children: [
                            LabTag.red(exam.kind.shortLabel),
                            LabTag.blue(exam.type.label),
                          ],
                        ),
                        Text(
                          '${exam.shortMeta} • $subCountText',
                          style: labText(12, w: kBold),
                        ),
                        Text(
                          'Tutup ${ExamDateFormat.dateTime(exam.closeAt)}',
                          style: labText(
                            11,
                            w: kMedium,
                            c: ItlgColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                children: [
                  Expanded(
                    flex: 150,
                    child: NeuOutlineButton(
                      icon: 'pencil',
                      label: 'Edit ${exam.kind.shortLabel}',
                      onTap: () => nav.buatUjian(
                        context,
                        courseId: exam.courseId,
                        existing: exam,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 150,
                    child: LabPrimaryButton(
                      icon: isPilgan ? 'eye' : 'clipboard',
                      label: isPilgan ? 'Lihat Hasil' : 'Evaluasi',
                      onTap: () => nav.hasilUjian(context, exam: exam),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MeetingCard extends StatelessWidget {
  final AslabMeeting meeting;
  final int tab;
  final AslabNav nav;
  final String courseId;

  const _MeetingCard({
    required this.meeting,
    required this.tab,
    required this.nav,
    required this.courseId,
  });

  @override
  Widget build(BuildContext context) {
    final items = meeting.items
        .where((it) => tab == 0 || it.kind == tab - 1)
        .toList();
    return NeuCard(
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () =>
              nav.detailPertemuan(context, meeting, courseId: courseId),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              LabMeta(icon: 'calendar', text: meeting.date),
              const SizedBox(height: 6),
              Row(
                children: [
                  PrakNumberTile('${meeting.number}'),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Text(
                      meeting.title,
                      style: labText(16, w: kBold, c: Colors.black),
                    ),
                  ),
                  const LabIcon(
                    'arrow_right',
                    size: 16,
                    color: LabColors.filterIcon,
                  ),
                ],
              ),
            ],
          ),
        ),
        for (final it in items)
          _ItemBox(
            item: it,
            nav: nav,
            courseId: courseId,
            meetingNumber: meeting.number,
          ),
      ],
    );
  }
}

/// Kotak Modul / Tugas / Kuis dengan dua tombol aksi.
class _ItemBox extends StatelessWidget {
  final AslabItem item;
  final AslabNav nav;
  final String courseId;
  final int meetingNumber;
  const _ItemBox({
    required this.item,
    required this.nav,
    required this.courseId,
    required this.meetingNumber,
  });

  @override
  Widget build(BuildContext context) {
    final (icon, tag) = switch (item.kind) {
      0 => ('book_open', const LabTag.blue('Modul')),
      1 => ('clipboard', const LabTag.red('Tugas')),
      _ => ('question', const LabTag.grey('Kuis')),
    };
    final Widget left;
    final Widget right;
    switch (item.kind) {
      case 0:
        left = NeuOutlineButton(
          icon: 'pencil',
          label: 'Edit Modul',
          onTap: () => nav.editModul(
            context,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
        right = LabPrimaryButton(
          icon: 'eye',
          label: 'Detail Modul',
          onTap: () => nav.detailModul(
            context,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
        break;
      case 1:
        left = NeuOutlineButton(
          icon: 'pencil',
          label: 'Edit Tugas',
          onTap: () => nav.editTugas(
            context,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
        right = LabPrimaryButton(
          icon: 'clipboard',
          label: 'Evaluasi Tugas',
          onTap: () => nav.evaluasiTugas(
            context,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
        break;
      default:
        left = NeuOutlineButton(
          icon: 'pencil',
          label: 'Edit Kuis',
          onTap: () => nav.tambahMateri(
            context,
            kind: 2,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
        right = LabPrimaryButton(
          icon: 'eye',
          label: 'Lihat Hasil',
          onTap: () => nav.hasilKuis(
            context,
            courseId: courseId,
            meetingNumber: meetingNumber,
          ),
        );
    }
    return NeuInsetBox(
      child: LabColumn(
        gap: 10,
        children: [
          Row(
            children: [
              NeuIconTile(icon),
              const SizedBox(width: 8),
              Expanded(
                child: LabColumn(
                  gap: 4,
                  cross: CrossAxisAlignment.start,
                  children: [
                    tag,
                    Text(item.title, style: labText(12, w: kBold)),
                    Text(
                      item.meta,
                      style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                    ),
                  ],
                ),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(flex: 154, child: left),
              const SizedBox(width: 10),
              Expanded(flex: 146, child: right),
            ],
          ),
        ],
      ),
    );
  }
}
