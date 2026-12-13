import 'package:flutter/material.dart';

import '../../../core/services/file_download_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../shared/lab_actions.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_lampiran_card.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Detail Materi Praktikan.
class PraktikanDetailMateriPage extends StatelessWidget {
  final PraktikanNav nav;
  final PrakCourse? course;
  final PrakMeeting? meeting;

  const PraktikanDetailMateriPage({
    super.key,
    required this.nav,
    this.course,
    this.meeting,
  });

  @override
  Widget build(BuildContext context) {
    final sync = PraktikumSyncService.instance;
    return ListenableBuilder(
      listenable: sync,
      builder: (context, _) {
        final c = course != null
            ? sync.courseById(course!.id)
            : sync.courses.first;
        final targetNum = meeting?.number ?? 4;
        final m = c.meetings.firstWhere(
          (e) => e.number == targetNum,
          orElse: () => meeting ?? c.meetings.first,
        );
        final modTitle = m.module.replaceFirst(' • ', ' :\n');
        final dateText = m.date.split(' • ').first;
        final desc = m.description.isNotEmpty ? m.description : c.modulDesc;
        final pdfName = m.materiFile.isNotEmpty
            ? m.materiFile
            : (c.materiFile.isNotEmpty ? c.materiFile : '${c.materiTitle}.pdf');
        final pdfPath = m.modulFiles
            .where((f) => f.name == pdfName)
            .firstOrNull
            ?.path;
        final lampiran = [
          for (final f in m.modulFiles)
            if (f.path != pdfPath) f,
        ];
        final tugasTitle = m.tugasTitle.isNotEmpty
            ? m.tugasTitle
            : c.tugasTitle;
        final deadline = m.tugasDeadline.isNotEmpty
            ? m.tugasDeadline
            : c.tugasDeadline;

        return NeuSubPage(
          onLogoTap: nav.home,
          children: [
            NeuCard(
              children: [
                PrakSpaceRow(
                  left: const LabTag.blue('Materi'),
                  right: LabMeta(icon: 'calendar', text: dateText),
                ),
                LabOverline(overline: 'Praktikum ${c.name}', title: modTitle),
                Text(desc, style: labText(12, c: ItlgColors.textMuted)),
                LabPerson(
                  initials: c.asistenInitials,
                  name: c.asisten,
                  caption: 'Asisten Lab • Diunggah sebelum pertemuan',
                ),
              ],
            ),
            NeuCard(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabSectionTitle(
                    icon: 'book_open',
                    text: 'Berkas Materi',
                  ),
                ),
                NeuSubWell(
                  width: double.infinity,
                  radius: 12,
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        alignment: Alignment.center,
                        decoration: PrakNeu.subCard(radius: 14),
                        child: const LabIcon(
                          'file',
                          size: 32,
                          color: ItlgColors.primary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        pdfName,
                        textAlign: TextAlign.center,
                        style: labText(12, w: kBold),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Berkas materi pertemuan ${m.number}',
                        textAlign: TextAlign.center,
                        style: labText(
                          11,
                          w: kMedium,
                          c: ItlgColors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
                LabButtonPair(
                  left: NeuOutlineButton(
                    icon: 'eye',
                    label: 'Lihat Materi',
                    onTap: () => labShowFilePreview(
                      context,
                      name: pdfName,
                      source: 'Materi Pertemuan ${m.number}',
                      searchFolders: ['materi/${c.id}/modul'],
                      remotePath: pdfPath,
                    ),
                  ),
                  right: LabPrimaryButton(
                    icon: 'download',
                    label: 'Unduh Materi',
                    // Unduh Materi → simpan file nyata lalu "Pop up Materi Diunduh".
                    onTap: () async {
                      final res = await FileDownloadService.instance.downloadFile(
                        fileName: pdfName,
                        source: 'Praktikum ${c.name} • Pertemuan ${m.number}',
                        searchFolders: ['materi/${c.id}/modul'],
                        remotePath: pdfPath,
                        contentLines: [
                          'ITLG MOBILE - MATERI PRAKTIKUM',
                          'Praktikum : ${c.name} (${c.kelas})',
                          'Pertemuan : ${m.number} - ${m.module}',
                          'Tanggal   : $dateText',
                          'Asisten   : ${c.asisten}',
                          'Berkas    : $pdfName',
                          '------------------------------------------------------------',
                          'Ringkasan Materi:',
                          desc,
                          '',
                          'Tugas Terkait: $tugasTitle',
                          'Batas Waktu  : $deadline',
                        ],
                      );
                      if (!context.mounted) return;
                      if (res.success) {
                        labShowResult(
                          context,
                          icon: 'download',
                          title: 'Materi Diunduh',
                          message:
                              'Berkas materi tersimpan di folder Unduhan perangkat anda.',
                        );
                      } else {
                        labToast(context, 'Gagal mengunduh $pdfName');
                      }
                    },
                  ),
                ),
              ],
            ),
            if (lampiran.isNotEmpty)
              PrakLampiranCard(
                title: 'Lampiran Pendukung',
                files: lampiran,
                source: 'Materi Pertemuan ${m.number}',
              ),
            NeuCard(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabSectionTitle(
                    icon: 'clipboard',
                    text: 'Tugas Terkait',
                  ),
                ),
                NeuListItem(
                  flat: true,
                  leading: const NeuIconTile('clipboard'),
                  title: tugasTitle,
                  subtitle: deadline,
                  titleSize: 12,
                  trailing: const LabIcon(
                    'chevron_right',
                    size: 16,
                    color: ItlgColors.primary,
                  ),
                  onTap: () => nav.editTugas(context, course: c, meeting: m),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}
