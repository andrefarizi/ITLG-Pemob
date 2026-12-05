import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/praktikan_store.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Buat / Edit Ujian (UTS & UAS) untuk Asisten Lab.
/// Mendukung 2 tipe:
///   1. Pilihan Ganda (ABC) — seperti fitur tambah kuis
///   2. Project — pengumpulan berkas + nama project + link GitHub/Figma/Project
class AslabBuatUjianPage extends StatefulWidget {
  final AslabNav nav;
  final String courseId;
  final ExamKind? initialKind;
  final PraktikumExamRecord? existing;

  const AslabBuatUjianPage({
    super.key,
    required this.nav,
    required this.courseId,
    this.initialKind,
    this.existing,
  });

  @override
  State<AslabBuatUjianPage> createState() => _AslabBuatUjianPageState();
}

class _AslabBuatUjianPageState extends State<AslabBuatUjianPage> {
  static const List<(String, String)> _kindOptions = [
    ('trophy', 'UTS'),
    ('school_outline', 'UAS'),
  ];
  static const List<(String, String)> _typeOptions = [
    ('question', 'Pilihan Ganda (ABC)'),
    ('code_tags', 'Project (File & Link)'),
  ];
  static const List<int> _durationValues = [30, 45, 60, 90, 120];
  static const List<int> _maxFileValues = [1, 2, 3, 5, 10];
  static const List<int> _maxSizeValues = [5, 10, 15, 20];
  static const List<String> _allFormatOptions = [
    'pdf',
    'zip',
    'png',
    'jpg',
    'pptx',
    'docx',
  ];
  static const List<String> _letters = ['A', 'B', 'C', 'D'];

  late ExamKind _kind;
  late ExamType _type;
  late DateTime _openAt;
  late DateTime _closeAt;
  int _durationIdx = 2; // 60 menit
  int _maxFilesIdx = 2; // 3 file
  int _maxSizeIdx = 1; // 10 MB
  late Set<String> _selectedExts;
  bool _allowProjectLinks = true;

  // Editor soal pilihan ganda
  final List<PrakQuestion> _questions = [];
  int? _editingQuestionIdx;
  int _kunci = 0;

  final TextEditingController _judul = TextEditingController();
  final TextEditingController _deskripsi = TextEditingController();
  final TextEditingController _tanya = TextEditingController();
  final List<TextEditingController> _opsi = [
    for (var i = 0; i < 4; i++) TextEditingController(),
  ];

  bool _saving = false;
  bool get _isEdit => widget.existing != null;

  @override
  void initState() {
    super.initState();
    final ex = widget.existing;
    final course = PraktikumSyncService.instance.courseById(widget.courseId);

    if (ex != null) {
      _kind = ex.kind;
      _type = ex.type;
      _judul.text = ex.title;
      _deskripsi.text = ex.description;
      _openAt = ex.openAt;
      _closeAt = ex.closeAt;
      final dIdx = _durationValues.indexOf(ex.durationMinutes);
      _durationIdx = dIdx >= 0 ? dIdx : 2;
      final mfIdx = _maxFileValues.indexOf(ex.maxFiles);
      _maxFilesIdx = mfIdx >= 0 ? mfIdx : 2;
      final msIdx = _maxSizeValues.indexOf(ex.maxFileSizeMb);
      _maxSizeIdx = msIdx >= 0 ? msIdx : 1;
      _selectedExts = ex.allowedExtensions.map((e) => e.toLowerCase()).toSet();
      if (_selectedExts.isEmpty) _selectedExts = {'pdf', 'zip'};
      _allowProjectLinks = ex.allowProjectLinks;
      _questions.addAll(ex.questions);
    } else {
      final hasUts =
          ExamSyncService.instance.examFor(widget.courseId, ExamKind.uts) !=
              null;
      _kind = widget.initialKind ?? (hasUts ? ExamKind.uas : ExamKind.uts);
      _type = ExamType.pilgan;
      _judul.text = '${_kind.shortLabel} Praktikum ${course.name}';
      final now = DateTime.now();
      _openAt = DateTime(now.year, now.month, now.day, now.hour, now.minute);
      _closeAt = _openAt.add(const Duration(days: 7));
      _selectedExts = {'pdf', 'zip', 'png', 'jpg', 'pptx', 'docx'};
      _allowProjectLinks = true;
    }
  }

  @override
  void dispose() {
    _judul.dispose();
    _deskripsi.dispose();
    _tanya.dispose();
    for (final c in _opsi) {
      c.dispose();
    }
    super.dispose();
  }

  void _onKindChanged(int index) {
    if (_isEdit) return;
    final nextKind = index == 0 ? ExamKind.uts : ExamKind.uas;
    final course = PraktikumSyncService.instance.courseById(widget.courseId);
    final prevDefault = '${_kind.shortLabel} Praktikum ${course.name}';
    setState(() {
      _kind = nextKind;
      if (_judul.text.trim().isEmpty || _judul.text.trim() == prevDefault) {
        _judul.text = '${_kind.shortLabel} Praktikum ${course.name}';
      }
    });
  }

  Future<void> _pickDate({required bool isOpen}) async {
    final current = isOpen ? _openAt : _closeAt;
    final picked = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2024, 1, 1),
      lastDate: DateTime(2032, 12, 31),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: ItlgColors.primary,
            onPrimary: Colors.white,
            surface: ItlgColors.surfaceWhite,
            onSurface: ItlgColors.text,
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        picked.year,
        picked.month,
        picked.day,
        current.hour,
        current.minute,
      );
      if (isOpen) {
        _openAt = updated;
        if (!_closeAt.isAfter(_openAt)) {
          _closeAt = _openAt.add(const Duration(hours: 2));
        }
      } else {
        _closeAt = updated;
      }
    });
  }

  Future<void> _pickTime({required bool isOpen}) async {
    final current = isOpen ? _openAt : _closeAt;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: const ColorScheme.light(
            primary: ItlgColors.primary,
            onPrimary: Colors.white,
            surface: ItlgColors.surfaceWhite,
            onSurface: ItlgColors.text,
          ),
        ),
        child: child ?? const SizedBox.shrink(),
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      final updated = DateTime(
        current.year,
        current.month,
        current.day,
        picked.hour,
        picked.minute,
      );
      if (isOpen) {
        _openAt = updated;
      } else {
        _closeAt = updated;
      }
    });
  }

  Future<void> _pickList(
    String title,
    List<String> options,
    int selected,
    ValueChanged<int> onPicked,
  ) async {
    final i = await prakShowPicker(
      context,
      title: title,
      options: options,
      selected: selected,
    );
    if (i != null && mounted) setState(() => onPicked(i));
  }

  /// Simpan atau perbarui soal yang sedang ditulis di editor.
  /// Mengembalikan pesan error jika form terisi sebagian, atau null bila aman.
  String? _commitCurrentQuestion({bool requireNonEmpty = false}) {
    final qText = _tanya.text.trim();
    final opts = [for (final c in _opsi) c.text.trim()];
    final allEmpty = qText.isEmpty && opts.every((o) => o.isEmpty);
    if (allEmpty) {
      return requireNonEmpty
          ? 'Tulis pertanyaan dan keempat pilihan jawaban (A–D)'
          : null;
    }
    final numLabel = _editingQuestionIdx != null
        ? _editingQuestionIdx! + 1
        : _questions.length + 1;
    if (qText.isEmpty) return 'Tulis pertanyaan Soal $numLabel';
    if (opts.any((o) => o.isEmpty)) {
      return 'Isi keempat pilihan jawaban (A, B, C, D) pada Soal $numLabel';
    }
    final question = PrakQuestion(qText, opts, _kunci);
    if (_editingQuestionIdx != null) {
      _questions[_editingQuestionIdx!] = question;
      _editingQuestionIdx = null;
    } else {
      _questions.add(question);
    }
    _tanya.clear();
    for (final c in _opsi) {
      c.clear();
    }
    _kunci = 0;
    return null;
  }

  void _editQuestion(int index) {
    final q = _questions[index];
    setState(() {
      _editingQuestionIdx = index;
      _tanya.text = q.text;
      for (var i = 0; i < 4; i++) {
        _opsi[i].text = i < q.options.length ? q.options[i] : '';
      }
      _kunci = q.answer.clamp(0, 3);
    });
  }

  void _removeQuestion(int index) {
    setState(() {
      _questions.removeAt(index);
      if (_editingQuestionIdx == index) {
        _editingQuestionIdx = null;
        _tanya.clear();
        for (final c in _opsi) {
          c.clear();
        }
        _kunci = 0;
      } else if (_editingQuestionIdx != null && _editingQuestionIdx! > index) {
        _editingQuestionIdx = _editingQuestionIdx! - 1;
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    final title = _judul.text.trim();
    if (title.length < 4) {
      labToast(context, 'Isi judul ${_kind.shortLabel} (minimal 4 karakter)');
      return;
    }
    if (!_closeAt.isAfter(_openAt)) {
      labToast(context, 'Waktu ditutup harus lebih akhir dari waktu dibuka');
      return;
    }

    if (_type == ExamType.pilgan) {
      final err = _commitCurrentQuestion();
      if (err != null) {
        labToast(context, err);
        return;
      }
      if (_questions.isEmpty) {
        labToast(
          context,
          'Tambahkan minimal 1 soal pilihan ganda beserta 4 opsi jawaban',
        );
        return;
      }
    } else {
      if (_deskripsi.text.trim().length < 10) {
        labToast(
          context,
          'Tulis instruksi/ketentuan project (minimal 10 karakter)',
        );
        return;
      }
      if (_selectedExts.isEmpty) {
        labToast(context, 'Pilih minimal 1 format berkas yang diizinkan');
        return;
      }
    }

    // Cek jika membuat jenis ujian yang sudah ada (bukan mode edit)
    if (!_isEdit) {
      final conflict = ExamSyncService.instance.examFor(widget.courseId, _kind);
      if (conflict != null) {
        final ok = await labShowConfirmDialog(
          context,
          icon: 'triangle_alert',
          title: 'Timpa ${_kind.shortLabel} yang Sudah Ada?',
          message:
              '${_kind.shortLabel} "${conflict.title}" sudah ada pada praktikum ini. '
              'Menyimpan akan mengganti konfigurasi ${_kind.shortLabel} tersebut.',
          cancelLabel: 'Batal',
          confirmLabel: 'Ya, Perbarui',
        );
        if (!ok || !mounted) return;
      }
    }

    setState(() => _saving = true);
    final now = DateTime.now();
    final record = PraktikumExamRecord(
      id: widget.existing?.id ??
          PraktikumExamRecord.buildId(widget.courseId, _kind),
      courseId: widget.courseId,
      kind: _kind,
      type: _type,
      title: title,
      description: _deskripsi.text.trim(),
      openAt: _openAt,
      closeAt: _closeAt,
      durationMinutes: _durationValues[_durationIdx],
      maxFiles: _maxFileValues[_maxFilesIdx],
      maxFileSizeMb: _maxSizeValues[_maxSizeIdx],
      allowedExtensions: _selectedExts.toList(),
      allowProjectLinks: _allowProjectLinks,
      questions: _type == ExamType.pilgan
          ? List<PrakQuestion>.from(_questions)
          : const [],
      createdBy: AuthController.instance.userName,
      createdAt: widget.existing?.createdAt ?? now,
      updatedAt: now,
    );

    bool synced;
    try {
      synced = await ExamSyncService.instance.saveExamFromAslab(record);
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
      synced
          ? (_isEdit
              ? '${_kind.shortLabel} berhasil diperbarui'
              : '${_kind.shortLabel} berhasil diterbitkan ke praktikan')
          : '${_kind.shortLabel} tersimpan (jalankan schema.sql untuk sinkron Supabase)',
    );
  }

  Future<void> _deleteExam() async {
    final ex = widget.existing;
    if (ex == null || _saving) return;
    final ok = await labShowConfirmDialog(
      context,
      icon: 'delete_filled',
      title: 'Hapus ${ex.kind.shortLabel}?',
      message:
          'Ujian "${ex.title}" beserta seluruh data pengerjaan praktikan akan dihapus permanen.',
      cancelLabel: 'Batal',
      confirmLabel: 'Ya, Hapus',
    );
    if (!ok || !mounted) return;
    setState(() => _saving = true);
    try {
      await ExamSyncService.instance.deleteExamFromAslab(ex.id);
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        labToast(context, e.message);
      }
      return;
    }
    if (!mounted) return;
    Navigator.of(context).maybePop();
    labToast(context, '${ex.kind.shortLabel} telah dihapus');
  }

  @override
  Widget build(BuildContext context) {
    final course = PraktikumSyncService.instance.courseById(widget.courseId);
    final validRange = _closeAt.isAfter(_openAt);

    return NeuSubPage(
      onLogoTap: widget.nav.home,
      children: [
        // ── Kartu 1: Pengaturan Dasar & Tipe Ujian ──────────────────────────
        NeuCard(
          children: [
            LabOverline(
              overline: 'Praktikum ${course.name} • ${course.kelas}',
              title: _isEdit
                  ? 'Edit ${_kind.shortLabel}'
                  : 'Buat Ujian (UTS / UAS)',
            ),
            PrakField(
              label: 'Jenis Ujian',
              child: _isEdit
                  ? Align(
                      alignment: Alignment.centerLeft,
                      child: LabTag.red(_kind.fullLabel),
                    )
                  : PrakOptionChips(
                      options: _kindOptions,
                      index: _kind == ExamKind.uts ? 0 : 1,
                      onChanged: _onKindChanged,
                    ),
            ),
            PrakField(
              label: 'Tipe Ujian',
              child: PrakOptionChips(
                options: _typeOptions,
                index: _type == ExamType.pilgan ? 0 : 1,
                onChanged: (i) => setState(() {
                  _type = i == 0 ? ExamType.pilgan : ExamType.project;
                }),
              ),
            ),
            PrakField(
              label: 'Judul ${_kind.shortLabel}',
              child: PrakInput(
                controller: _judul,
                hint: 'Contoh: ${_kind.shortLabel} Praktikum ${course.name}',
              ),
            ),
            PrakField(
              label: 'Deskripsi & Instruksi :',
              child: PrakTextArea(
                controller: _deskripsi,
                height: 88,
                hint: _type == ExamType.pilgan
                    ? 'Tulis petunjuk pengerjaan soal pilihan ganda...'
                    : 'Tulis ketentuan project, kriteria penilaian, dan format laporan...',
              ),
            ),
          ],
        ),

        // ── Kartu 2: Jadwal Buka & Tutup Ujian ──────────────────────────────
        NeuCard(
          children: [
            const Align(
              alignment: Alignment.centerLeft,
              child: LabSectionTitle(
                icon: 'calendar',
                text: 'Waktu Buka & Tutup',
              ),
            ),
            PrakField(
              label: 'Dibuka Pada',
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: _DateTimeTile(
                      icon: 'calendar',
                      value: ExamDateFormat.shortDate(_openAt),
                      onTap: () => _pickDate(isOpen: true),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: _DateTimeTile(
                      icon: 'clock',
                      value: ExamDateFormat.time(_openAt),
                      onTap: () => _pickTime(isOpen: true),
                    ),
                  ),
                ],
              ),
            ),
            PrakField(
              label: 'Ditutup Pada',
              child: Row(
                children: [
                  Expanded(
                    flex: 6,
                    child: _DateTimeTile(
                      icon: 'calendar',
                      value: ExamDateFormat.shortDate(_closeAt),
                      onTap: () => _pickDate(isOpen: false),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 4,
                    child: _DateTimeTile(
                      icon: 'clock',
                      value: ExamDateFormat.time(_closeAt),
                      onTap: () => _pickTime(isOpen: false),
                    ),
                  ),
                ],
              ),
            ),
            if (!validRange)
              const PrakNotice.danger(
                icon: 'triangle_alert',
                text:
                    'Waktu tutup harus lebih akhir dari waktu buka agar praktikan dapat mengakses ujian.',
              )
            else
              PrakNotice.info(
                icon: 'clock',
                text:
                    'Rentang akses dibuka selama ${ExamDateFormat.durationBetween(_openAt, _closeAt)} '
                    '(${ExamDateFormat.dateTime(_openAt)} – ${ExamDateFormat.dateTime(_closeAt)}).',
              ),
          ],
        ),

        // ── Kartu 3: Konfigurasi Spesifik Tipe ──────────────────────────────
        if (_type == ExamType.pilgan) ...[
          _pilganSettingsCard(),
          if (_questions.isNotEmpty) _savedQuestionsCard(),
          _questionEditorCard(),
        ] else
          _projectSettingsCard(),

        // ── Tombol Aksi Utama ───────────────────────────────────────────────
        LabColumn(
          gap: 12,
          children: [
            LabPrimaryButton(
              icon: _isEdit ? 'check' : 'send',
              label: _saving
                  ? 'Menyimpan…'
                  : (_isEdit
                      ? 'Simpan Perubahan ${_kind.shortLabel}'
                      : 'Terbitkan ${_kind.shortLabel}'),
              large: true,
              onTap: _save,
            ),
            if (_isEdit)
              LabSoftDangerButton(
                icon: 'delete_filled',
                label: 'Hapus ${_kind.shortLabel}',
                onTap: _deleteExam,
              ),
          ],
        ),
      ],
    );
  }

  Widget _pilganSettingsCard() {
    final labels = [for (final m in _durationValues) '$m menit'];
    return NeuCard(
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: LabSectionTitle(
            icon: 'question',
            text: 'Pengaturan Pilihan Ganda',
          ),
        ),
        PrakField(
          label: 'Durasi Pengerjaan (Timer)',
          child: PrakSelect(
            value: labels[_durationIdx],
            onTap: () => _pickList(
              'Durasi Pengerjaan',
              labels,
              _durationIdx,
              (i) => _durationIdx = i,
            ),
          ),
        ),
        PrakNotice.info(
          icon: 'info',
          text:
              'Praktikan hanya dapat mengerjakan 1 kali selama rentang jadwal ujian. '
              'Nilai dihitung otomatis berdasarkan kunci jawaban.',
        ),
      ],
    );
  }

  Widget _savedQuestionsCard() {
    return NeuCard(
      children: [
        PrakSpaceRow(
          left: const LabSectionTitle(
            icon: 'clipboard',
            text: 'Daftar Soal Tersimpan',
          ),
          right: LabTag.red('${_questions.length} Soal'),
        ),
        LabColumn(
          gap: 8,
          children: [
            for (var i = 0; i < _questions.length; i++)
              NeuListItem(
                flat: true,
                leading: PrakNumberTile('${i + 1}'),
                title: _questions[i].text,
                subtitle:
                    'Kunci: ${_letters[_questions[i].answer.clamp(0, 3)]} • '
                    '${_questions[i].options[_questions[i].answer.clamp(0, 3)]}',
                titleSize: 12,
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _editQuestion(i),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: LabIcon(
                          'pencil',
                          size: 16,
                          color: ItlgColors.secondary,
                        ),
                      ),
                    ),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => _removeQuestion(i),
                      child: const Padding(
                        padding: EdgeInsets.all(6),
                        child: LabIcon(
                          'delete_filled',
                          size: 16,
                          color: ItlgColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                onTap: () => _editQuestion(i),
              ),
          ],
        ),
      ],
    );
  }

  Widget _questionEditorCard() {
    final currentNum = _editingQuestionIdx != null
        ? _editingQuestionIdx! + 1
        : _questions.length + 1;
    return NeuCard(
      children: [
        PrakSpaceRow(
          left: LabSectionTitle(
            icon: 'clipboard',
            text: _editingQuestionIdx != null
                ? 'Edit Soal $currentNum'
                : 'Soal $currentNum',
          ),
          right: const PrakSideLink('Pilihan Ganda'),
        ),
        PrakField(
          label: 'Pertanyaan :',
          child: PrakTextArea(
            controller: _tanya,
            height: 76,
            hint: 'Tulis pertanyaan soal di sini...',
          ),
        ),
        LabColumn(
          gap: 8,
          children: [
            for (var i = 0; i < 4; i++)
              _ExamOptionRow(
                letter: _letters[i],
                controller: _opsi[i],
                isKey: i == _kunci,
                onSetKey: () => setState(() => _kunci = i),
              ),
          ],
        ),
        NeuOutlineButton(
          icon: _editingQuestionIdx != null ? 'check' : 'add_outline',
          label: _editingQuestionIdx != null
              ? 'Simpan Perubahan Soal $currentNum'
              : 'Tambah Soal',
          large: true,
          onTap: () {
            final err = _commitCurrentQuestion(requireNonEmpty: true);
            if (err != null) {
              labToast(context, err);
              return;
            }
            setState(() {});
            labToast(
              context,
              'Soal tersimpan (total ${_questions.length} soal)',
            );
          },
        ),
      ],
    );
  }

  Widget _projectSettingsCard() {
    final maxFileLabels = [for (final n in _maxFileValues) 'Maksimal $n berkas'];
    final maxSizeLabels = [for (final mb in _maxSizeValues) 'Maksimal $mb MB / berkas'];
    return NeuCard(
      children: [
        const Align(
          alignment: Alignment.centerLeft,
          child: LabSectionTitle(
            icon: 'code_tags',
            text: 'Pengaturan Pengumpulan Project',
          ),
        ),
        PrakField(
          label: 'Batasan Jumlah File',
          child: PrakSelect(
            value: maxFileLabels[_maxFilesIdx],
            onTap: () => _pickList(
              'Batasan Jumlah File',
              maxFileLabels,
              _maxFilesIdx,
              (i) => _maxFilesIdx = i,
            ),
          ),
        ),
        PrakField(
          label: 'Batas Ukuran per File',
          child: PrakSelect(
            value: maxSizeLabels[_maxSizeIdx],
            onTap: () => _pickList(
              'Batas Ukuran File',
              maxSizeLabels,
              _maxSizeIdx,
              (i) => _maxSizeIdx = i,
            ),
          ),
        ),
        PrakField(
          label: 'Format File yang Diizinkan',
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final ext in _allFormatOptions)
                _FormatChip(
                  label: ext.toUpperCase(),
                  selected: _selectedExts.contains(ext),
                  onTap: () => setState(() {
                    if (_selectedExts.contains(ext)) {
                      if (_selectedExts.length > 1) {
                        _selectedExts.remove(ext);
                      } else {
                        labToast(context, 'Minimal 1 format harus dipilih');
                      }
                    } else {
                      _selectedExts.add(ext);
                    }
                  }),
                ),
            ],
          ),
        ),
        NeuInsetBox(
          child: Row(
            children: [
              Expanded(
                child: LabColumn(
                  gap: 2,
                  children: [
                    Text(
                      'Tautan Project (Opsional)',
                      style: labText(12, w: kBold),
                    ),
                    Text(
                      'Izinkan praktikan melampirkan link GitHub, Figma, atau tautan project lainnya',
                      style: labText(11, c: ItlgColors.textSubtle),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              AslabToggle(
                value: _allowProjectLinks,
                onChanged: (v) => setState(() => _allowProjectLinks = v),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Tombol pemilih tanggal/jam bergaya Neumorphism (serasi dengan PrakSelect).
class _DateTimeTile extends StatelessWidget {
  final String icon;
  final String value;
  final VoidCallback onTap;

  const _DateTimeTile({
    required this.icon,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: NeuSubWell(
        height: 44,
        radius: 12,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Row(
          children: [
            LabIcon(icon, size: 15, color: ItlgColors.primary),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labText(12, w: kSemiBold, c: ItlgColors.text),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chip multi-pilihan format ekstensi file (PDF, ZIP, PNG, dll.).
class _FormatChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _FormatChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: selected
            ? BoxDecoration(
                color: LabColors.tagRedBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: ItlgColors.primary, width: 1.2),
              )
            : PrakNeu.subCard(radius: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const LabIcon('check', size: 12, color: ItlgColors.primary),
              const SizedBox(width: 5),
            ],
            Text(
              label,
              style: labText(
                11,
                w: kBold,
                c: selected ? ItlgColors.primary : ItlgColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris pilihan jawaban A–D pada editor soal UTS/UAS (konsisten dengan Tambah Kuis).
class _ExamOptionRow extends StatelessWidget {
  final String letter;
  final TextEditingController controller;
  final bool isKey;
  final VoidCallback onSetKey;

  const _ExamOptionRow({
    required this.letter,
    required this.controller,
    required this.isKey,
    required this.onSetKey,
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: EdgeInsets.symmetric(
        horizontal: isKey ? 10.5 : 12,
        vertical: 10,
      ),
      decoration: isKey
          ? BoxDecoration(
              color: LabColors.tagRedBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: ItlgColors.primary, width: 1.5),
            )
          : PrakNeu.subCard(radius: 12),
      child: Row(
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onSetKey,
            child: isKey
                ? Container(
                    width: 26,
                    height: 26,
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
                    width: 26,
                    height: 26,
                    radius: 13,
                    child: Center(
                      child: Text(
                        letter,
                        style: labText(12, w: kBold, c: ItlgColors.text),
                      ),
                    ),
                  ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: controller,
              cursorColor: ItlgColors.primary,
              cursorWidth: 2.0,
              cursorRadius: const Radius.circular(2),
              style: labText(14),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                errorBorder: InputBorder.none,
                focusedErrorBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
                hintText: 'Jawaban $letter',
                hintStyle: labText(14, c: ItlgColors.textSubtle),
              ),
            ),
          ),
          if (isKey) ...[
            const SizedBox(width: 10),
            const LabTag.red('Kunci Jawaban'),
          ],
        ],
      ),
    );
  }
}
