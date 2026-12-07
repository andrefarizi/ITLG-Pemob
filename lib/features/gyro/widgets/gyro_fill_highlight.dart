// Sorotan kolom form yang diisi Gyro: bingkai kuning berdenyut + label
// "Diisi Gyro" yang memudar setelah beberapa detik.
import 'package:flutter/material.dart';

class GyroFillHighlight extends StatefulWidget {
  final bool active;
  final Widget child;
  const GyroFillHighlight({
    super.key,
    required this.active,
    required this.child,
  });

  @override
  State<GyroFillHighlight> createState() => _GyroFillHighlightState();
}

class _GyroFillHighlightState extends State<GyroFillHighlight>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 6500),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.forward();
  }

  @override
  void didUpdateWidget(covariant GyroFillHighlight old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) _c.forward(from: 0);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      child: widget.child,
      builder: (context, child) {
        final t = _c.value;
        // berdenyut 3x lalu memudar (struktur widget tetap sama supaya
        // kolom input tidak kehilangan fokus)
        final pulse = 0.5 + 0.5 * (1 - (t * 6 % 2 - 1).abs());
        final fade = t < 0.75 ? 1.0 : (1 - (t - 0.75) / 0.25);
        final a = t >= 1 ? 0.0 : (0.35 + 0.5 * pulse) * fade;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: const Color(0xFFF5B800).withValues(alpha: a),
                  width: 2.2,
                ),
              ),
              child: child,
            ),
            Positioned(
              top: -9,
              right: 6,
              child: IgnorePointer(
                child: Opacity(
                  opacity: t >= 1 ? 0.0 : fade.clamp(0.0, 1.0),
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFBF1DC),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFF5B800)),
                    ),
                    // ikon saja: tulisan "Diisi Gyro" tidak diulang di tiap kolom
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      size: 12,
                      color: Color(0xFF9B712E),
                    ),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
