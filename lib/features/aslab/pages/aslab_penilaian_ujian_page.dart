import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../../shared/lab_actions.dart';
import '../aslab_nav.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Penilaian Project UTS / UAS oleh Asisten Lab.
class AslabPenilaianUjianPage extends StatefulWidget {
  final AslabNav nav;
  final PraktikumExamRecord exam;
  final ExamSubmissionRecord submission;

  const AslabPenilaianUjianPage({
    super.key,
    required this.nav,
    required this.exam,
    required this.submission,
  });

  @override
  State<AslabPenilaianUjianPage> createState() =>
      _AslabPenilaianUjianPageState();
}

class _AslabPenilaianUjianPageState extends State<AslabPenilaianUjianPage> {
  static const List<(String, String, int)> _rubrik = [
    ('Kesesuaian & Fitur Project', 'Memenuhi kebutuhan dan alur project ujian', 40),
    ('Kualitas Implementasi', 'Kode/desain rapi, berjalan lancar tanpa error', 40),
    ('Dokumentasi & Kelengkapan', 'Berkas, tautan, dan penjelasan lengkap', 20),
  ];

  late final List<TextEditingController> _scores;
  late final TextEditingController _catatan;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final prev = widget.submission.score;
    if (prev != null) {
      final s0 = ((prev * 40) / 100).round().clamp(0, 40);
      final s1 = ((prev * 40) / 100).round().clamp(0, 40);
      final s2 = (prev - s0 - s1).clamp(0, 20);
      _scores = [
        TextEditingController(text: '$s0'),
        TextEditingController(text: '$s1'),
        TextEditingController(text: '$s2'),
      ];
    } else {
      _scores = [for (final _ in _rubrik) TextEditingController()];
    }
    _catatan = TextEditingController(text: widget.submission.feedback ?? '');
  }

  @override
  void dispose() {
    for (final c in _scores) {
      c.dispose();
    }
    _catatan.dispose();
    super.dispose();
  }

  int _val(int i) =>
      (int.tryParse(_scores[i].text.trim()) ?? 0).clamp(0, _rubrik[i].$3);

  int get _total {
    var t = 0;
    for (var i = 0; i < _rubrik.length; i++) {
      t += _val(i);
    }
    return t;
  }

  Future<void> _simpan() async {
    if (_saving) return;
    if (NilaiSyncService.instance.isCourseValidated(widget.exam.courseId)) {
      labToast(
        context,
        'Nilai kelas ini sudah divalidasi dosen dan tidak dapat diubah',
        error: true,
      );
      return;
    }
    for (var i = 0; i < _rubrik.length; i++) {
      final raw = _scores[i].text.trim();
      final v = int.tryParse(raw);
      if (raw.isEmpty || v == null || v < 0 || v > _rubrik[i].$3) {
        labToast(
          context,
          'Nilai "${_rubrik[i].$1}" harus bilangan bulat 0–${_rubrik[i].$3}',
        );
        return;
      }
    }
    if (_catatan.text.trim().length < 5) {
      labToast(context, 'Tulis catatan evaluasi untuk praktikan (min. 5 karakter)');
      return;
    }

    setState(() => _saving = true);
    try {
      await ExamSyncService.instance.gradeProjectSubmission(
        exam: widget.exam,
        userIdentifier: widget.submission.userIdentifier,
        userName: widget.submission.userName,
        score: _total,
        feedback: _catatan.text.trim(),
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        labToast(context, e.message);
      }
      return;
    }

    if (!mounted) return;
    Navigator.of(context).maybePop();
    labToast(
      context,
      'Nilai ${widget.exam.kind.shortLabel} ${widget.submission.userName} disimpan: $_total / 100',
    );
  }

  String _normalizeUrl(String url) =>
      url.startsWith('http://') || url.startsWith('https://')
          ? url
          : 'https://$url';

  @override
  Widget build(BuildContext context) {
    final exam = widget.exam;
    final course = PraktikumSyncService.instance.courseById(exam.courseId);
    final sub = ExamSyncService.instance
            .submissionForStudent(exam.id, widget.submission.userIdentifier) ??
        widget.submission;

    final hasLinks = sub.githubUrl.isNotEmpty ||
        sub.figmaUrl.isNotEmpty ||
        sub.projectUrl.isNotEmpty;

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        NeuCard(
          children: [
            PrakSpaceRow(
              left: LabTag.red('${exam.kind.shortLabel} • Project'),
              right: sub.isGraded
                  ? LabChip.live('Sudah Dinilai • ${sub.score}')
                  : const LabChip.warn('Belum Dinilai'),
            ),
            LabOverline(
              overline: 'Praktikum ${course.name} • ${course.kelas}',
              title: sub.projectName.isNotEmpty ? sub.projectName : exam.title,
            ),
            LabPerson(
              initials: sub.initials,
              name: sub.userName,
              caption: '${sub.userIdentifier} • ${course.kelas}',
            ),
            if (sub.note.isNotEmpty)
              LabMeta(
                icon: 'note',
                text: 'Catatan praktikan: ${sub.note}',
              ),
            LabMeta(
              icon: 'clock',
              text: 'Dikumpulkan ${ExamDateFormat.dateTime(sub.updatedAt)}',
            ),
          ],
        ),
        NeuCard(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'download',
                text: 'Berkas & Tautan Project',
              ),
            ),
            LabColumn(
              gap: 8,
              children: [
                for (final f in sub.files)
                  NeuListItem(
                    flat: true,
                    leading: const NeuIconTile('file'),
                    title: f.name,
                    subtitle: f.meta,
                    titleSize: 12,
                    trailing: const LabIcon(
                      'download',
                      size: 18,
                      color: ItlgColors.primary,
                    ),
                    onTap: () => labShowFilePreview(
                      context,
                      name: f.name,
                      size: f.meta,
                      source: '${exam.kind.shortLabel} • ${sub.userName}',
                      remotePath: f.path ?? '',
                    ),
                  ),
                if (sub.githubUrl.isNotEmpty)
                  NeuListItem(
                    flat: true,
                    leading: const NeuIconTile('link_chain'),
                    title: sub.githubUrl,
                    subtitle: 'Tautan GitHub',
                    titleSize: 12,
                    trailing: const LabIcon(
                      'chevron_right',
                      size: 18,
                      color: ItlgColors.primary,
                    ),
                    onTap: () => labShowLink(
                      context,
                      url: _normalizeUrl(sub.githubUrl),
                    ),
                  ),
                if (sub.figmaUrl.isNotEmpty)
                  NeuListItem(
                    flat: true,
                    leading: const NeuIconTile('link_chain'),
                    title: sub.figmaUrl,
                    subtitle: 'Tautan Figma / Desain',
                    titleSize: 12,
                    trailing: const LabIcon(
                      'chevron_right',
                      size: 18,
                      color: ItlgColors.primary,
                    ),
                    onTap: () => labShowLink(
                      context,
                      url: _normalizeUrl(sub.figmaUrl),
                    ),
                  ),
                if (sub.projectUrl.isNotEmpty)
                  NeuListItem(
                    flat: true,
                    leading: const NeuIconTile('link_chain'),
                    title: sub.projectUrl,
                    subtitle: 'Tautan Project Lainnya',
                    titleSize: 12,
                    trailing: const LabIcon(
                      'chevron_right',
                      size: 18,
                      color: ItlgColors.primary,
                    ),
                    onTap: () => labShowLink(
                      context,
                      url: _normalizeUrl(sub.projectUrl),
                    ),
                  ),
                if (sub.files.isEmpty && !hasLinks)
                  Text(
                    'Belum ada berkas atau tautan yang dikirim.',
                    style: labText(12, c: ItlgColors.textSubtle),
                  ),
              ],
            ),
          ],
        ),
        NeuCard(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'clipboard',
                text: 'Rubrik Penilaian',
              ),
            ),
            for (var i = 0; i < _rubrik.length; i++)
              LabColumn(
                gap: 8,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: LabColumn(
                          gap: 2,
                          children: [
                            Text(_rubrik[i].$1, style: labText(12, w: kBold)),
                            Text(
                              _rubrik[i].$2,
                              style: labText(
                                11,
                                w: kMedium,
                                c: ItlgColors.textSubtle,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      AslabScoreInput(
                        controller: _scores[i],
                        max: _rubrik[i].$3,
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ),
                  PrakTrack(
                    fraction: _val(i) / _rubrik[i].$3,
                    color: ItlgColors.primary,
                  ),
                ],
              ),
            const PrakDivider(),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Text(
                    'Total Nilai',
                    style: labText(16, w: kBold, c: Colors.black),
                  ),
                ),
                Text(
                  '$_total',
                  style: labText(22, w: kBold, c: ItlgColors.primary),
                ),
                const SizedBox(width: 4),
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: Text(
                    '/ 100',
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                  ),
                ),
              ],
            ),
          ],
        ),
        NeuCard(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'chat_bubble',
                text: 'Feedback untuk Praktikan',
              ),
            ),
            PrakField(
              label: 'Catatan Evaluasi :',
              child: PrakTextArea(
                controller: _catatan,
                height: 112,
                hint: 'Tulis catatan evaluasi project praktikan...',
              ),
            ),
          ],
        ),
        LabPrimaryButton(
          icon: 'check',
          label: _saving ? 'Menyimpan…' : 'Simpan Nilai ${exam.kind.shortLabel}',
          large: true,
          onTap: _simpan,
        ),
      ],
    );
  }
}
