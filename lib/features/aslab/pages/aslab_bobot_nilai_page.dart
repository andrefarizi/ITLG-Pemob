import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';

/// Halaman pengaturan bobot persentase nilai akhir per praktikum oleh Aslab.
class AslabBobotNilaiPage extends StatefulWidget {
  final AslabNav nav;
  final String initialCourseId;

  const AslabBobotNilaiPage({
    super.key,
    required this.nav,
    this.initialCourseId = 'pemob',
  });

  @override
  State<AslabBobotNilaiPage> createState() => _AslabBobotNilaiPageState();
}

class _AslabBobotNilaiPageState extends State<AslabBobotNilaiPage> {
  static const List<({String key, String label, String subtitle})> _fields = [
    (
      key: 'tugas',
      label: 'Tugas',
      subtitle: 'Rata-rata seluruh nilai tugas',
    ),
    (
      key: 'kuis',
      label: 'Kuis',
      subtitle: 'Rata-rata seluruh nilai kuis',
    ),
    (
      key: 'uts',
      label: 'UTS',
      subtitle: 'Nilai Ujian Tengah Semester',
    ),
    (
      key: 'uas',
      label: 'UAS',
      subtitle: 'Nilai Ujian Akhir Semester',
    ),
    (
      key: 'presensi',
      label: 'Presensi',
      subtitle: 'Persentase kehadiran praktikan',
    ),
  ];

  static const List<
    ({
      String title,
      String code,
      int tugas,
      int kuis,
      int uts,
      int uas,
      int presensi,
    })
  >
  _presets = [
    (
      title: 'Standar',
      code: '25 • 0 • 25 • 25 • 25',
      tugas: 25,
      kuis: 0,
      uts: 25,
      uas: 25,
      presensi: 25,
    ),
    (
      title: 'Dengan Kuis',
      code: '30 • 10 • 25 • 25 • 10',
      tugas: 30,
      kuis: 10,
      uts: 25,
      uas: 25,
      presensi: 10,
    ),
    (
      title: 'Fokus Tugas',
      code: '35 • 15 • 20 • 20 • 10',
      tugas: 35,
      kuis: 15,
      uts: 20,
      uas: 20,
      presensi: 10,
    ),
    (
      title: 'Tanpa Presensi',
      code: '35 • 15 • 25 • 25 • 0',
      tugas: 35,
      kuis: 15,
      uts: 25,
      uas: 25,
      presensi: 0,
    ),
  ];

  late String _courseId = widget.initialCourseId;
  late final Map<String, TextEditingController> _controllers;
  final Map<String, int> _values = {
    'tugas': 25,
    'kuis': 0,
    'uts': 25,
    'uas': 25,
    'presensi': 25,
  };
  bool _saving = false;

  /// Bobot tersimpan yang terakhir dimuat ke isian.
  late GradeWeights _loaded;
  bool get _dirty => _draft != _loaded;

  @override
  void initState() {
    super.initState();
    _controllers = {for (final f in _fields) f.key: TextEditingController()};
    _loadCourseWeights(_courseId, notify: false);
    NilaiSyncService.instance
      ..addListener(_onSavedChanged)
      ..refreshFromBackend();
  }

  /// Bobot di server berubah: perbarui isian selama belum diubah di sini.
  void _onSavedChanged() {
    if (!mounted || _saving || _dirty) return;
    if (NilaiSyncService.instance.weightsFor(_courseId) != _loaded) {
      _loadCourseWeights(_courseId);
    }
  }

  Future<bool> _confirmDiscard() async {
    if (!_dirty) return true;
    return labShowConfirmDialog(
      context,
      icon: 'triangle_alert',
      title: 'Buang Perubahan?',
      message: 'Perubahan bobot belum disimpan.',
      cancelLabel: 'Batal',
      confirmLabel: 'Ya, Buang',
    );
  }

  Future<void> _home() async {
    if (await _confirmDiscard()) widget.nav.home();
  }

  @override
  void dispose() {
    NilaiSyncService.instance.removeListener(_onSavedChanged);
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _loadCourseWeights(String courseId, {bool notify = true}) {
    final w = NilaiSyncService.instance.weightsFor(courseId);
    void apply() {
      _courseId = courseId;
      _loaded = w;
      _setValues(
        tugas: w.tugas,
        kuis: w.kuis,
        uts: w.uts,
        uas: w.uas,
        presensi: w.presensi,
      );
    }

    if (notify && mounted) {
      setState(apply);
    } else {
      apply();
    }
  }

  void _setValues({
    required int tugas,
    required int kuis,
    required int uts,
    required int uas,
    required int presensi,
  }) {
    _values['tugas'] = tugas.clamp(0, 100);
    _values['kuis'] = kuis.clamp(0, 100);
    _values['uts'] = uts.clamp(0, 100);
    _values['uas'] = uas.clamp(0, 100);
    _values['presensi'] = presensi.clamp(0, 100);
    for (final e in _values.entries) {
      final text = '${e.value}';
      final ctrl = _controllers[e.key]!;
      if (ctrl.text != text) {
        ctrl.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    }
  }

  void _setSingle(String key, int value, {bool syncController = true}) {
    final clamped = value.clamp(0, 100);
    setState(() {
      _values[key] = clamped;
      if (syncController) {
        final text = '$clamped';
        final ctrl = _controllers[key]!;
        ctrl.value = TextEditingValue(
          text: text,
          selection: TextSelection.collapsed(offset: text.length),
        );
      }
    });
  }

  void _onFieldTyped(String key, String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) {
      setState(() => _values[key] = 0);
      return;
    }
    final parsed = int.tryParse(trimmed);
    if (parsed == null) return;
    if (parsed > 100) {
      _setSingle(key, 100, syncController: true);
    } else {
      setState(() => _values[key] = parsed);
    }
  }

  int get _total =>
      (_values['tugas'] ?? 0) +
      (_values['kuis'] ?? 0) +
      (_values['uts'] ?? 0) +
      (_values['uas'] ?? 0) +
      (_values['presensi'] ?? 0);

  GradeWeights get _draft => GradeWeights(
    courseId: _courseId,
    tugas: _values['tugas'] ?? 0,
    kuis: _values['kuis'] ?? 0,
    uts: _values['uts'] ?? 0,
    uas: _values['uas'] ?? 0,
    presensi: _values['presensi'] ?? 0,
  );

  Future<void> _pickCourse() async {
    final courses = PraktikumSyncService.instance.courses;
    if (courses.isEmpty) return;
    final cur = courses.indexWhere((c) => c.id == _courseId);
    final idx = await prakShowPicker(
      context,
      title: 'Pilih Praktikum',
      options: [for (final c in courses) '${c.name} (${c.kelas})'],
      selected: cur < 0 ? 0 : cur,
    );
    if (idx == null || idx >= courses.length || !mounted) return;
    if (courses[idx].id == _courseId) return;
    if (await _confirmDiscard() && mounted) _loadCourseWeights(courses[idx].id);
  }

  Future<void> _save() async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    ScaffoldMessenger.maybeOf(context)?.removeCurrentSnackBar();
    final nilaiSync = NilaiSyncService.instance;
    if (nilaiSync.isCourseValidated(_courseId)) {
      labToast(
        context,
        'Nilai sudah divalidasi dosen, bobot terkunci.',
        error: true,
      );
      return;
    }
    if (_total != 100) {
      labToast(
        context,
        'Total persentase bobot nilai harus tepat 100% (saat ini $_total%).',
        error: true,
      );
      return;
    }

    setState(() => _saving = true);
    bool synced;
    try {
      synced = await nilaiSync.saveGradeWeights(
        _draft,
        updatedBy: AuthController.instance.userName,
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        labToast(context, e.message, error: true);
      }
      return;
    }
    if (!mounted) return;
    setState(() {
      _saving = false;
      _loaded = _draft;
    });
    final course = PraktikumSyncService.instance.courseById(_courseId);
    await labShowResultDialog(
      context,
      icon: 'circle_check',
      title: 'Bobot Nilai Tersimpan',
      message:
          'Bobot nilai akhir ${course.name} diperbarui menjadi:\n'
          '${_draft.summaryLabel}.\n'
          '${synced ? 'Dosen dan praktikan langsung memakai bobot ini.' : 'Tersimpan di perangkat ini.'}',
      button: 'Selesai',
    );
  }

  void _resetToDefault() {
    setState(() {
      _setValues(tugas: 25, kuis: 0, uts: 25, uas: 25, presensi: 25);
    });
    labToast(
      context,
      'Bobot dikembalikan ke standar (25/0/25/25/25). Tekan Simpan untuk menerapkan.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final prakSync = PraktikumSyncService.instance;
    final nilaiSync = NilaiSyncService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([prakSync, nilaiSync]),
      builder: (context, _) {
        final course = prakSync.courseById(_courseId);
        final locked = nilaiSync.isCourseValidated(_courseId);
        final saved = nilaiSync.weightsFor(_courseId);
        final total = _total;
        final isValidTotal = total == 100;
        final previewScore = isValidTotal
            ? NilaiSyncService.computeFinal(
                tugas: const [80, 90, 85],
                kuis: const [75, 85],
                uts: 82,
                uas: 88,
                presensi: 100,
                weights: _draft,
              )
            : null;

        return PopScope(
          canPop: !_dirty,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            if (await _confirmDiscard() && context.mounted) {
              Navigator.of(context).pop();
            }
          },
          child: NeuSubPage(
          onLogoTap: _home,
          children: [
            // Kartu 1: Ringkasan Praktikum & Status Total Bobot
            NeuCard(
              children: [
                PrakSpaceRow(
                  left: Align(
                    alignment: Alignment.centerLeft,
                    child: locked
                        ? const LabChip.idle('Terkunci')
                        : (isValidTotal
                              ? const LabChip.live('Pas 100%')
                              : (total < 100
                                    ? LabChip.warn('Kurang ${100 - total}%')
                                    : LabChip.danger('Lebih ${total - 100}%'))),
                  ),
                  right: GestureDetector(
                    key: const Key('bobot_course_picker'),
                    behavior: HitTestBehavior.opaque,
                    onTap: _pickCourse,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: PrakNeu.button(radius: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Ganti Praktikum',
                            style: labText(12, w: kBold, c: Colors.black),
                          ),
                          const SizedBox(width: 6),
                          const LabIcon(
                            'chevron_down',
                            size: 12,
                            color: ItlgColors.textSubtle,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                LabOverline(
                  overline: course.kelas,
                  title: 'Bobot Nilai Akhir\n${course.name}',
                ),
                NeuProgress(
                  label: 'Total Persentase',
                  value: '$total% / 100%',
                  fraction: (total / 100).clamp(0.0, 1.0),
                  color: isValidTotal ? LabColors.green : ItlgColors.primary,
                ),
                LabMeta(
                  icon: 'chart_bar',
                  text: _draft.summaryLabel,
                  maxLines: 2,
                ),
                if (saved.updatedBy != null)
                  LabMeta(
                    icon: 'person',
                    text: 'Terakhir disimpan oleh ${saved.updatedBy}',
                  ),
                if (locked)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: LabColors.tagBlueBg,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 1),
                          child: LabIcon(
                            'lock_on',
                            size: 16,
                            color: LabColors.blueDark,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Nilai sudah divalidasi dosen, bobot terkunci.',
                            style: labText(
                              12,
                              w: kMedium,
                              c: LabColors.blueDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),

            // Kartu 2: Pengaturan Persentase Komponen (gaya Rubrik Penilaian Aslab)
            NeuCard(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabSectionTitle(
                    icon: 'clipboard',
                    text: 'Komponen Penilaian',
                  ),
                ),
                if (!locked) ...[
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Preset Cepat (Tugas • Kuis • UTS • UAS • Presensi)',
                        style: labText(
                          11,
                          w: kMedium,
                          c: ItlgColors.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 8),
                      for (var row = 0; row < _presets.length; row += 2) ...[
                        if (row > 0) const SizedBox(height: 8),
                        Row(
                          children: [
                            for (var col = 0; col < 2; col++) ...[
                              if (col > 0) const SizedBox(width: 8),
                              Expanded(
                                child: _PresetOption(
                                  title: _presets[row + col].title,
                                  code: _presets[row + col].code,
                                  selected:
                                      _values['tugas'] ==
                                          _presets[row + col].tugas &&
                                      _values['kuis'] ==
                                          _presets[row + col].kuis &&
                                      _values['uts'] ==
                                          _presets[row + col].uts &&
                                      _values['uas'] ==
                                          _presets[row + col].uas &&
                                      _values['presensi'] ==
                                          _presets[row + col].presensi,
                                  onTap: () => setState(() {
                                    final p = _presets[row + col];
                                    _setValues(
                                      tugas: p.tugas,
                                      kuis: p.kuis,
                                      uts: p.uts,
                                      uas: p.uas,
                                      presensi: p.presensi,
                                    );
                                  }),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ],
                    ],
                  ),
                  const PrakDivider(),
                ],
                for (final f in _fields)
                  _WeightRubricRow(
                    fieldKey: f.key,
                    label: f.label,
                    subtitle: f.subtitle,
                    value: _values[f.key] ?? 0,
                    controller: _controllers[f.key]!,
                    enabled: !locked,
                    onTyped: (raw) => _onFieldTyped(f.key, raw),
                    onChanged: (v) => _setSingle(f.key, v),
                  ),
                const PrakDivider(),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        'Total Persentase',
                        style: labText(16, w: kBold, c: Colors.black),
                      ),
                    ),
                    Text(
                      '$total%',
                      key: const Key('bobot_total_text'),
                      style: labText(
                        22,
                        w: kBold,
                        c: isValidTotal ? LabColors.green : ItlgColors.primary,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '/ 100%',
                        style: labText(
                          11,
                          w: kMedium,
                          c: ItlgColors.textSubtle,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),

            // Kartu 3: Simulasi Perhitungan Nilai Akhir
            NeuCard(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabSectionTitle(
                    icon: 'trophy',
                    text: 'Simulasi Nilai Akhir',
                  ),
                ),
                NeuInsetBox(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 16,
                  ),
                  child: Column(
                    children: [
                      Text(
                        'Contoh Skor Praktikan',
                        style: labText(12, c: ItlgColors.textSubtle),
                      ),
                      const SizedBox(height: 4),
                      if (previewScore != null) ...[
                        PrakBigScore('$previewScore'),
                        const SizedBox(height: 6),
                        LabTag.blue(
                          'Grade ${NilaiSyncService.letterForScore(previewScore)}',
                        ),
                        const SizedBox(height: 12),
                        const PrakDivider(),
                        const SizedBox(height: 10),
                        _SimulationBreakdown(weights: _draft),
                      ] else ...[
                        Text(
                          '–',
                          style: labText(
                            28,
                            w: kBold,
                            c: LabColors.divider,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Sesuaikan total persentase menjadi 100% untuk melihat simulasi.',
                          textAlign: TextAlign.center,
                          style: labText(
                            11,
                            w: kMedium,
                            c: ItlgColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Text(
                  isValidTotal
                      ? _draft.ruleLabel
                      : 'Isi 0% untuk komponen yang tidak dihitung.',
                  style: labText(11, c: ItlgColors.textSubtle),
                ),
              ],
            ),

            // Tombol Aksi
            if (!locked) ...[
              LabPrimaryButton(
                key: const Key('bobot_save_button'),
                icon: 'check',
                label: _saving ? 'Menyimpan…' : 'Simpan Bobot Nilai',
                large: true,
                onTap: _saving ? null : _save,
              ),
              NeuOutlineButton(
                key: const Key('bobot_reset_button'),
                icon: 'arrow_cycle',
                label: 'Kembalikan ke Standar',
                large: true,
                onTap: _saving ? null : _resetToDefault,
              ),
            ],
          ],
          ),
        );
      },
    );
  }
}

/// Rincian langkah simulasi: rata-rata seluruh tugas/kuis dikalikan bobot %.
class _SimulationBreakdown extends StatelessWidget {
  final GradeWeights weights;
  const _SimulationBreakdown({required this.weights});

  String _fmt(double v) =>
      v == v.roundToDouble() ? '${v.toInt()}' : v.toStringAsFixed(1).replaceAll('.', ',');

  @override
  Widget build(BuildContext context) {
    final rows = [
      (label: 'Tugas (rata-rata 80, 90, 85)', avg: 85, pct: weights.tugas),
      (label: 'Kuis (rata-rata 75, 85)', avg: 80, pct: weights.kuis),
      (label: 'UTS', avg: 82, pct: weights.uts),
      (label: 'UAS', avg: 88, pct: weights.uas),
      (label: 'Presensi', avg: 100, pct: weights.presensi),
    ];
    return LabColumn(
      gap: 6,
      children: [
        for (final r in rows)
          if (r.pct > 0)
            Row(
              children: [
                Expanded(
                  child: Text(
                    r.label,
                    style: labText(11, w: kMedium, c: ItlgColors.textMuted),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${r.avg} × ${r.pct}% = ${_fmt(r.avg * r.pct / 100)}',
                  style: labText(11, w: kBold, c: ItlgColors.text),
                ),
              ],
            ),
      ],
    );
  }
}

/// Kartu opsi preset bergaya _StatusBox di aslab_ui.dart (Light Neumorphism).
class _PresetOption extends StatelessWidget {
  final String title;
  final String code;
  final bool selected;
  final VoidCallback onTap;

  const _PresetOption({
    required this.title,
    required this.code,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: selected
            ? BoxDecoration(
                color: LabColors.tagRedBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: ItlgColors.primary.withValues(alpha: 0.35),
                  width: 1,
                ),
              )
            : PrakNeu.subCard(radius: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labText(
                12,
                w: kBold,
                c: selected ? ItlgColors.primary : ItlgColors.text,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              code,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labText(10, w: kMedium, c: ItlgColors.textSubtle),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris komponen bobot bergaya Rubrik Penilaian (AslabPenilaianTugasPage).
class _WeightRubricRow extends StatelessWidget {
  final String fieldKey;
  final String label;
  final String subtitle;
  final int value;
  final TextEditingController controller;
  final bool enabled;
  final ValueChanged<String> onTyped;
  final ValueChanged<int> onChanged;

  const _WeightRubricRow({
    required this.fieldKey,
    required this.label,
    required this.subtitle,
    required this.value,
    required this.controller,
    required this.enabled,
    required this.onTyped,
    required this.onChanged,
  });

  Widget _stepBtn({
    required Key key,
    required IconData icon,
    required VoidCallback? onTap,
  }) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 30,
        height: 33,
        alignment: Alignment.center,
        decoration: PrakNeu.button(radius: 10),
        child: Icon(
          icon,
          size: 15,
          color: onTap == null ? ItlgColors.textSubtle : ItlgColors.primary,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 8,
      children: [
        Row(
          children: [
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text(label, style: labText(12, w: kBold)),
                  Text(
                    subtitle,
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _stepBtn(
              key: Key('bobot_minus_$fieldKey'),
              icon: Icons.remove_rounded,
              onTap: !enabled || value <= 0 ? null : () => onChanged(value - 5),
            ),
            const SizedBox(width: 6),
            NeuSubWell(
              width: 66,
              height: 33,
              radius: 12,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Expanded(
                    child: TextField(
                      key: Key('bobot_input_$fieldKey'),
                      controller: controller,
                      enabled: enabled,
                      onChanged: onTyped,
                      keyboardType: TextInputType.number,
                      textAlign: TextAlign.right,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      cursorColor: ItlgColors.primary,
                      style: labText(14, w: kBold, c: ItlgColors.primary),
                      decoration: const InputDecoration(
                        isDense: true,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        hintText: '0',
                      ),
                    ),
                  ),
                  const SizedBox(width: 3),
                  Text(
                    '%',
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 6),
            _stepBtn(
              key: Key('bobot_plus_$fieldKey'),
              icon: Icons.add_rounded,
              onTap: !enabled || value >= 100
                  ? null
                  : () => onChanged(value + 5),
            ),
          ],
        ),
        PrakTrack(
          fraction: (value / 100).clamp(0.0, 1.0),
          color: ItlgColors.primary,
        ),
      ],
    );
  }
}
