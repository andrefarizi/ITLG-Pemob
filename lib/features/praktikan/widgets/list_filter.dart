import 'package:flutter/material.dart';

import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import 'praktikan_ui.dart';

/// Lembar filter umum untuk halaman daftar. Tiap halaman menyusun bagiannya
/// sendiri dari apa yang tampil di kartunya (status pada chip, kolom tabel,
/// label, dsb.), supaya hasil filter selalu bisa dicek langsung di layar.

/// Satu bagian lembar filter.
@immutable
class FilterSection {
  final String title;
  final List<String> options;

  /// true: boleh pilih beberapa (kosong = semua). false: tepat satu pilihan,
  /// pilihan pertama adalah bawaan.
  final bool multi;

  const FilterSection(this.title, this.options, {this.multi = false});

  Set<int> get initial => multi ? const {} : const {0};
}

/// Pilihan bawaan untuk [sections].
List<Set<int>> filterDefaults(List<FilterSection> sections) => [
  for (final s in sections) s.initial,
];

/// Apakah [selected] sama dengan bawaan (untuk tanda tombol filter aktif).
bool filterIsDefault(List<FilterSection> sections, List<Set<int>> selected) {
  for (var i = 0; i < sections.length; i++) {
    final s = i < selected.length ? selected[i] : sections[i].initial;
    final d = sections[i].initial;
    if (s.length != d.length || !s.containsAll(d)) return false;
  }
  return true;
}

/// Buka lembar filter. Mengembalikan pilihan baru (satu Set per bagian),
/// atau null bila ditutup tanpa Terapkan.
Future<List<Set<int>>?> showListFilterSheet(
  BuildContext context, {
  String title = 'Filter',
  required List<FilterSection> sections,
  required List<Set<int>> current,
}) {
  return showGeneralDialog<List<Set<int>>>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: const Color(0x660A0B0C),
    transitionDuration: kItlgSheetDuration,
    pageBuilder: (_, __, ___) => const SizedBox.shrink(),
    transitionBuilder: (sheetContext, anim, _, __) => itlgSheetTransition(
      anim,
      Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          child: Material(
            color: ItlgColors.surfaceWhite,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: ListFilterPanel(
              title: title,
              sections: sections,
              initial: current,
              onApply: (v) => Navigator.of(sheetContext).pop(v),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Isi lembar filter (terpisah supaya bisa diuji tanpa dialog).
class ListFilterPanel extends StatefulWidget {
  final String title;
  final List<FilterSection> sections;
  final List<Set<int>> initial;
  final ValueChanged<List<Set<int>>> onApply;

  const ListFilterPanel({
    super.key,
    this.title = 'Filter',
    required this.sections,
    required this.initial,
    required this.onApply,
  });

  @override
  State<ListFilterPanel> createState() => _ListFilterPanelState();
}

class _ListFilterPanelState extends State<ListFilterPanel> {
  late List<Set<int>> _sel = [
    for (var i = 0; i < widget.sections.length; i++)
      {
        ...(i < widget.initial.length
            ? widget.initial[i]
            : widget.sections[i].initial),
      },
  ];

  void _tap(int section, int option) {
    setState(() {
      if (!widget.sections[section].multi) {
        _sel[section] = {option};
      } else if (!_sel[section].remove(option)) {
        _sel[section].add(option);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return FilterSheetFrame(
      title: widget.title,
      onReset: () => setState(
        () => _sel = [
          for (final s in widget.sections) {...s.initial},
        ],
      ),
      onApply: () => widget.onApply([
        for (final s in _sel) {...s},
      ]),
      children: [
        for (var i = 0; i < widget.sections.length; i++)
          // Saringan dengan satu pilihan tidak berguna.
          if (!widget.sections[i].multi ||
              widget.sections[i].options.length > 1) ...[
            FilterHeading(widget.sections[i].title),
            FilterChipWrap(
              children: [
                for (var j = 0; j < widget.sections[i].options.length; j++)
                  FilterChipPill(
                    label: widget.sections[i].options[j],
                    selected: _sel[i].contains(j),
                    onTap: () => _tap(i, j),
                  ),
              ],
            ),
          ],
      ],
    );
  }
}

/// Kerangka lembar filter: pegangan, judul, isi yang bisa digulir, lalu
/// tombol Reset & Terapkan.
class FilterSheetFrame extends StatelessWidget {
  final String title;
  final List<Widget> children;
  final VoidCallback onReset;
  final VoidCallback onApply;

  const FilterSheetFrame({
    super.key,
    required this.title,
    required this.children,
    required this.onReset,
    required this.onApply,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        24 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFD9D9D9),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: labText(16, w: kBold, c: Colors.black),
          ),
          const SizedBox(height: 4),
          Flexible(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: children,
              ),
            ),
          ),
          const SizedBox(height: 20),
          LabButtonPair(
            left: NeuOutlineButton(
              icon: 'cross',
              label: 'Reset',
              onTap: onReset,
            ),
            right: LabPrimaryButton(
              icon: 'check',
              label: 'Terapkan',
              onTap: onApply,
            ),
          ),
        ],
      ),
    );
  }
}

/// Judul bagian di lembar filter.
class FilterHeading extends StatelessWidget {
  final String text;
  const FilterHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16, bottom: 8),
    child: Text(
      text,
      style: labText(13, w: kBold, c: ItlgColors.text),
    ),
  );
}

/// Deretan chip yang membungkus ke baris berikutnya.
class FilterChipWrap extends StatelessWidget {
  final List<Widget> children;
  const FilterChipWrap({super.key, required this.children});

  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// Chip pilihan di lembar filter.
class FilterChipPill extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const FilterChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 38,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        decoration: PrakNeu.recessedBox(
          radius: 19,
          color: selected ? LabColors.tagRedBg : PrakNeu.recessed,
          borderColor: selected ? ItlgColors.primary : PrakNeu.innerBorder,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (selected) ...[
              const LabIcon('check', size: 14, color: ItlgColors.primary),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              style: labText(
                12,
                w: selected ? kBold : kMedium,
                c: selected ? ItlgColors.primary : ItlgColors.text,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Baris "N dari M … · Hapus filter" di atas daftar saat filter menyaring.
class FilterSummaryRow extends StatelessWidget {
  final int shown;
  final int total;
  final String noun;
  final VoidCallback onClear;
  const FilterSummaryRow({
    super.key,
    required this.shown,
    required this.total,
    required this.noun,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            '$shown dari $total $noun',
            style: labText(12, c: ItlgColors.textSubtle),
          ),
        ),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onClear,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Text(
              'Hapus filter',
              style: labText(12, w: kBold, c: ItlgColors.primary),
            ),
          ),
        ),
      ],
    );
  }
}
