import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/file_upload_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../shared/lab_actions.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Ujian (UTS / UAS) Tipe 2: Project untuk Praktikan.
/// Praktikan mengisi Nama Project, mengunggah berkas project sesuai batasan file
/// dari Asisten Lab, serta melampirkan link GitHub, Figma, atau link project opsional.
class PraktikanUjianProjectPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse course;
  final PraktikumExamRecord exam;

  const PraktikanUjianProjectPage({
    super.key,
    required this.nav,
    required this.course,
    required this.exam,
  });

  @override
  State<PraktikanUjianProjectPage> createState() =>
      _PraktikanUjianProjectPageState();
}

class _PraktikanUjianProjectPageState extends State<PraktikanUjianProjectPage> {
  final ExamSyncService _examSync = ExamSyncService.instance;

  late final TextEditingController _projectName;
  late final TextEditingController _githubUrl;
  late final TextEditingController _figmaUrl;
  late final TextEditingController _projectUrl;
  late final TextEditingController _note;
  late final List<PrakFile> _files;

  bool _saving = false;
  bool _uploading = false;

  PraktikumExamRecord get _exam =>
      _examSync.examById(widget.exam.id) ?? widget.exam;

  @override
  void initState() {
    super.initState();
    _examSync.addListener(_onChanged);
    _examSync.refreshFromBackend();

    final userId = AuthController.instance.userIdentifier;
    final existing = _examSync.submissionForStudent(widget.exam.id, userId);

    _files = existing != null
        ? List<PrakFile>.from(existing.files)
        : <PrakFile>[];
    _projectName = TextEditingController(text: existing?.projectName ?? '');
    _githubUrl = TextEditingController(text: existing?.githubUrl ?? '');
    _figmaUrl = TextEditingController(text: existing?.figmaUrl ?? '');
    _projectUrl = TextEditingController(text: existing?.projectUrl ?? '');
    _note = TextEditingController(text: existing?.note ?? '');
  }

  @override
  void dispose() {
    _examSync.removeListener(_onChanged);
    _projectName.dispose();
    _githubUrl.dispose();
    _figmaUrl.dispose();
    _projectUrl.dispose();
    _note.dispose();
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _addFile() async {
    final exam = _exam;
    if (!exam.isOpenNow) {
      labToast(
        context,
        exam.isUpcoming
            ? 'Ujian belum dibuka.'
            : 'Waktu pengumpulan ujian sudah ditutup.',
      );
      return;
    }
    if (_files.length >= exam.maxFiles) {
      labToast(
        context,
        'Batas maksimal ${exam.maxFiles} berkas sudah tercapai. Hapus berkas lain terlebih dahulu.',
      );
      return;
    }
    if (_uploading) return;
    setState(() => _uploading = true);

    UploadedDeviceFile? picked;
    try {
      picked = await FileUploadService.instance.pickAndUpload(
        folder: 'ujian/${exam.courseId}/${exam.kind.code}',
        allowedExtensions: exam.allowedExtensions,
        maxFileSizeMb: exam.maxFileSizeMb,
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _uploading = false);
        labToast(context, e.message);
      }
      return;
    } finally {
      if (mounted) setState(() => _uploading = false);
    }

    if (picked == null || !mounted) return;
    if (!picked.uploadedToCloud) {
      labToast(
        context,
        '${picked.name} gagal diunggah ke server. Periksa koneksi lalu coba lagi.',
      );
      return;
    }

    setState(() {
      _files.add(
        PrakFile(
          picked!.name,
          picked.metaLabel,
          path: FileUploadService.instance.remotePathForName(picked.name),
        ),
      );
      if (_projectName.text.trim().isEmpty) {
        final dot = picked.name.lastIndexOf('.');
        _projectName.text =
            dot > 0 ? picked.name.substring(0, dot) : picked.name;
      }
    });
    labToast(context, '${picked.name} berhasil diunggah');
  }

  Future<void> _simpan() async {
    if (_saving) return;
    final exam = _exam;
    if (!exam.isOpenNow) {
      labToast(
        context,
        exam.isUpcoming
            ? '${exam.kind.shortLabel} belum dibuka.'
            : 'Waktu pengumpulan ${exam.kind.shortLabel} sudah ditutup.',
      );
      return;
    }
    if (_projectName.text.trim().length < 3) {
      labToast(context, 'Isi nama project terlebih dahulu (min. 3 karakter)');
      return;
    }
    final hasAnyLink = _githubUrl.text.trim().isNotEmpty ||
        _figmaUrl.text.trim().isNotEmpty ||
        _projectUrl.text.trim().isNotEmpty;
    if (_files.isEmpty && !hasAnyLink) {
      labToast(
        context,
        'Unggah minimal 1 berkas project atau isi tautan project',
      );
      return;
    }
    if (_files.length > exam.maxFiles) {
      labToast(
        context,
        'Jumlah berkas melebihi batas maksimal (${exam.maxFiles} berkas)',
      );
      return;
    }

    setState(() => _saving = true);
    final auth = AuthController.instance;
    try {
      await _examSync.submitProjectExam(
        exam: exam,
        userIdentifier: auth.userIdentifier,
        userName: auth.userName,
        projectName: _projectName.text.trim(),
        files: _files,
        githubUrl: exam.allowProjectLinks ? _githubUrl.text.trim() : '',
        figmaUrl: exam.allowProjectLinks ? _figmaUrl.text.trim() : '',
        projectUrl: exam.allowProjectLinks ? _projectUrl.text.trim() : '',
        note: _note.text.trim(),
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        labToast(context, e.message);
      }
      return;
    }

    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.of(context).maybePop();
    labToast(context, 'Project ${exam.kind.shortLabel} berhasil dikumpulkan');
  }

  @override
  Widget build(BuildContext context) {
    final exam = _exam;
    final userId = AuthController.instance.userIdentifier;
    final existing = _examSync.submissionForStudent(exam.id, userId);
    final submitted = existing != null;
    final isGraded = existing?.isGraded == true;
    final canEdit = exam.isOpenNow;
    final now = DateTime.now();

    Widget statusChip;
    if (isGraded) {
      statusChip = LabChip.live('Dinilai • ${existing!.score}');
    } else if (submitted) {
      statusChip = const LabChip.live('Sudah Dikumpulkan');
    } else if (exam.isUpcoming) {
      statusChip = const LabChip.warn('Belum Dibuka');
    } else if (exam.isClosed) {
      statusChip = const LabChip.idle('Ditutup');
    } else {
      statusChip = const LabChip.warn('Belum Dikumpulkan');
    }

    Widget scheduleNotice;
    if (exam.isUpcoming) {
      scheduleNotice = PrakNotice.warn(
        icon: 'clock',
        text:
            '${exam.kind.shortLabel} belum dibuka. Pengumpulan dibuka mulai '
            '${ExamDateFormat.dateTime(exam.openAt)} (${ExamDateFormat.durationBetween(now, exam.openAt)} lagi).',
      );
    } else if (exam.isClosed) {
      scheduleNotice = submitted
          ? PrakNotice.info(
              icon: 'info',
              text:
                  'Pengumpulan sudah ditutup pada ${ExamDateFormat.dateTime(exam.closeAt)}. '
                  'Berkas project kamu telah tercatat.',
            )
          : PrakNotice.danger(
              icon: 'triangle_alert',
              text:
                  'Waktu pengumpulan ${exam.kind.shortLabel} sudah ditutup pada ${ExamDateFormat.dateTime(exam.closeAt)}.',
            );
    } else {
      scheduleNotice = PrakNotice.warn(
        icon: 'clock',
        text: submitted
            ? 'Pengumpulan masih dapat diperbarui sampai batas tutup. Sisa waktu '
                '${ExamDateFormat.durationBetween(now, exam.closeAt)}.'
            : 'Segera unggah project sebelum batas tutup. Sisa waktu '
                '${ExamDateFormat.durationBetween(now, exam.closeAt)}.',
      );
    }

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        // ── Kartu Info Ujian Project ───────────────────────────────────────
        NeuCard(
          children: [
            PrakSpaceRow(
              left: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  LabTag.red(exam.kind.shortLabel),
                  LabTag.blue('Project'),
                ],
              ),
              right: statusChip,
            ),
            LabOverline(
              overline:
                  'Praktikum ${widget.course.name} • ${widget.course.kelas}',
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
                  icon: 'file',
                  label: 'Maks File',
                  value: '${exam.maxFiles} Berkas',
                ),
                NeuStat(
                  icon: 'cloud_upload_outlined',
                  label: 'Maks Ukuran',
                  value: '${exam.maxFileSizeMb} MB',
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
                LabMeta(
                  icon: 'attach',
                  text: 'Format didukung: ${exam.extensionsLabel}',
                ),
              ],
            ),
          ],
        ),

        // ── Kartu Hasil Penilaian Asisten (bila sudah dinilai) ─────────────
        if (isGraded)
          NeuCard(
            children: [
              const Align(
                alignment: Alignment.centerLeft,
                child: LabSectionTitle(
                  icon: 'trophy',
                  text: 'Hasil Penilaian Asisten',
                ),
              ),
              Center(child: PrakBigScore('${existing!.score}')),
              if (existing.feedback != null && existing.feedback!.isNotEmpty)
                NeuInsetBox(
                  child: LabColumn(
                    gap: 4,
                    children: [
                      Text(
                        'Catatan Evaluasi Asisten :',
                        style: labText(11, w: kBold, c: ItlgColors.primary),
                      ),
                      Text(
                        existing.feedback!,
                        style: labText(12, c: ItlgColors.text),
                      ),
                    ],
                  ),
                ),
            ],
          ),

        scheduleNotice,

        // ── Kartu Form Pengumpulan Project ─────────────────────────────────
        NeuCard(
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'outline_assignment',
                text: submitted
                    ? 'Detail Project Terkumpul'
                    : 'Pengumpulan Project ${exam.kind.shortLabel}',
              ),
            ),
            PrakField(
              label: 'Nama Project',
              child: AbsorbPointer(
                absorbing: !canEdit,
                child: PrakInput(
                  controller: _projectName,
                  hint:
                      'Contoh: Aplikasi ${widget.course.name} - ${AuthController.instance.userName}',
                ),
              ),
            ),
            if (canEdit) ...[
              PrakField(
                label: 'Unggah File Project (${_files.length} / ${exam.maxFiles})',
                child: PrakUploadBox(
                  title: _files.length >= exam.maxFiles
                      ? 'Batas ${exam.maxFiles} Berkas Tercapai'
                      : (submitted
                          ? 'Tambah atau Ganti Berkas Project'
                          : 'Tarik atau Pilih Berkas Project'),
                  subtitle:
                      'Format: ${exam.extensionsLabel} • Maks ${exam.maxFileSizeMb} MB',
                  onTap: _addFile,
                ),
              ),
              NeuOutlineButton(
                icon: 'add_outline',
                label: _uploading
                    ? 'Mengunggah Berkas…'
                    : 'Unggah Berkas (${_files.length}/${exam.maxFiles})',
                large: true,
                onTap: _files.length >= exam.maxFiles ? null : _addFile,
              ),
            ],
            PrakField(
              label: 'Berkas Terunggah (${_files.length} / ${exam.maxFiles})',
              child: _files.isEmpty
                  ? Text(
                      'Belum ada berkas yang diunggah.',
                      style: labText(12, c: LabColors.textGrey),
                    )
                  : LabColumn(
                      gap: 8,
                      children: [
                        for (final f in _files)
                          GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTap: () => labShowFilePreview(
                              context,
                              name: f.name,
                              size: f.meta,
                              source:
                                  '${exam.kind.shortLabel} • ${widget.course.name}',
                              searchFolders: [
                                'ujian/${exam.courseId}/${exam.kind.code}',
                              ],
                            ),
                            child: PrakFileItem(
                              name: f.name,
                              meta: f.meta,
                              action: canEdit ? 'delete_filled' : 'download',
                              onAction: canEdit
                                  ? () => setState(() => _files.remove(f))
                                  : () => labShowFilePreview(
                                        context,
                                        name: f.name,
                                        size: f.meta,
                                        source:
                                            '${exam.kind.shortLabel} • ${widget.course.name}',
                                        searchFolders: [
                                          'ujian/${exam.courseId}/${exam.kind.code}',
                                        ],
                                      ),
                            ),
                          ),
                      ],
                    ),
            ),
            if (exam.allowProjectLinks) ...[
              PrakField(
                label: 'Link GitHub (Opsional)',
                child: AbsorbPointer(
                  absorbing: !canEdit,
                  child: PrakInput(
                    controller: _githubUrl,
                    leadingIcon: 'link_chain',
                    hint: 'https://github.com/username/project (opsional)',
                    textColor: ItlgColors.textMuted,
                  ),
                ),
              ),
              PrakField(
                label: 'Link Figma (Opsional)',
                child: AbsorbPointer(
                  absorbing: !canEdit,
                  child: PrakInput(
                    controller: _figmaUrl,
                    leadingIcon: 'link_chain',
                    hint: 'https://figma.com/file/... (opsional)',
                    textColor: ItlgColors.textMuted,
                  ),
                ),
              ),
              PrakField(
                label: 'Link Project Lainnya (Opsional)',
                child: AbsorbPointer(
                  absorbing: !canEdit,
                  child: PrakInput(
                    controller: _projectUrl,
                    leadingIcon: 'link_chain',
                    hint: 'https://... link demo, drive, atau live app (opsional)',
                    textColor: ItlgColors.textMuted,
                  ),
                ),
              ),
            ],
          ],
        ),

        // ── Kartu Catatan untuk Asisten Lab ────────────────────────────────
        NeuCard(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'note',
                text: 'Catatan Untuk Asisten Lab',
              ),
            ),
            PrakField(
              label: 'Catatan :',
              child: AbsorbPointer(
                absorbing: !canEdit,
                child: PrakTextArea(
                  controller: _note,
                  hint: 'Tulis penjelasan singkat project atau catatan (opsional)',
                ),
              ),
            ),
          ],
        ),

        // ── Tombol Kumpulkan ───────────────────────────────────────────────
        if (canEdit)
          LabPrimaryButton(
            icon: 'check',
            label: _saving
                ? 'Menyimpan…'
                : (submitted
                    ? 'Simpan Perubahan ${exam.kind.shortLabel}'
                    : 'Kumpulkan Project ${exam.kind.shortLabel}'),
            large: true,
            onTap: _simpan,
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
}
