// Komponen visual halaman Gyro (Design System ITLG), dipakai bersama
// halaman Tanya Gyro dan Latih Suaraku.
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'gyro_mascot_view.dart';

// Warna & gaya (Design System ITLG)

class GyroColors {
  static const String font = 'Montserrat';
  static const Color primary = Color(0xFF850909);
  static const Color secondary = Color(0xFF2369B7);
  static const Color bgTop = Color(0xFFF8FAFC);
  static const Color bgBottom = Color(0xFFE8ECF1);
  static const Color surfaceDark = Color(0xFFF5F5F5);
  static const Color text = Color(0xFF0A0B0C);
  static const Color textMuted = Color(0xFF5B636B);
  static const Color placeholder = Color(0xFF6B7280);
  static const Color border = Color(0xFFE3E6EA);
  static const Color inputBg = Color(0xFFF9FAFB);
  static const Color success = Color(0xFF2E9B5B);
  static const Color warning = Color(0xFFD99A00);

  /// Efek bayangan kartu dan tombol.
  static const List<BoxShadow> outlineShadow = [
    BoxShadow(offset: Offset(1, 1), blurRadius: 3, color: Color(0x0F000000)),
    BoxShadow(offset: Offset(4, 5), blurRadius: 6, color: Color(0x0D000000)),
    BoxShadow(offset: Offset(8, 12), blurRadius: 8, color: Color(0x08000000)),
    BoxShadow(offset: Offset(14, 21), blurRadius: 10, color: Color(0x03000000)),
  ];

  static const List<BoxShadow> primaryShadow = [
    ...outlineShadow,
    BoxShadow(offset: Offset(0, 4), blurRadius: 4, color: Color(0x40850909)),
  ];
}

// Komponen

class GyroStatusPill extends StatelessWidget {
  final GyroMood mood;

  /// Label khusus (mis. "Mengenali suara"), menggantikan label dari mood.
  final String? label;
  final Color? color;
  const GyroStatusPill({super.key, required this.mood, this.label, this.color});

  (String, Color) get _style {
    switch (mood) {
      case GyroMood.hello:
        return ('Menyapa', GyroColors.success);
      case GyroMood.idle:
        return ('Santai', GyroColors.success);
      case GyroMood.listening:
        return ('Mendengarkan', GyroColors.warning);
      case GyroMood.thinking:
        return ('Berpikir', GyroColors.secondary);
      case GyroMood.answer:
      case GyroMood.talking:
        return ('Menjawab', GyroColors.primary);
      case GyroMood.poke:
      case GyroMood.giggle:
      case GyroMood.pat:
      case GyroMood.happy:
      case GyroMood.salute:
      case GyroMood.run:
        return ('Senang', GyroColors.success);
      case GyroMood.surprised:
        return ('Kaget', GyroColors.warning);
      case GyroMood.shy:
        return ('Malu', GyroColors.secondary);
      case GyroMood.confused:
        return ('Bingung', GyroColors.warning);
      case GyroMood.angry:
        return ('Kesal', Color(0xFFB3261E));
    }
  }

  @override
  Widget build(BuildContext context) {
    final (moodLabel, moodColor) = _style;
    final label = this.label ?? moodLabel;
    final color = this.color ?? moodColor;
    return Container(
      height: 36,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: GyroColors.outlineShadow,
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GyroRadioDot(color: color),
            const SizedBox(width: 8),
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 200),
              // Transisi tanpa key: transisi bawaan memberi key dari label,
              // sehingga mood yang bolak-balik cepat (Senang → Kaget → Senang
              // saat maskot diusap) memunculkan dua label sama sekaligus →
              // "Duplicate keys" dan pill melebar menutupi tombol kembali.
              transitionBuilder: (child, anim) =>
                  FadeTransition(opacity: anim, child: child),
              child: Text(
                label,
                key: ValueKey(label),
                style: const TextStyle(
                  fontFamily: GyroColors.font,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  height: 1.3,
                  color: GyroColors.textMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GyroRadioDot extends StatelessWidget {
  final Color color;
  const GyroRadioDot({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      width: 14,
      height: 14,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.6),
      ),
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        width: 6,
        height: 6,
        decoration: BoxDecoration(shape: BoxShape.circle, color: color),
      ),
    );
  }
}

class GyroSpeechBubble extends StatelessWidget {
  final String text;
  const GyroSpeechBubble({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(maxWidth: 200),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: GyroColors.outlineShadow,
      ),
      child: AnimatedSize(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
        alignment: Alignment.topLeft,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (child, anim) => FadeTransition(
            opacity: anim,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.96, end: 1).animate(anim),
              alignment: Alignment.centerLeft,
              child: child,
            ),
          ),
          child: Text(
            text,
            key: ValueKey(text),
            style: const TextStyle(
              fontFamily: GyroColors.font,
              fontSize: 14,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: GyroColors.text,
            ),
          ),
        ),
      ),
    );
  }
}

class GyroPlatform extends StatelessWidget {
  const GyroPlatform({super.key});

  @override
  Widget build(BuildContext context) {
    return const CustomPaint(painter: GyroPlatformPainter());
  }
}

/// Piringan Gyro
class GyroPlatformPainter extends CustomPainter {
  const GyroPlatformPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 308, sy = size.height / 66;
    Rect r(double x, double y, double w, double h) =>
        Rect.fromLTWH(x * sx, y * sy, w * sx, h * sy);

    // Lapisan dasar piringan maskot
    final outer = r(0, 0, 308, 66);
    final outerPath = Path()..addOval(outer);
    canvas.drawPath(outerPath, Paint()..color = Colors.white);
    canvas.save();
    canvas.clipPath(outerPath);
    for (final (offset, blur, color) in [
      (Offset(6.3 * sx, 6.3 * sy), 6.3 * sx, const Color(0x1F000000)),
      (Offset(0, -3.1 * sy), 6.3 * sx, const Color(0x0D000000)),
    ]) {
      final ring = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(outer.inflate(40))
        ..addOval(outer);
      canvas.drawPath(
        ring.shift(offset),
        Paint()
          ..color = color
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur / 2),
      );
    }
    canvas.restore();

    // Lapisan tengah piringan maskot
    final mid = r(42, 14, 223, 31);
    canvas.drawOval(
      mid.shift(Offset(0, 6.3 * sy)),
      Paint()
        ..color = const Color(0x1A000000)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, 3.1 * sx / 2),
    );
    canvas.drawOval(mid, Paint()..color = const Color(0xFFF7F7F7));

    // Lapisan dalam piringan maskot
    canvas.drawOval(
      r(80, 22, 146, 16),
      Paint()..color = const Color(0xFFE6E6E6),
    );
  }

  @override
  bool shouldRepaint(covariant GyroPlatformPainter oldDelegate) => false;
}

class GyroUserBubble extends StatelessWidget {
  final String text;
  final double maxWidth;
  const GyroUserBubble({super.key, required this.text, required this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: GyroColors.primary,
        borderRadius: BorderRadius.circular(18),
        boxShadow: GyroColors.primaryShadow,
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: GyroColors.font,
          fontSize: 14,
          fontWeight: FontWeight.w500,
          height: 1.3,
          color: Colors.white,
        ),
      ),
    );
  }
}

class GyroTextBubble extends StatelessWidget {
  final String text;
  final double maxWidth;
  const GyroTextBubble({super.key, required this.text, required this.maxWidth});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: BoxConstraints(maxWidth: maxWidth, minHeight: 36),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: GyroColors.surfaceDark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontFamily: GyroColors.font,
          fontSize: 14,
          fontWeight: FontWeight.w400,
          height: 1.3,
          color: GyroColors.text,
        ),
      ),
    );
  }
}

class GyroTypingIndicator extends StatefulWidget {
  const GyroTypingIndicator({super.key});

  @override
  State<GyroTypingIndicator> createState() => GyroTypingIndicatorState();
}

class GyroTypingIndicatorState extends State<GyroTypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 72,
      height: 36,
      decoration: BoxDecoration(
        color: GyroColors.surfaceDark,
        borderRadius: BorderRadius.circular(18),
      ),
      child: AnimatedBuilder(
        animation: _c,
        builder: (context, _) => Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(3, (i) {
            final t = (_c.value - i * 0.18) % 1.0;
            final wave = t < 0.5 ? math.sin(t * 2 * math.pi) : 0.0;
            return Padding(
              padding: EdgeInsets.only(left: i == 0 ? 0 : 6),
              child: Transform.translate(
                offset: Offset(0, -3 * wave),
                child: Opacity(
                  opacity: 0.45 + 0.55 * wave.clamp(0.0, 1.0),
                  child: Container(
                    width: 8,
                    height: 8,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: GyroColors.placeholder,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
      ),
    );
  }
}

class GyroQuickReplyChip extends StatelessWidget {
  final String label;
  final bool enabled;
  final VoidCallback onTap;
  const GyroQuickReplyChip({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: enabled ? 1 : 0.5,
      child: Material(
        color: Colors.white,
        shape: const StadiumBorder(side: BorderSide(color: GyroColors.border)),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: enabled ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: GyroColors.font,
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.3,
                  color: GyroColors.text,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GyroInputField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;
  final ValueChanged<String> onSubmitted;

  const GyroInputField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: CustomPaint(
        foregroundPainter: const GyroInnerShadowPainter(radius: 24),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: GyroColors.inputBg,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Center(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                onChanged: onChanged,
                onSubmitted: onSubmitted,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                cursorColor: GyroColors.primary,
                style: const TextStyle(
                  fontFamily: GyroColors.font,
                  fontSize: 14,
                  height: 1.3,
                  color: GyroColors.text,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  errorBorder: InputBorder.none,
                  focusedErrorBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  hintText: 'Tanya sesuatu ke Gyro...',
                  hintStyle: TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 14,
                    height: 1.3,
                    color: GyroColors.placeholder,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class GyroSendButton extends StatelessWidget {
  final bool enabled;
  final VoidCallback onTap;
  const GyroSendButton({super.key, required this.enabled, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 200),
      opacity: enabled ? 1 : 0.6,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          shape: BoxShape.circle,
          boxShadow: GyroColors.primaryShadow,
        ),
        child: Material(
          color: GyroColors.primary,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: enabled ? onTap : null,
            child: const SizedBox(
              width: 52,
              height: 52,
              child: Icon(
                Icons.arrow_forward_rounded,
                size: 22,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Efek bayangan kolom input pesan.
class GyroInnerShadowPainter extends CustomPainter {
  final double radius;
  const GyroInnerShadowPainter({required this.radius});

  static const List<BoxShadow> _shadows = [
    BoxShadow(offset: Offset(4, 4), blurRadius: 4, color: Color(0x1F000000)),
    BoxShadow(offset: Offset(0, -2), blurRadius: 4, color: Color(0x0D000000)),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final rrect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas.save();
    canvas.clipRRect(rrect);
    for (final s in _shadows) {
      final paint = Paint()
        ..color = s.color
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, s.blurSigma);
      final path = Path()
        ..fillType = PathFillType.evenOdd
        ..addRect((Offset.zero & size).inflate(30))
        ..addRRect(rrect);
      canvas.drawPath(path.shift(s.offset), paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant GyroInnerShadowPainter old) =>
      old.radius != radius;
}
