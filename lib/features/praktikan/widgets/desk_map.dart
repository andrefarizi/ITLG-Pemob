import 'package:flutter/material.dart';

import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_store.dart';
import 'praktikan_ui.dart';

/// Widget grid denah 30 meja laboratorium (6 baris x 5 kolom).
class PrakDeskMap extends StatelessWidget {
  final Map<int, PrakDesk> desks;
  final int? selected;

  /// null = hanya tampilan (tidak bisa dipilih).
  final ValueChanged<int>? onTap;

  const PrakDeskMap({
    super.key,
    required this.desks,
    this.selected,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return NeuSubWell(
      radius: 14,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Container(
            height: 25,
            alignment: Alignment.center,
            decoration: PrakNeu.subCard(radius: 8),
            child: Text(
              'Meja Asisten & Layar Proyektor',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
            ),
          ),
          for (var row = 0; row < 6; row++) ...[
            const SizedBox(height: 10),
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var col = 0; col < 5; col++) ...[
                    if (col == 3)
                      const SizedBox(width: 28)
                    else if (col > 0)
                      const SizedBox(width: 8),
                    _Desk(
                      number: row * 5 + col + 1,
                      status: desks[row * 5 + col + 1] ?? PrakDesk.taken,
                      selected: row * 5 + col + 1 == selected,
                      onTap: onTap,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Desk extends StatelessWidget {
  final int number;
  final PrakDesk status;
  final bool selected;
  final ValueChanged<int>? onTap;

  const _Desk({
    required this.number,
    required this.status,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final label = number.toString().padLeft(2, '0');

    if (status == PrakDesk.taken && !selected) {
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap == null ? null : () => onTap!(number),
        child: InnerShadowBox(
          width: 40,
          height: 40,
          radius: 10,
          color: const Color(0xFFF2F2F4),
          shadows: PrakNeu.innerSoft,
          child: Center(
            child: Text(label,
                style: labText(12, w: kBold, c: ItlgColors.textSubtle)),
          ),
        ),
      );
    }

    final Color bg;
    final Color fg;
    final Border? border;
    final List<BoxShadow>? shadows;
    if (selected) {
      bg = ItlgColors.primary;
      fg = Colors.white;
      border = null;
      shadows = PrakShadows.daySelected;
    } else if (status == PrakDesk.broken) {
      bg = LabColors.tagRedBg;
      fg = ItlgColors.primary;
      border = null;
      shadows = null;
    } else {
      bg = Colors.white;
      fg = ItlgColors.text;
      border = Border.all(color: Colors.white, width: 1.2);
      shadows = PrakNeu.subRaised;
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap == null ? null : () => onTap!(number),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        curve: Curves.easeOut,
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
          border: border,
          boxShadow: shadows,
        ),
        child: Text(label, style: labText(12, w: kBold, c: fg)),
      ),
    );
  }
}

/// Keterangan warna denah: Tersedia, Terisi, [selectedLabel], Rusak.
class PrakDeskLegend extends StatelessWidget {
  final String selectedLabel;
  const PrakDeskLegend({super.key, this.selectedLabel = 'Dipilih'});

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 12,
      runSpacing: 6,
      children: [
        const _Legend(kind: 0, text: 'Tersedia'),
        const _Legend(kind: 1, text: 'Terisi'),
        _Legend(kind: 2, text: selectedLabel),
        const _Legend(kind: 3, text: 'Rusak'),
      ],
    );
  }
}

/// Kotak + keterangan.
class _Legend extends StatelessWidget {
  /// 0 tersedia, 1 terisi, 2 dipilih, 3 rusak.
  final int kind;
  final String text;
  const _Legend({required this.kind, required this.text});

  @override
  Widget build(BuildContext context) {
    final Widget box = Container(
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        color: switch (kind) {
          0 => Colors.white,
          1 => const Color(0xFFF5F5F5),
          2 => ItlgColors.primary,
          _ => LabColors.tagRedBg,
        },
        borderRadius: BorderRadius.circular(4),
        border: kind == 0 || kind == 1
            ? Border.all(color: PrakNeu.innerBorder, width: 1)
            : null,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        box,
        const SizedBox(width: 6),
        Text(text, style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
      ],
    );
  }
}
