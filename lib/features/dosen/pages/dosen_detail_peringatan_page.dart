import 'package:flutter/material.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../dosen_store.dart';
import '../widgets/dosen_ui.dart';
import 'dosen_hubungi_page.dart';
import 'dosen_peringatan_page.dart';

/// Halaman Detail Peringatan Dosen.
class DosenDetailPeringatanPage extends StatefulWidget {
  final DosenStudent student;
  final VoidCallback? onLogoTap;

  const DosenDetailPeringatanPage({
    super.key,
    required this.student,
    this.onLogoTap,
  });

  @override
  State<DosenDetailPeringatanPage> createState() =>
      _DosenDetailPeringatanPageState();
}

class _DosenDetailPeringatanPageState extends State<DosenDetailPeringatanPage> {
  /// 0 Semua, 1 Hadir, 2 Izin, 3 Alpa.
  int _tab = 0;

  bool _match(DosenMeeting m) {
    switch (_tab) {
      case 1:
        return m.status == MeetingStatus.hadir ||
            m.status == MeetingStatus.terlambat;
      case 2:
        return m.status == MeetingStatus.izin;
      case 3:
        return m.status == MeetingStatus.alpa;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nilaiSync = NilaiSyncService.instance;
    final prakSync = PraktikumSyncService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([nilaiSync, prakSync]),
      builder: (context, _) {
        final s = widget.student;
        final latestFu = nilaiSync.latestFollowUpForStudent(s.nim);
        final shown = s.meetings.where(_match).toList();

        return LabSubPage(
          onLogoTap: widget.onLogoTap,
          children: [
            const LabTitle(
              title: 'Detail Peringatan',
              subtitle: 'Ringkasan kehadiran dan nilai praktikan berisiko',
            ),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => labPush(
                context,
                DosenHubungiPage(student: s, onLogoTap: widget.onLogoTap),
              ),
              child: DosenStudentCard(student: s, latestFollowUp: latestFu),
            ),
            LabPrimaryButton(
              icon: 'chat_bubble',
              label: 'Hubungi Asisten Penanggung Jawab',
              large: true,
              onTap: () => labPush(
                context,
                DosenHubungiPage(student: s, onLogoTap: widget.onLogoTap),
              ),
            ),
            NeuCard(
              children: [
                // `kelas` berisi nama praktikum (lihat liveAtRiskStudents).
                Builder(builder: (_) {
                  final courses = PraktikumSyncService.instance.courses;
                  final match = courses.where((c) => c.name == s.kelas);
                  return match.isEmpty
                      ? DosenClassTitle(kelas: s.kelas)
                      : DosenClassTitle(
                          code: match.first.kelas,
                          courseName: match.first.name,
                        );
                }),
                NeuStatRow(
                  stats: [
                    NeuStat(icon: 'check', label: 'Hadir', value: '${s.hadir}'),
                    NeuStat(icon: 'file', label: 'Izin', value: '${s.izin}'),
                    NeuStat(icon: 'cross', label: 'Alpa', value: '${s.alpa}'),
                  ],
                ),
                NeuProgress(
                  label: 'Pertemuan tercatat',
                  value: '${s.meetings.length} / 12',
                  fraction: (s.meetings.length / 12).clamp(0.0, 1.0),
                ),
              ],
            ),
            NeuTabs(
              labels: const ['Semua', 'Hadir', 'Izin', 'Alpa'],
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            if (shown.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text(
                  'Tidak ada pertemuan dengan status ini.',
                  textAlign: TextAlign.center,
                  style: labText(12, c: ItlgColors.textSubtle),
                ),
              )
            else
              LabColumn(
                gap: 16,
                children: [for (final m in shown) _MeetingCard(meeting: m)],
              ),
          ],
        );
      },
    );
  }
}

class _MeetingCard extends StatelessWidget {
  final DosenMeeting meeting;
  const _MeetingCard({required this.meeting});

  Widget _chip() {
    switch (meeting.status) {
      case MeetingStatus.upcoming:
        return const LabChip.idle('Akan Datang');
      case MeetingStatus.hadir:
        return const LabChip.live('Hadir');
      case MeetingStatus.terlambat:
        return const LabChip.warn('Terlambat');
      case MeetingStatus.izin:
        return const LabChip.info('Izin');
      case MeetingStatus.alpa:
        return meeting.emphasis
            ? const LabChip(
                'Alpa',
                bg: LabColors.tagRedBg,
                fg: ItlgColors.primary,
                weight: kBold,
                shadow: true,
              )
            : const LabChip.danger('Alpa');
    }
  }

  Color get _noteColor {
    switch (meeting.status) {
      case MeetingStatus.alpa:
        return ItlgColors.primary;
      case MeetingStatus.izin:
        return ItlgColors.secondary;
      case MeetingStatus.terlambat:
        return LabColors.warnText;
      default:
        return LabColors.green;
    }
  }

  @override
  Widget build(BuildContext context) {
    final m = meeting;
    return NeuCard(
      gap: 12,
      children: [
        Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ItlgColors.primary,
                borderRadius: BorderRadius.circular(9),
              ),
              child: Text('${m.number}',
                  style: labText(16, w: kBold, c: Colors.white)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text('Pertemuan ${m.number}', style: labText(14, w: kBold)),
                  Text(m.module,
                      style:
                          labText(11, w: kMedium, c: ItlgColors.textSubtle)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _chip(),
          ],
        ),
        LabMeta(icon: 'calendar', text: m.date),
        if (m.note != null)
          LabMeta(
              icon: m.noteIcon ?? 'info', text: m.note!, color: _noteColor),
      ],
    );
  }
}
