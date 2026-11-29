import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import 'prak_google_map.dart';

/// Komponen khusus halaman Praktikan & sistem Neumorphism bersama Aslab.

// Token Neumorphism (Praktikan & Aslab)

class PrakNeu {
  PrakNeu._();

  /// Warna dasar canvas halaman dan permukaan card utama (selaras).
  static const Color canvas = Color(0xFFEEF0F4);

  /// Permukaan cekung/flat untuk elemen di dalam card, input, dan track.
  static const Color recessed = Color(0xFFE6E9EF);

  /// Permukaan sedikit lebih redup untuk slot terisi/nonaktif.
  static const Color recessedDeep = Color(0xFFDCE1EA);

  /// Border dalam tipis 1px pada elemen recessed/flat.
  static final Color innerBorder = Colors.white.withValues(alpha: 0.6);

  /// Garis pemisah lembut di atas permukaan neumorphism.
  static const Color divider = Color(0xFFDADFE8);

  /// Kalibrasi dual shadow halus untuk outer card dan tombol interaktif.
  static final List<BoxShadow> raised = [
    BoxShadow(
      offset: const Offset(-4, -4),
      blurRadius: 11,
      color: Colors.white.withValues(alpha: 0.85),
    ),
    BoxShadow(
      offset: const Offset(4, 4),
      blurRadius: 11,
      color: const Color(0xFFD1D9E6).withValues(alpha: 0.75),
    ),
  ];

  /// Dekorasi outer card utama (extruded).
  static BoxDecoration card({double radius = 24, Color? color}) =>
      BoxDecoration(
        color: color ?? canvas,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: raised,
      );

  /// Dekorasi tombol sekunder / kontrol interaktif (extruded).
  static BoxDecoration button({double radius = 12, Color? color}) =>
      BoxDecoration(
        color: color ?? canvas,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: raised,
      );

  /// Dekorasi elemen di dalam card, input field, atau track (recessed/flat).
  static BoxDecoration recessedBox({
    double radius = 12,
    Color? color,
    Color? borderColor,
    double borderWidth = 1,
  }) =>
      BoxDecoration(
        color: color ?? recessed,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(
          color: borderColor ?? innerBorder,
          width: borderWidth,
        ),
      );
}

// Kerangka & Kartu Neumorphism Reusable (Praktikan & Aslab)

class NeuTopBar extends StatelessWidget {
  final VoidCallback? onLogoTap;
  const NeuTopBar({super.key, this.onLogoTap});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    return Container(
      height: top + kLabTopBarBody,
      padding: EdgeInsets.fromLTRB(19, top, 18, 14),
      decoration: BoxDecoration(
        color: PrakNeu.canvas,
        border: const Border(
          bottom: BorderSide(color: PrakNeu.divider, width: 1),
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onLogoTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ItlgLogoMark(size: 28.6),
                const SizedBox(width: 6.5),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ITLG',
                      style: ItlgText.style(
                        size: 14.82,
                        weight: FontWeight.w800,
                        fontStyle: FontStyle.italic,
                        height: 1.2,
                      ),
                    ),
                    Text('Mobile', style: labText(11.12)),
                  ],
                ),
              ],
            ),
          ),
          const Spacer(),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => labOpenGyro(context),
            child: Container(
              width: 146,
              height: 38.12,
              decoration: PrakNeu.button(radius: 24),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Image.asset(
                    'assets/gyro/gyro_avatar.png',
                    width: 34,
                    height: 34,
                    fit: BoxFit.contain,
                    filterQuality: FilterQuality.medium,
                  ),
                  const SizedBox(width: 5),
                  Text('Tanya Gyro',
                      style: labText(14.18, w: kBold, c: LabColors.gyroText)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class NeuBackButton extends StatelessWidget {
  final VoidCallback? onTap;
  final double size;
  const NeuBackButton({super.key, this.onTap, this.size = 40});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap ?? () => Navigator.of(context).maybePop(),
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: PrakNeu.canvas,
          shape: BoxShape.circle,
          boxShadow: PrakNeu.raised,
        ),
        child: const Icon(
          Icons.arrow_back_ios_new_rounded,
          size: 18,
          color: ItlgColors.primary,
        ),
      ),
    );
  }
}

class NeuSubPage extends StatelessWidget {
  final List<Widget> children;
  final VoidCallback? onLogoTap;
  final double gap;
  final VoidCallback? onBack;

  const NeuSubPage({
    super.key,
    required this.children,
    this.onLogoTap,
    this.gap = kLabSectionGap,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    final bar = labTopBarHeight(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark
          .copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        backgroundColor: PrakNeu.canvas,
        body: Stack(
          children: [
            Positioned.fill(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  16,
                  bar + 57,
                  16,
                  56 + MediaQuery.of(context).padding.bottom,
                ),
                child: LabColumn(gap: gap, children: children),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: NeuTopBar(onLogoTap: onLogoTap),
            ),
            Positioned(
              left: 16,
              top: bar + 7,
              child: NeuBackButton(onTap: onBack),
            ),
          ],
        ),
      ),
    );
  }
}

class NeuNavBar extends StatelessWidget {
  final List<LabNavItem> items;
  final int index;
  final ValueChanged<int> onChanged;

  const NeuNavBar({
    super.key,
    required this.items,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final inset = MediaQuery.of(context).padding.bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(12, 10, 12, inset > 22 ? inset : 22),
      decoration: BoxDecoration(
        color: PrakNeu.canvas,
        border: const Border(
          top: BorderSide(color: PrakNeu.divider, width: 1),
        ),
        boxShadow: [
          BoxShadow(
            offset: const Offset(0, -3),
            blurRadius: 10,
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ],
      ),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onChanged(i),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      curve: Curves.easeOut,
                      width: 52,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == index
                            ? ItlgColors.primary
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: LabIcon(
                        'nav_${items[i].icon}',
                        size: 20,
                        color: i == index ? Colors.white : ItlgColors.textSubtle,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      items[i].label,
                      maxLines: 1,
                      overflow: TextOverflow.clip,
                      softWrap: false,
                      style: labText(
                        11,
                        w: i == index ? kBold : kMedium,
                        c: i == index
                            ? ItlgColors.primary
                            : ItlgColors.textSubtle,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Outer card utama dengan dual shadow neumorphism halus.
class NeuCard extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  const NeuCard({
    super.key,
    required this.children,
    this.gap = 16,
    this.padding = const EdgeInsets.all(16),
    this.radius = 24,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: PrakNeu.card(radius: radius),
      child: LabColumn(gap: gap, children: children),
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// Kotak ikon recessed di dalam card neumorphism.
class NeuIconTile extends StatelessWidget {
  final String icon;
  final Color color;
  final double size;
  final double iconSize;

  const NeuIconTile(
    this.icon, {
    super.key,
    this.color = ItlgColors.primary,
    this.size = 36,
    this.iconSize = 20,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: PrakNeu.recessedBox(radius: size / 4),
      child: LabIcon(icon, size: iconSize, color: color),
    );
  }
}

/// Kontainer cekung/flat di dalam card (tanpa dual shadow).
class NeuInsetBox extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;

  const NeuInsetBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: PrakNeu.recessedBox(radius: 12),
      child: child,
    );
  }
}

/// Sub-metrik statistik bergaya recessed/flat.
class NeuStat extends StatelessWidget {
  final String icon;
  final String label;
  final String value;

  const NeuStat({
    super.key,
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: PrakNeu.recessedBox(radius: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          LabMeta(icon: icon, text: label, color: ItlgColors.textMuted),
          const Spacer(),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labText(14, w: kBold),
          ),
        ],
      ),
    );
  }
}

class NeuStatRow extends StatelessWidget {
  final List<NeuStat> stats;
  final double gap;
  const NeuStatRow({super.key, required this.stats, this.gap = 10});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        for (var i = 0; i < stats.length; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Expanded(child: stats[i]),
        ],
      ],
    );
  }
}

/// Progress bar dengan track recessed (#E6E9EF + border putih tipis).
class NeuProgress extends StatelessWidget {
  final String label;
  final String value;
  final double fraction;
  final Color color;

  const NeuProgress({
    super.key,
    required this.label,
    required this.value,
    required this.fraction,
    this.color = LabColors.green,
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 4,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: labText(12, c: ItlgColors.textSubtle)),
            ),
            Text(value, style: labText(12, w: kBold)),
          ],
        ),
        PrakTrack(fraction: fraction, color: color),
      ],
    );
  }
}

/// Item daftar: extruded bila berdiri sendiri, recessed/flat bila [flat] = true.
class NeuListItem extends StatelessWidget {
  final Widget leading;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final double titleSize;
  final bool flat;
  final VoidCallback? onTap;

  const NeuListItem({
    super.key,
    required this.leading,
    required this.title,
    required this.subtitle,
    this.trailing,
    this.titleSize = 14,
    this.flat = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 58),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        decoration: flat
            ? PrakNeu.recessedBox(radius: 12)
            : PrakNeu.card(radius: 16),
        child: Row(
          children: [
            leading,
            const SizedBox(width: 10),
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text(title, style: labText(titleSize, w: kBold)),
                  Text(subtitle,
                      style:
                          labText(11, w: kMedium, c: ItlgColors.textSubtle)),
                ],
              ),
            ),
            if (trailing != null) ...[const SizedBox(width: 10), trailing!],
          ],
        ),
      ),
    );
  }
}

/// Outer list card (extruded) untuk membungkus [NeuRowCard].
class NeuListCard extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  final EdgeInsetsGeometry padding;

  const NeuListCard({
    super.key,
    required this.children,
    this.gap = 10,
    this.padding = const EdgeInsets.all(12),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: PrakNeu.card(radius: 24),
      child: LabColumn(gap: gap, children: children),
    );
  }
}

/// Inner row card (recessed/flat, tanpa dual shadow) di dalam [NeuListCard].
class NeuRowCard extends StatelessWidget {
  final List<Widget> children;
  final double gap;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;

  const NeuRowCard({
    super.key,
    required this.children,
    this.gap = 12,
    this.padding = const EdgeInsets.all(14),
    this.radius = 16,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final card = Container(
      padding: padding,
      decoration: PrakNeu.recessedBox(radius: radius),
      child: LabColumn(gap: gap, children: children),
    );
    if (onTap == null) return card;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: card,
    );
  }
}

/// Deret tab neumorphism: tab aktif solid merah marun, tab lain extruded halus.
class NeuTabs extends StatelessWidget {
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;
  final double gap;
  final double hPadding;

  const NeuTabs({
    super.key,
    required this.labels,
    required this.index,
    required this.onChanged,
    this.gap = 12,
    this.hPadding = 14,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      clipBehavior: Clip.none,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++) ...[
            if (i > 0) SizedBox(width: gap),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onChanged(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                height: 39,
                padding: EdgeInsets.symmetric(horizontal: hPadding),
                alignment: Alignment.center,
                decoration: i == index
                    ? BoxDecoration(
                        color: ItlgColors.primary,
                        borderRadius: BorderRadius.circular(12),
                      )
                    : PrakNeu.button(radius: 12),
                child: Text(
                  labels[i],
                  style: labText(
                    12,
                    w: kBold,
                    c: i == index ? ItlgColors.surfaceWhite : ItlgColors.text,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Tombol sekunder neumorphism (#EEF0F4 + dual shadow halus, teks/ikon marun).
class NeuOutlineButton extends StatelessWidget {
  final String icon;
  final String label;
  final bool large;
  final VoidCallback? onTap;

  const NeuOutlineButton({
    super.key,
    required this.icon,
    required this.label,
    this.large = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: large ? 50 : 41,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: PrakNeu.button(radius: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            LabIcon(icon, size: large ? 22 : 16, color: ItlgColors.primary),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    labText(large ? 16 : 12, w: kBold, c: ItlgColors.primary),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Pill informasi ringan di atas permukaan neumorphism (recessed halus).
class NeuPill extends StatelessWidget {
  final String icon;
  final String text;
  final Color color;

  const NeuPill({
    super.key,
    required this.icon,
    required this.text,
    this.color = ItlgColors.textSubtle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: PrakNeu.recessedBox(radius: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          LabIcon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              softWrap: false,
              style: labText(12, c: color),
            ),
          ),
        ],
      ),
    );
  }
}

// Token

class PrakColors {
  PrakColors._();

  static const Color ink = Color(0xFF202124);
  static const Color ink2 = Color(0xFF17191B);
  static const Color faded = Color(0xFFA6ABAF);
  static const Color linkBlue = Color(0xFF1C5492);
  static const Color mutedRed = Color(0xFF2F0303);
  static const Color camera = Color(0xFF202325);
  static const Color line = Color(0xFFE3E6EA);
}

class PrakShadows {
  PrakShadows._();

  /// Efek bayangan untuk tombol hari yang tidak dipilih (kalibrasi neumorphism).
  static final List<BoxShadow> neu5 = PrakNeu.raised;

  /// Kotak ikon di kartu jadwal & Detail Praktikum.
  static final List<BoxShadow> tile = PrakNeu.raised;

  /// Efek bayangan ukuran kecil untuk kotak ikon.
  static final List<BoxShadow> outlineSmall = PrakNeu.raised;

  /// Efek bayangan lembut untuk tombol hari yang sedang aktif.
  static const List<BoxShadow> daySelected = [
    BoxShadow(offset: Offset(0, 3), blurRadius: 8, color: Color(0x38850909)),
  ];
}

// Kerangka

/// Isi halaman tab Praktikan: konten mulai di bawah header.
class PrakTabBody extends StatelessWidget {
  final List<Widget> children;
  final double left;
  final double top;
  final double gap;

  const PrakTabBody({
    super.key,
    required this.children,
    this.left = 16,
    this.top = 20,
    this.gap = kLabSectionGap,
  });

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding:
          EdgeInsets.fromLTRB(left, labTopBarHeight(context) + top, 16, 40),
      child: LabColumn(gap: gap, children: children),
    );
  }
}

/// Teks tautan merah di tengah.
class PrakLink extends StatelessWidget {
  final String text;
  final VoidCallback onTap;
  const PrakLink(this.text, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Text(text,
          textAlign: TextAlign.center,
          style: labText(12, w: kBold, c: ItlgColors.primary)),
    );
  }
}

/// Teks tautan aksi di sisi kanan judul bagian.
class PrakSideLink extends StatelessWidget {
  final String text;
  final VoidCallback? onTap;
  const PrakSideLink(this.text, {super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final t = Text(text, style: labText(12, c: ItlgColors.primary));
    if (onTap == null) return t;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.symmetric(vertical: 4), child: t),
    );
  }
}

/// Baris dua ujung (judul kiri, tautan/tag kanan).
class PrakSpaceRow extends StatelessWidget {
  final Widget left;
  final Widget right;
  const PrakSpaceRow({super.key, required this.left, required this.right});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: left),
        const SizedBox(width: 8),
        right,
      ],
    );
  }
}

/// Garis pemisah.
class PrakDivider extends StatelessWidget {
  const PrakDivider({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, color: PrakNeu.divider);
  }
}

// Elemen kecil

/// Kotak angka merah (nomor pertemuan / soal).
class PrakNumberTile extends StatelessWidget {
  final String number;
  const PrakNumberTile(this.number, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: ItlgColors.primary,
        borderRadius: BorderRadius.circular(9),
      ),
      child: Text(number, style: labText(16, w: kBold, c: Colors.white)),
    );
  }
}

/// Kotak buku dengan ikon basil:book-solid merah tua.
class PrakBookTile extends StatelessWidget {
  final Color color;
  final Widget? child;
  const PrakBookTile({super.key, this.color = PrakNeu.recessed, this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 36,
      height: 36.5,
      alignment: Alignment.center,
      decoration: PrakNeu.recessedBox(radius: 9.1, color: color),
      child: child ??
          const LabIcon('book_solid', size: 27.4, color: ItlgColors.primaryDark),
    );
  }
}

/// Kotak ikon untuk berkas & kuis.
class PrakFileIcon extends StatelessWidget {
  final String icon;
  final Color color;
  final double iconSize;
  final double radius;
  final List<BoxShadow> shadows;

  const PrakFileIcon({
    super.key,
    this.icon = 'outline_assignment',
    this.color = ItlgColors.primary,
    this.iconSize = 18,
    this.radius = 9,
    this.shadows = const [],
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: PrakNeu.recessedBox(radius: radius, color: PrakNeu.canvas),
      child: LabIcon(icon, size: iconSize, color: color),
    );
  }
}

/// Tag yang dipakai di Detail Praktikum & Daftar.
class PrakTag17 extends StatelessWidget {
  final String text;
  final bool red;
  const PrakTag17(this.text, {super.key, this.red = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 17,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      decoration: BoxDecoration(
        color: red ? LabColors.tagRedBg : LabColors.tagBlueBg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(text,
            style: labText(10,
                w: kSemiBold,
                c: red ? ItlgColors.primary : ItlgColors.secondary)),
      ),
    );
  }
}

/// Chip hijau "Presensi Berlangsung" di Beranda.
class PrakLiveChip24 extends StatelessWidget {
  final String text;
  const PrakLiveChip24(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: LabColors.greenBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LabRingDot(color: LabColors.green),
          const SizedBox(width: 10),
          Flexible(
            child: Text(text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labText(12, w: kBold, c: LabColors.green)),
          ),
        ],
      ),
    );
  }
}

/// Lencana status pengerjaan tugas atau kuis.
class PrakSoftChip extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;

  const PrakSoftChip(this.text,
      {super.key, required this.bg, required this.fg});

  const PrakSoftChip.warn(this.text, {super.key})
      : bg = LabColors.warnSoftBg,
        fg = LabColors.warnText;

  const PrakSoftChip.done(this.text, {super.key})
      : bg = LabColors.greenBg,
        fg = LabColors.green;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 19,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(text,
            maxLines: 1,
            softWrap: false,
            style: labText(11, w: kSemiBold, c: fg)),
      ),
    );
  }
}

/// Chip kuning lebar tetap ("Belum Dikumpulkan").
class PrakWarnChipWide extends StatelessWidget {
  final String text;
  final bool italic;
  const PrakWarnChipWide(this.text, {super.key, this.italic = false});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 172,
      height: 22,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: LabColors.warnBg,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Text(
        text,
        style: labText(12, w: kSemiBold, c: LabColors.warnText).copyWith(
            fontStyle: italic ? FontStyle.italic : FontStyle.normal),
      ),
    );
  }
}

/// Pill recessed untuk timer kuis (ikon & teks merah).
class PrakTimerPill extends StatelessWidget {
  final String text;
  const PrakTimerPill(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 24,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: PrakNeu.recessedBox(radius: 12),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const LabIcon('clock', size: 12, color: ItlgColors.primary),
          const SizedBox(width: 4),
          Text(text, style: labText(12, w: kBold, c: ItlgColors.primary)),
        ],
      ),
    );
  }
}

/// Ikon kecil + teks abu-abu (meta di Beranda, tinggi 18).
class PrakMetaR12 extends StatelessWidget {
  final String icon;
  final double iconWidth;
  final double iconHeight;
  final String text;

  /// Nama tebal setelah [text] ("Asisten: " + "Andi Pratama").
  final String? bold;

  const PrakMetaR12({
    super.key,
    required this.icon,
    required this.text,
    this.iconWidth = 13.3,
    this.iconHeight = 13.3,
    this.bold,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 18,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: iconWidth,
            height: iconHeight,
            child: LabIcon(icon,
                size: iconWidth > iconHeight ? iconWidth : iconHeight,
                color: ItlgColors.textSubtle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(text: text),
                  if (bold != null)
                    TextSpan(
                      text: bold,
                      style: labText(12, w: kBold, c: PrakColors.ink),
                    ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labText(12, c: ItlgColors.textSubtle)
                  .copyWith(height: bold == null ? 1.5 : 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// Informasi jadwal, ruangan, dan asisten pada kartu beranda.
class PrakScheduleMeta extends StatelessWidget {
  final String jadwal;
  final String room;
  final String asisten;
  const PrakScheduleMeta({
    super.key,
    required this.jadwal,
    required this.room,
    required this.asisten,
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 8,
      cross: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Flexible(
              child: PrakMetaR12(icon: 'm_clock13', text: jadwal),
            ),
            const SizedBox(width: 34),
            Flexible(
              child: PrakMetaR12(
                icon: 'm_location',
                iconWidth: 10.7,
                iconHeight: 13.3,
                text: room,
              ),
            ),
          ],
        ),
        PrakMetaR12(icon: 'm_badge', text: 'Asisten: ', bold: asisten),
      ],
    );
  }
}

/// Informasi sesi presensi yang sedang aktif.
class PrakSessionMeta extends StatelessWidget {
  const PrakSessionMeta({super.key});

  @override
  Widget build(BuildContext context) {
    final presensi = PresensiSyncService.instance;
    return ListenableBuilder(
      listenable: presensi,
      builder: (context, _) {
        final session = presensi.activeSession;
        final course =
            PraktikumSyncService.instance.courseById(session.courseId);
        return LabColumn(
          gap: 8,
          cross: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Flexible(
                  child: LabMeta(icon: 'clock', text: course.jadwalAbsensi),
                ),
                const SizedBox(width: 24),
                Flexible(
                  child: LabMeta(icon: 'location', text: session.labName),
                ),
              ],
            ),
            LabMeta(icon: 'person', text: 'Asisten: ${session.startedBy}'),
          ],
        );
      },
    );
  }
}

/// Batang progress recessed (#E6E9EF + border putih tipis) tanpa label.
class PrakTrack extends StatelessWidget {
  final double fraction;
  final Color color;
  const PrakTrack({super.key, required this.fraction, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 7,
      decoration: PrakNeu.recessedBox(radius: 4),
      clipBehavior: Clip.antiAlias,
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: fraction.clamp(0.0, 1.0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3.5),
          ),
        ),
      ),
    );
  }
}

/// Nilai besar: angka merah + "/ 100", rata bawah.
class PrakBigScore extends StatelessWidget {
  final String score;
  const PrakBigScore(this.score, {super.key});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(score, style: labText(34, w: kBold, c: ItlgColors.primary)),
        const SizedBox(width: 6),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Text('/ 100',
              style: labText(16, w: kBold, c: ItlgColors.textSubtle)),
        ),
      ],
    );
  }
}

/// Kotak ikon recessed di dalam kartu neumorphism.
class PrakIconWell extends StatelessWidget {
  final String icon;
  final Color color;
  const PrakIconWell(this.icon, {super.key, this.color = ItlgColors.primary});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 80,
        height: 80,
        alignment: Alignment.center,
        decoration: PrakNeu.recessedBox(radius: 20),
        child: LabIcon(icon, size: 38, color: color),
      ),
    );
  }
}

/// Kotak pemberitahuan berwarna dengan ikon.
class PrakNotice extends StatelessWidget {
  final String icon;
  final String text;
  final Color bg;
  final Color fg;
  final Color iconColor;

  const PrakNotice({
    super.key,
    required this.icon,
    required this.text,
    required this.bg,
    required this.fg,
    required this.iconColor,
  });

  /// Biru muda (informasi).
  const PrakNotice.info({super.key, required this.icon, required this.text})
      : bg = LabColors.tagBlueBg,
        fg = LabColors.blueDark,
        iconColor = ItlgColors.secondary;

  /// Kuning (peringatan ringan).
  const PrakNotice.warn({super.key, required this.icon, required this.text})
      : bg = LabColors.warnBg,
        fg = LabColors.warnText,
        iconColor = LabColors.warnText;

  /// Merah muda (di luar area).
  const PrakNotice.danger({super.key, required this.icon, required this.text})
      : bg = LabColors.tagRedBg,
        fg = ItlgColors.primary,
        iconColor = ItlgColors.primary;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          LabIcon(icon, size: 18, color: iconColor),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: labText(12, c: fg))),
        ],
      ),
    );
  }
}

/// Tombol nonaktif abu-abu dengan ikon gembok.
class PrakDisabledButton extends StatelessWidget {
  final String label;
  const PrakDisabledButton(this.label, {super.key});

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
          const LabIcon('lock_on', size: 22, color: Colors.white),
          const SizedBox(width: 8),
          Text(label, style: labText(16, w: kBold, c: Colors.white)),
        ],
      ),
    );
  }
}

/// Tombol merah dengan ikon di kanan teks ("Selanjutnya →", "Kerjakan Kuis →").
class PrakTrailingButton extends StatelessWidget {
  final String label;
  final String icon;
  final bool large;
  final VoidCallback onTap;

  const PrakTrailingButton({
    super.key,
    required this.label,
    required this.icon,
    required this.onTap,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: large ? 50 : 41,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: ItlgColors.primary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: ItlgShadows.primary,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labText(large ? 16 : 12,
                    w: kBold, c: ItlgColors.surfaceWhite),
              ),
            ),
            const SizedBox(width: 8),
            LabIcon(icon,
                size: large ? 22 : 16, color: ItlgColors.surfaceWhite),
          ],
        ),
      ),
    );
  }
}

/// Tombol merah tanpa ikon dan tanpa cahaya ("Kumpulkan Tugas").
class PrakPlainButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  const PrakPlainButton(this.label, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 41,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ItlgColors.primary,
          borderRadius: BorderRadius.circular(12),
          boxShadow: ItlgShadows.outline,
        ),
        child: Text(label,
            style: labText(12, w: kBold, c: ItlgColors.surfaceWhite)),
      ),
    );
  }
}

// Formulir

/// Pembungkus kolom input dengan label di bagian atas.
class PrakField extends StatelessWidget {
  final String label;
  final Widget child;
  const PrakField({super.key, required this.label, required this.child});

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 8,
      children: [Text(label, style: labText(14)), child],
    );
  }
}

/// Kolom isian.
class PrakInput extends StatefulWidget {
  final TextEditingController controller;
  final String? leadingIcon;
  final Color textColor;
  final String hint;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final bool obscure;
  final bool showObscureToggle;

  const PrakInput({
    super.key,
    required this.controller,
    this.leadingIcon,
    this.textColor = ItlgColors.text,
    this.hint = '',
    this.focusNode,
    this.keyboardType,
    this.obscure = false,
    this.showObscureToggle = true,
  });

  @override
  State<PrakInput> createState() => _PrakInputState();
}

class _PrakInputState extends State<PrakInput> {
  late FocusNode _focusNode;
  bool _isFocused = false;
  late bool _hidden = widget.obscure;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(PrakInput oldWidget) {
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: _isFocused ? const Color(0xFFF5F7FA) : PrakNeu.recessed,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isFocused ? ItlgColors.primary : PrakNeu.innerBorder,
          width: _isFocused ? 1.5 : 1.0,
        ),
      ),
      child: Row(
        children: [
          if (widget.leadingIcon != null) ...[
            LabIcon(
              widget.leadingIcon!,
              size: 18,
              color: _isFocused ? ItlgColors.primary : ItlgColors.textMuted,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: TextField(
              controller: widget.controller,
              focusNode: _focusNode,
              obscureText: _hidden,
              keyboardType: widget.keyboardType,
              cursorColor: ItlgColors.primary,
              cursorWidth: 2.0,
              cursorRadius: const Radius.circular(2),
              style: labText(14, c: widget.textColor),
              decoration: InputDecoration(
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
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
          if (widget.obscure && widget.showObscureToggle)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _hidden = !_hidden),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
                child: Icon(
                  _hidden
                      ? Icons.visibility_off_outlined
                      : Icons.visibility_outlined,
                  size: 20,
                  color: _isFocused ? ItlgColors.primary : ItlgColors.textMuted,
                ),
              ),
            )
          else
            const SizedBox(width: 4),
        ],
      ),
    );
  }
}

/// Kolom pilihan dengan chevron ke bawah (recessed).
class PrakSelect extends StatelessWidget {
  final String value;
  final VoidCallback onTap;
  const PrakSelect({super.key, required this.value, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: 48,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: PrakNeu.recessedBox(radius: 12),
        child: Row(
          children: [
            Expanded(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: labText(12),
              ),
            ),
            const SizedBox(width: 8),
            const LabIcon('chevron_down',
                size: 16, color: ItlgColors.textSubtle),
          ],
        ),
      ),
    );
  }
}

/// Area teks. Nonaktif = tidak bisa diketik.
class PrakTextArea extends StatefulWidget {
  final TextEditingController? controller;
  final String hint;
  final double height;
  final bool enabled;
  final FocusNode? focusNode;

  const PrakTextArea({
    super.key,
    this.controller,
    this.hint = '',
    this.height = 110,
    this.enabled = true,
    this.focusNode,
  });

  @override
  State<PrakTextArea> createState() => _PrakTextAreaState();
}

class _PrakTextAreaState extends State<PrakTextArea> {
  late FocusNode _focusNode;
  bool _isFocused = false;

  @override
  void initState() {
    super.initState();
    _focusNode = widget.focusNode ?? FocusNode();
    _focusNode.addListener(_onFocusChange);
  }

  @override
  void didUpdateWidget(PrakTextArea oldWidget) {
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
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      height: widget.height,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: _isFocused ? const Color(0xFFF5F7FA) : PrakNeu.recessed,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _isFocused ? ItlgColors.primary : PrakNeu.innerBorder,
          width: _isFocused ? 1.5 : 1.0,
        ),
      ),
      child: TextField(
        controller: widget.controller,
        focusNode: _focusNode,
        enabled: widget.enabled,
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
    );
  }
}

/// Area unggah berkas atau foto bukti (recessed di dalam card).
class PrakUploadBox extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool camera;
  final VoidCallback onTap;

  const PrakUploadBox({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.camera = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: PrakNeu.recessedBox(radius: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (camera)
              const NeuIconTile('camera')
            else
              Container(
                width: 60,
                height: 60,
                alignment: Alignment.center,
                decoration: PrakNeu.recessedBox(
                  radius: 14,
                  color: PrakNeu.canvas,
                ),
                child: const LabIcon('cloud_upload_outlined',
                    size: 36, color: ItlgColors.primary),
              ),
            const SizedBox(height: 7),
            Text(title,
                textAlign: TextAlign.center, style: labText(12, w: kBold)),
            const SizedBox(height: 7),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
          ],
        ),
      ),
    );
  }
}

/// Baris berkas di dalam kartu (recessed/flat): ikon tugas, nama, keterangan, aksi.
class PrakFileItem extends StatelessWidget {
  final String name;
  final String meta;
  final String action;
  final VoidCallback? onAction;

  const PrakFileItem({
    super.key,
    required this.name,
    required this.meta,
    required this.action,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minHeight: 56),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: PrakNeu.recessedBox(radius: 12),
      child: Row(
        children: [
          const PrakFileIcon(),
          const SizedBox(width: 10),
          Expanded(
            child: LabColumn(
              gap: 2,
              children: [
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: labText(12, w: kBold)),
                Text(meta,
                    style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onAction,
            child: Padding(
              padding: const EdgeInsets.all(4),
              child: LabIcon(action, size: 18, color: ItlgColors.primary),
            ),
          ),
        ],
      ),
    );
  }
}

/// Pilihan berikon (Jenis Pengajuan, Kategori Perangkat) di dalam card.
class PrakOptionChips extends StatelessWidget {
  final List<(String, String)> options;
  final int index;
  final ValueChanged<int> onChanged;

  const PrakOptionChips({
    super.key,
    required this.options,
    required this.index,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 10,
      runSpacing: 8,
      children: [
        for (var i = 0; i < options.length; i++)
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChanged(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              height: 39,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: i == index
                  ? BoxDecoration(
                      color: ItlgColors.primary,
                      borderRadius: BorderRadius.circular(12),
                    )
                  : PrakNeu.recessedBox(radius: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LabIcon(options[i].$1,
                      size: 14,
                      color: i == index ? Colors.white : ItlgColors.primary),
                  const SizedBox(width: 6),
                  Text(
                    options[i].$2,
                    style: labText(12,
                        w: kBold,
                        c: i == index
                            ? ItlgColors.surfaceWhite
                            : ItlgColors.text),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

/// Kotak centang.
class PrakCheckBox extends StatelessWidget {
  final bool checked;
  const PrakCheckBox(this.checked, {super.key});

  @override
  Widget build(BuildContext context) {
    if (checked) {
      return Container(
        width: 22,
        height: 22,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: ItlgColors.primary,
          borderRadius: BorderRadius.circular(6),
        ),
        child: const LabIcon('check', size: 14, color: Colors.white),
      );
    }
    return Container(
      width: 22,
      height: 22,
      decoration: PrakNeu.recessedBox(radius: 6),
    );
  }
}

/// Pilihan bercentang di dalam card (recessed/flat tanpa dual shadow).
class PrakCheckOption extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool checked;
  final VoidCallback onTap;

  const PrakCheckOption({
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
        PrakCheckBox(checked),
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
        decoration: PrakNeu.recessedBox(
          radius: 12,
          color: checked ? LabColors.tagRedBg : PrakNeu.recessed,
          borderColor: checked ? ItlgColors.primary : PrakNeu.innerBorder,
          borderWidth: checked ? 1.2 : 1,
        ),
        child: content,
      ),
    );
  }
}

/// Kolom cari (recessed) + tombol filter (extruded neumorphism).
class PrakSearchField extends StatelessWidget {
  final String hint;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final bool compact;

  /// Ketuk tombol filter (kanan). Null = tombol hanya hiasan.
  final VoidCallback? onFilter;

  /// Ada filter yang sedang aktif (ikon filter berwarna merah).
  final bool filterActive;

  const PrakSearchField({
    super.key,
    required this.hint,
    required this.controller,
    required this.onChanged,
    this.compact = false,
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
            padding: const EdgeInsets.symmetric(horizontal: 16),
            decoration: PrakNeu.recessedBox(radius: 12),
            child: Row(
              children: [
                LabIcon(compact ? 'm_search' : 'search',
                    size: 15, color: ItlgColors.textSubtle),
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
        const SizedBox(width: 10),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onFilter,
          child: Container(
            width: 48,
            height: 48,
            alignment: Alignment.center,
            decoration: PrakNeu.button(radius: 12),
            child: LabIcon(compact ? 'm_filter' : 'settings_horizontal',
                size: 15,
                color:
                    filterActive ? ItlgColors.primary : LabColors.filterIcon),
          ),
        ),
      ],
    );
  }
}

// Bintang penilaian

/// Label + "n / 5", lalu 5 bintang.
class PrakRatingRow extends StatelessWidget {
  final String label;

  /// 0 = belum dinilai ("– / 5").
  final int value;
  final ValueChanged<int>? onChanged;

  const PrakRatingRow({
    super.key,
    required this.label,
    required this.value,
    this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 8,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: labText(12, w: kBold))),
            Text(value == 0 ? '– / 5' : '$value / 5',
                style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
          ],
        ),
        Row(
          children: [
            for (var i = 1; i <= 5; i++) ...[
              if (i > 1) const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onChanged == null ? null : () => onChanged!(i),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 150),
                  child: LabIcon(
                    'star',
                    key: ValueKey<bool>(i <= value),
                    size: 28,
                    color:
                        i <= value ? ItlgColors.primary : LabColors.divider,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

// Stepper presensi (Verifikasi → Tanda Tangan → Selesai)

class PrakStepper extends StatelessWidget {
  /// 0 = Verifikasi aktif, 1 = Tanda Tangan aktif.
  final int step;
  const PrakStepper({super.key, required this.step});

  Widget _dot(int i) {
    if (i < step) {
      return Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            color: LabColors.green, shape: BoxShape.circle),
        child: const LabIcon('check', size: 12, color: Colors.white),
      );
    }
    if (i == step) {
      return Container(
        width: 24,
        height: 24,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
            color: ItlgColors.primary, shape: BoxShape.circle),
        child: Text('${i + 1}',
            style: labText(11, w: kBold, c: Colors.white)),
      );
    }
    return Container(
      width: 24,
      height: 24,
      alignment: Alignment.center,
      decoration: PrakNeu.recessedBox(radius: 12),
      child: Text('${i + 1}',
          style: labText(11, w: kBold, c: ItlgColors.textSubtle)),
    );
  }

  Widget _label(int i, String text) {
    final color = i < step
        ? LabColors.green
        : (i == step ? ItlgColors.primary : ItlgColors.textSubtle);
    return Text(text,
        maxLines: 1,
        style: labText(11, w: i == step ? kBold : kMedium, c: color));
  }

  Widget _line(bool done) => Expanded(
        child: Container(
          height: 2,
          margin: const EdgeInsets.symmetric(horizontal: 6),
          decoration: BoxDecoration(
            color: done ? LabColors.green : PrakNeu.divider,
            borderRadius: BorderRadius.circular(1),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    const labels = ['Verifikasi', 'Tanda Tangan', 'Selesai'];
    final row = Row(
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) _line(i <= step),
          _dot(i),
          const SizedBox(width: 6),
          _label(i, labels[i]),
        ],
      ],
    );
    return Container(
      height: 44,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: PrakNeu.card(radius: 16),
      // Sesuaikan skala stepper presensi dengan lebar layar
      child: LayoutBuilder(
        builder: (context, box) => FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: SizedBox(
            width: box.maxWidth < 300 ? 300 : box.maxWidth,
            height: 44,
            child: row,
          ),
        ),
      ),
    );
  }
}

// Pop-up "Presensi Tercatat"

/// Dialog konfirmasi presensi berhasil dicatat.
Future<void> prakShowPresensiBerhasil(
  BuildContext context, {
  required VoidCallback onPilihMeja,
  required VoidCallback onBeranda,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: 'Presensi Tercatat',
    barrierColor: const Color(0x660A0B0C),
    transitionDuration: const Duration(milliseconds: 250),
    pageBuilder: (_, __, ___) => const SizedBox.shrink(),
    transitionBuilder: (dialogContext, anim, _, __) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 370),
            child: Material(
              color: Colors.transparent,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 22),
                decoration: PrakNeu.card(radius: 24),
                child: LabColumn(
                  gap: 13,
                  children: [
                    const Center(
                      child: PrakIconWell('circle_check',
                          color: LabColors.green),
                    ),
                    Text('Presensi Tercatat',
                        textAlign: TextAlign.center,
                        style: labText(22, w: kBold)),
                    Text(
                      _presensiBerhasilText(),
                      textAlign: TextAlign.center,
                      style: labText(14, c: ItlgColors.textMuted),
                    ),
                    LabPrimaryButton(
                      icon: 'desktop_device',
                      label: 'Pilih Meja Praktikum',
                      large: true,
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        onPilihMeja();
                      },
                    ),
                    NeuOutlineButton(
                      icon: 'home',
                      label: 'Kembali ke Beranda',
                      large: true,
                      onTap: () {
                        Navigator.of(dialogContext).pop();
                        onBeranda();
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Peta (Google Maps nyata + pin lab + posisi anda).
class PrakLocationMap extends StatelessWidget {
  final bool inside;
  const PrakLocationMap({super.key, required this.inside});

  @override
  Widget build(BuildContext context) {
    return PrakGoogleMap(inside: inside);
  }
}

// Sheet pilihan (Neumorphism)

/// Widget bottom sheet pemilih opsi.
Future<int?> prakShowPicker(
  BuildContext context, {
  required String title,
  required List<String> options,
  required int selected,
}) {
  return showGeneralDialog<int>(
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
          // Daftar panjang (mis. 48 slot jadwal) harus bisa di-scroll
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.8,
          ),
          child: Material(
            color: PrakNeu.canvas,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 32 + MediaQuery.of(sheetContext).padding.bottom),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: PrakNeu.recessedDeep,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(title, style: labText(16, w: kBold, c: Colors.black)),
                  const SizedBox(height: 12),
                  Flexible(
                    child: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (var i = 0; i < options.length; i++) ...[
                            if (i > 0) const SizedBox(height: 8),
                            GestureDetector(
                              behavior: HitTestBehavior.opaque,
                              onTap: () => Navigator.of(sheetContext).pop(i),
                              child: Container(
                                height: 48,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                decoration: PrakNeu.recessedBox(
                                  radius: 12,
                                  color: i == selected
                                      ? LabColors.tagRedBg
                                      : PrakNeu.recessed,
                                  borderColor: i == selected
                                      ? ItlgColors.primary
                                      : PrakNeu.innerBorder,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        options[i],
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: labText(
                                          12,
                                          w: i == selected ? kBold : kMedium,
                                          c: i == selected
                                              ? ItlgColors.primary
                                              : ItlgColors.text,
                                        ),
                                      ),
                                    ),
                                    if (i == selected) ...[
                                      const SizedBox(width: 8),
                                      const LabIcon('check',
                                          size: 16, color: ItlgColors.primary),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Format detik menjadi "mm:ss".
String prakClock(int seconds) {
  final s = seconds < 0 ? 0 : seconds;
  final m = (s ~/ 60).toString().padLeft(2, '0');
  final r = (s % 60).toString().padLeft(2, '0');
  return '$m:$r';
}

/// Ringkasan informasi pada dialog presensi berhasil.
String _presensiBerhasilText() {
  const hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
  const bulan = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  final session = PresensiSyncService.instance.activeSession;
  final course = PraktikumSyncService.instance.courseById(session.courseId);
  // Jam WIB (UTC+7), tidak bergantung zona waktu perangkat.
  final now = DateTime.now().toUtc().add(const Duration(hours: 7));
  final jam =
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  return 'Kehadiran anda pada Praktikum ${course.name} Pertemuan '
      '${session.meetingNumber}, ${hari[now.weekday - 1]} ${now.day} '
      '${bulan[now.month - 1]} ${now.year} pukul $jam WIB berhasil dicatat '
      'beserta tanda tangan.';
}
