// Jejak aksi Gyro di halaman tujuan: kartu "Gyro baru saja ..." berisi apa
// yang dibuka / diisi / diubah (sebelum → sesudah) + kilau tepi layar.
import 'dart:async';

import 'package:flutter/material.dart';

import '../agent/gyro_types.dart';
import 'gyro_style.dart';

class GyroTraceOverlay {
  GyroTraceOverlay._();

  static OverlayEntry? _current;

  /// Tampilkan jejak di atas halaman yang sedang terlihat.
  static void show(OverlayState overlay, GyroTrace trace) {
    _current?.remove();
    _current = null;
    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (_) => _TraceView(
        trace: trace,
        onDone: () {
          if (identical(_current, entry)) _current = null;
          if (entry.mounted) entry.remove();
        },
      ),
    );
    _current = entry;
    overlay.insert(entry);
  }

  static void hide() {
    _current?.remove();
    _current = null;
  }
}

class _TraceView extends StatefulWidget {
  final GyroTrace trace;
  final VoidCallback onDone;
  const _TraceView({required this.trace, required this.onDone});

  @override
  State<_TraceView> createState() => _TraceViewState();
}

class _TraceViewState extends State<_TraceView> with TickerProviderStateMixin {
  late final AnimationController _in = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..forward();
  late final AnimationController _glow = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  )..forward();
  Timer? _timer;
  bool _closing = false;
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    final int rows = widget.trace.changes.length;
    _timer = Timer(
      Duration(milliseconds: 5500 + 900 * (rows > 5 ? 5 : rows)),
      _close,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    _in.dispose();
    _glow.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    await _in.reverse();
    widget.onDone();
  }

  (String, Color, Color) get _badge {
    switch (widget.trace.kind) {
      case 'ubah':
        return (
          'DIUBAH GYRO',
          const Color(0xFF2E9B5B),
          const Color(0xFFE8F5EE),
        );
      case 'isi':
        return ('DIISI GYRO', const Color(0xFF9B712E), const Color(0xFFFBF1DC));
      default:
        return ('DIBUKA GYRO', GyroColors.secondary, const Color(0xFFDEE9F4));
    }
  }

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.of(context).padding.top;
    final t = widget.trace;
    final (badge, badgeFg, badgeBg) = _badge;
    final shown = _expanded ? t.changes : t.changes.take(4).toList();
    final hidden = t.changes.length - shown.length;

    return Stack(
      children: [
        // Kilau tepi layar: tanda Gyro baru saja bekerja di halaman ini
        Positioned.fill(
          child: IgnorePointer(
            child: AnimatedBuilder(
              animation: _glow,
              builder: (_, __) {
                final v = (1 - _glow.value);
                return DecoratedBox(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(
                        0xFFF5B800,
                      ).withValues(alpha: 0.55 * v),
                      width: 4 + 6 * v,
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        Positioned(
          top: top + 8,
          left: 12,
          right: 12,
          child: SlideTransition(
            position: Tween<Offset>(
              begin: const Offset(0, -0.4),
              end: Offset.zero,
            ).animate(CurvedAnimation(parent: _in, curve: Curves.easeOutCubic)),
            child: FadeTransition(
              opacity: _in,
              child: GestureDetector(
                onTap: () => setState(() => _expanded = !_expanded),
                onVerticalDragEnd: (d) {
                  if ((d.primaryVelocity ?? 0) < -100) _close();
                },
                child: Material(
                  color: Colors.white,
                  elevation: 10,
                  shadowColor: const Color(0x33000000),
                  borderRadius: BorderRadius.circular(20),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 12, 8, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        ClipOval(
                          child: Image.asset(
                            'assets/gyro/gyro_avatar.png',
                            width: 40,
                            height: 40,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const Icon(
                              Icons.smart_toy_rounded,
                              size: 32,
                              color: GyroColors.secondary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: badgeBg,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  badge,
                                  style: TextStyle(
                                    fontFamily: GyroColors.font,
                                    fontSize: 10,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 0.4,
                                    color: badgeFg,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                t.title,
                                style: const TextStyle(
                                  fontFamily: GyroColors.font,
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  height: 1.25,
                                  color: GyroColors.text,
                                ),
                              ),
                              if (t.subtitle != null && t.subtitle!.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Text(
                                    t.subtitle!,
                                    style: const TextStyle(
                                      fontFamily: GyroColors.font,
                                      fontSize: 12,
                                      height: 1.25,
                                      color: GyroColors.textMuted,
                                    ),
                                  ),
                                ),
                              for (final c in shown) _ChangeRow(change: c),
                              if (hidden > 0)
                                Padding(
                                  padding: const EdgeInsets.only(top: 4),
                                  child: Text(
                                    '+$hidden perubahan lain • ketuk untuk melihat',
                                    style: const TextStyle(
                                      fontFamily: GyroColors.font,
                                      fontSize: 11,
                                      color: GyroColors.secondary,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                        InkWell(
                          customBorder: const CircleBorder(),
                          onTap: _close,
                          child: const Padding(
                            padding: EdgeInsets.all(6),
                            child: Icon(
                              Icons.close_rounded,
                              size: 18,
                              color: GyroColors.textMuted,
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
        ),
      ],
    );
  }
}

class _ChangeRow extends StatelessWidget {
  final GyroChange change;
  const _ChangeRow({required this.change});

  @override
  Widget build(BuildContext context) {
    const base = TextStyle(
      fontFamily: GyroColors.font,
      fontSize: 12,
      height: 1.3,
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 92,
            child: Text(
              change.label,
              style: base.copyWith(color: GyroColors.textMuted),
            ),
          ),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                if (change.before != null && change.before!.isNotEmpty) ...[
                  Text(
                    change.before!,
                    style: base.copyWith(
                      color: const Color(0xFFB3261E),
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    size: 13,
                    color: GyroColors.textMuted,
                  ),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE8F5EE),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    change.after,
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis,
                    style: base.copyWith(
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF1F6B3F),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
