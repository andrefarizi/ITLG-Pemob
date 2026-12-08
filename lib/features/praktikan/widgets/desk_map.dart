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

  /// Mode pindah meja: meja asal praktikan. Selama tujuan belum dipilih meja
  /// ini bergoyang pelan (seperti ikon aplikasi yang siap dipindah); setelah
  /// tujuan dipilih ([selected]) meja asal tampil bergaris tepi.
  final int? origin;

  /// Mode pindah meja: meja kosong diberi garis tipis tanda bisa diketuk.
  final bool choosing;

  const PrakDeskMap({
    super.key,
    required this.desks,
    this.selected,
    this.onTap,
    this.origin,
    this.choosing = false,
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
                      origin: row * 5 + col + 1 == origin && origin != selected,
                      wiggle:
                          choosing &&
                          row * 5 + col + 1 == origin &&
                          origin == selected,
                      hint: choosing,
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

  /// Meja asal saat pindah (tujuan sudah dipilih): putih bergaris merah.
  final bool origin;

  /// Meja asal saat menunggu tujuan dipilih: bergoyang pelan.
  final bool wiggle;

  /// Mode pindah: meja kosong bergaris tipis (bisa diketuk).
  final bool hint;
  final ValueChanged<int>? onTap;

  const _Desk({
    required this.number,
    required this.status,
    required this.selected,
    this.origin = false,
    this.wiggle = false,
    this.hint = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final desk = _build();
    return wiggle ? _Wiggle(child: desk) : desk;
  }

  Widget _build() {
    final label = number.toString().padLeft(2, '0');

    if (status == PrakDesk.taken && !selected && !origin) {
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
            child: Text(
              label,
              style: labText(12, w: kBold, c: ItlgColors.textSubtle),
            ),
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
    } else if (origin) {
      bg = Colors.white;
      fg = ItlgColors.primary;
      border = Border.all(color: ItlgColors.primary, width: 1.6);
      shadows = null;
    } else if (status == PrakDesk.broken) {
      bg = LabColors.tagRedBg;
      fg = ItlgColors.primary;
      border = null;
      shadows = null;
    } else {
      bg = Colors.white;
      fg = ItlgColors.text;
      border = Border.all(
        color: hint ? ItlgColors.primary.withValues(alpha: 0.35) : Colors.white,
        width: 1.2,
      );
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
        child: Text(
          label,
          style: labText(12, w: kBold, c: fg),
        ),
      ),
    );
  }
}

/// Goyangan pelan untuk meja asal yang siap dipindah. Hanya satu meja yang
/// memakainya, jadi ringan.
class _Wiggle extends StatefulWidget {
  final Widget child;
  const _Wiggle({required this.child});

  @override
  State<_Wiggle> createState() => _WiggleState();
}

class _WiggleState extends State<_Wiggle> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 260),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: Tween<double>(begin: -0.008, end: 0.008).animate(_c),
      child: widget.child,
    );
  }
}

/// Keterangan warna denah: Tersedia, Terisi, [selectedLabel], Rusak.
class PrakDeskLegend extends StatelessWidget {
  final String selectedLabel;

  /// Mode pindah meja: keterangan meja asal (putih bergaris merah).
  final String? originLabel;
  const PrakDeskLegend({
    super.key,
    this.selectedLabel = 'Dipilih',
    this.originLabel,
  });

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
        if (originLabel != null) _Legend(kind: 4, text: originLabel!),
        const _Legend(kind: 3, text: 'Rusak'),
      ],
    );
  }
}

/// Kotak + keterangan.
class _Legend extends StatelessWidget {
  /// 0 tersedia, 1 terisi, 2 dipilih, 3 rusak, 4 meja asal (pindah).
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
          4 => Colors.white,
          _ => LabColors.tagRedBg,
        },
        borderRadius: BorderRadius.circular(4),
        border: kind == 4
            ? Border.all(color: ItlgColors.primary, width: 1.4)
            : kind == 0 || kind == 1
            ? Border.all(color: PrakNeu.innerBorder, width: 1)
            : null,
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        box,
        const SizedBox(width: 6),
        Text(
          text,
          style: labText(11, w: kMedium, c: ItlgColors.textSubtle),
        ),
      ],
    );
  }
}
