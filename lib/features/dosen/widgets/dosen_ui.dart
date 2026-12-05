import 'package:flutter/material.dart';

import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../dosen_store.dart';

/// Komponen UI khusus halaman Dosen.

/// Latar gelap di belakang pop-up dan sheet.
const Color kDosenScrim = Color(0x660A0B0C);


// Dialog Nilai Tervalidasi.

Future<void> dosenShowResult(
  BuildContext context, {
  required String icon,
  required String title,
  required String message,
  required String button,
  VoidCallback? onPressed,
}) =>
    labShowResultDialog(
      context,
      icon: icon,
      title: title,
      message: message,
      button: button,
      onPressed: onPressed,
    );

// Bottom sheet Pilih Praktikum.
Future<int?> dosenShowPicker(
  BuildContext context, {
  required String title,
  required List<String> options,
  required int selected,
  String? footerHint,
}) =>
    prakShowPicker(
      context,
      title: title,
      options: options,
      selected: selected,
    );

// Elemen formulir

/// Header informasi kode kelas dan nama praktikum.
class DosenClassTitle extends StatelessWidget {
  final String kelas;
  final String? code;
  final String courseName;
  const DosenClassTitle({
    super.key,
    this.kelas = 'Kom C (C1 & C2)',
    this.code,
    this.courseName = 'Pemrograman Mobile',
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 6,
      children: [
        Text(code ?? 'TIF 3001 - $kelas',
            style: labText(16, w: kBold, c: ItlgColors.primaryDark)),
        Text('Praktikum\n$courseName',
            style: labText(22, w: kBold, c: Colors.black)),
      ],
    );
  }
}

/// Label + kolom teks.
class DosenTextArea extends StatefulWidget {
  final String label;
  final TextEditingController controller;
  final String hint;
  final FocusNode? focusNode;

  const DosenTextArea({
    super.key,
    required this.label,
    required this.controller,
    this.hint = '',
    this.focusNode,
  });

  @override
  State<DosenTextArea> createState() => _DosenTextAreaState();
}

class _DosenTextAreaState extends State<DosenTextArea> {
  late FocusNode _focusNode;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(DosenTextArea oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChange);
      _focusNode = widget.focusNode ?? FocusNode();
      _focusNode.addListener(_onFocusChange);
    }
  }

  void _onFocusChange() {
    if (_isFocused != _focusNode.hasFocus) {
      setState(() => _isFocused = _focusNode.hasFocus);
    }
  }

  @override
  void dispose() {
    _focusNode.removeListener(_onFocusChange);
    if (widget.focusNode == null) {
      _focusNode.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 8,
      children: [
        Text(
          widget.label,
          style: labText(14, w: FontWeight.w600, c: ItlgColors.text),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 110,
          decoration: BoxDecoration(
            color: _isFocused ? Colors.white : ItlgColors.field,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _isFocused ? ItlgColors.primary : const Color(0xFFE2E8F0),
              width: _isFocused ? 1.5 : 1.0,
            ),
            boxShadow: _isFocused
                ? [
                    BoxShadow(
                      color: ItlgColors.primary.withValues(alpha: 0.15),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(11),
            child: InnerShadowBox(
              radius: 11,
              height: 110,
              color: _isFocused ? Colors.white : ItlgColors.field,
              shadows: _isFocused ? const [] : ItlgShadows.inner,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: TextField(
                controller: widget.controller,
                focusNode: _focusNode,
                maxLines: null,
                expands: true,
                textAlignVertical: TextAlignVertical.top,
                cursorColor: ItlgColors.primary,
                cursorWidth: 2.0,
                cursorRadius: const Radius.circular(2),
                style: labText(14),
                decoration: InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  hintText: widget.hint,
                  hintStyle: labText(14, c: ItlgColors.textSubtle),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Pilihan bercentang. Tercentang: kartu putih timbul + kotak merah.
class DosenCheckOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool checked;
  final VoidCallback onTap;

  const DosenCheckOption({
    super.key,
    required this.title,
    required this.subtitle,
    required this.checked,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const pad = EdgeInsets.symmetric(horizontal: 14, vertical: 12);
    final content = Row(
      children: [
        checked
            ? Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: ItlgColors.primary,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: const LabIcon('check', size: 14, color: Colors.white),
              )
            : const NeuSubWell(
                width: 22,
                height: 22,
                radius: 6,
                child: SizedBox.expand(),
              ),
        const SizedBox(width: 10),
        Expanded(
          child: LabColumn(
            gap: 2,
            children: [
              Text(title, style: labText(12, w: kBold)),
              Text(subtitle,
                  style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
            ],
          ),
        ),
      ],
    );
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        padding: pad,
        decoration: PrakNeu.subCard(radius: 12),
        child: content,
      ),
    );
  }
}

/// Kolom cari (cekung) + tombol filter (timbul).
class DosenSearchField extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;

  /// Ketuk tombol filter (kanan). Null = tombol hanya hiasan.
  final VoidCallback? onFilter;

  /// Ada filter yang sedang aktif (ikon filter berwarna merah).
  final bool filterActive;

  const DosenSearchField({
    super.key,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.onFilter,
    this.filterActive = false,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: PrakNeu.innerBorder, width: 1),
              boxShadow: ItlgShadows.outline,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                const LabIcon('search', size: 15, color: ItlgColors.textSubtle),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: controller,
                    onChanged: onChanged,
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
                      hintText: hint,
                      hintStyle: labText(14, c: ItlgColors.textSubtle),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onFilter,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: PrakNeu.button(radius: 12),
            child: LabIcon('settings_horizontal',
                size: 15,
                color:
                    filterActive ? ItlgColors.primary : LabColors.filterIcon),
          ),
        ),
      ],
    );
  }
}

/// Kotak info biru muda dengan ikon.
class DosenInfoBox extends StatelessWidget {
  final String icon;
  final String text;
  const DosenInfoBox({super.key, required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: LabColors.tagBlueBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          LabIcon(icon, size: 18, color: ItlgColors.secondary),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: labText(12, c: LabColors.blueDark)),
          ),
        ],
      ),
    );
  }
}

/// Tombol nonaktif abu-abu.
class DosenDisabledButton extends StatelessWidget {
  final String icon;
  final String label;
  const DosenDisabledButton(
      {super.key, required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: LabColors.divider,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          LabIcon(icon, size: 22, color: Colors.white),
          const SizedBox(width: 8),
          Text(label, style: labText(16, w: kBold, c: Colors.white)),
        ],
      ),
    );
  }
}

/// Widget tabel rekapitulasi nilai praktikan.
class DosenGradeTable extends StatelessWidget {
  final List<DosenGrade> grades;
  final ValueChanged<DosenGrade>? onTapGrade;
  const DosenGradeTable({super.key, required this.grades, this.onTapGrade});

  Widget _row(List<Widget> cells, {VoidCallback? onTap}) {
    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(flex: 130, child: cells[0]),
          const SizedBox(width: 8),
          Expanded(flex: 44, child: cells[1]),
          const SizedBox(width: 8),
          Expanded(flex: 52, child: cells[2]),
          const SizedBox(width: 8),
          Expanded(flex: 60, child: cells[3]),
        ],
      ),
    );
    if (onTap == null) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: row,
    );
  }

  @override
  Widget build(BuildContext context) {
    final head = labText(11, w: kMedium, c: ItlgColors.textSubtle);
    final cell = labText(12, w: kMedium);
    return NeuInsetBox(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      child: Column(
        children: [
          _row([
            Text('Praktikan', style: head),
            Text('Tugas', textAlign: TextAlign.center, style: head),
            Text('Presensi', textAlign: TextAlign.center, style: head),
            Text('Akhir', textAlign: TextAlign.right, style: head),
          ]),
          for (final g in grades)
            _row(
              [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(g.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: labText(12, w: kBold)),
                    const SizedBox(height: 2),
                    Text(g.nim,
                        style: labText(11,
                            w: kMedium, c: ItlgColors.textSubtle)),
                  ],
                ),
                Text(g.tugas, textAlign: TextAlign.center, style: cell),
                Text(g.presensi, textAlign: TextAlign.center, style: cell),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(g.akhir,
                        style: labText(14, w: kBold, c: ItlgColors.primary)),
                    const SizedBox(width: 4),
                    g.lulus ? LabTag.blue(g.huruf) : LabTag.red(g.huruf),
                  ],
                ),
              ],
              onTap: onTapGrade != null ? () => onTapGrade!(g) : null,
            ),
        ],
      ),
    );
  }
}

/// Kembali ke halaman utama Dosen (menutup semua halaman detail).
void dosenPopToShell(BuildContext context) =>
    Navigator.of(context).popUntil((route) => route.isFirst);
