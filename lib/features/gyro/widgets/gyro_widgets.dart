// Komponen tambahan Gyro mode suara: tombol mikrofon, chip identitas suara,
// dan kartu jawaban (info + tombol aksi + konfirmasi).
import 'package:flutter/material.dart';

import '../agent/gyro_types.dart';
import '../voice/gyro_voiceprints.dart';
import 'gyro_style.dart';

/// Tombol mikrofon bulat dengan cincin yang membesar mengikuti suara.
class GyroMicButton extends StatelessWidget {
  final bool active;
  final bool enabled;
  final double level; // 0..1
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  const GyroMicButton({
    super.key,
    required this.active,
    required this.enabled,
    required this.level,
    required this.onTap,
    this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final ring = active ? 52 + 22 * level.clamp(0.0, 1.0) : 52.0;
    return SizedBox(
      width: 52,
      height: 52,
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (active)
            AnimatedContainer(
              duration: const Duration(milliseconds: 90),
              width: ring,
              height: ring,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: GyroColors.primary.withValues(
                  alpha: 0.14 + 0.16 * level.clamp(0.0, 1.0),
                ),
              ),
            ),
          AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: enabled ? 1 : 0.6,
            child: DecoratedBox(
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: GyroColors.primaryShadow,
              ),
              child: Material(
                color: active ? const Color(0xFFB3261E) : GyroColors.primary,
                shape: const CircleBorder(),
                child: InkWell(
                  customBorder: const CircleBorder(),
                  onTap: enabled ? onTap : null,
                  onLongPress: enabled ? onLongPress : null,
                  child: SizedBox(
                    width: 52,
                    height: 52,
                    child: Icon(
                      active ? Icons.stop_rounded : Icons.mic_rounded,
                      size: 24,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Chip kecil di bawah status: siapa yang dikenali dari suaranya.
class GyroVoiceChip extends StatelessWidget {
  final VoiceMatch? match;
  final bool isOwner;
  final VoidCallback onTap;
  const GyroVoiceChip({
    super.key,
    required this.match,
    required this.isOwner,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final m = match;
    String label;
    Color color;
    IconData icon;
    if (m == null) {
      label = 'Suara: belum dicek';
      color = GyroColors.textMuted;
      icon = Icons.graphic_eq_rounded;
    } else if (m.person == null || !m.isConfident) {
      // Belum yakin: jangan sebut suaranya mirip siapa.
      label = 'Suara tidak dikenali';
      color = GyroColors.warning;
      icon = Icons.help_outline_rounded;
    } else {
      label = '${m.person!.call} • ${m.percent}%';
      color = isOwner ? GyroColors.success : const Color(0xFFB3261E);
      icon = isOwner ? Icons.verified_user_rounded : Icons.gpp_maybe_rounded;
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: GyroColors.outlineShadow,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16, color: color),
            const SizedBox(width: 6),
            Text(
              label,
              style: const TextStyle(
                fontFamily: GyroColors.font,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: GyroColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Ikon baris kartu (memakai aset ikon ITLG, cadangan ikon Material).
class GyroRowIcon extends StatelessWidget {
  final String name;
  const GyroRowIcon(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: const Color(0xFFEEF0F3),
        borderRadius: BorderRadius.circular(10),
      ),
      alignment: Alignment.center,
      child: Image.asset(
        'assets/icons/ic_$name.png',
        width: 18,
        height: 18,
        color: GyroColors.secondary,
        errorBuilder: (_, __, ___) =>
            const Icon(Icons.circle, size: 8, color: GyroColors.secondary),
      ),
    );
  }
}

/// Kartu info dan tombol aksi di bawah gelembung jawaban Gyro.
class GyroReplyExtras extends StatelessWidget {
  final GyroReply reply;
  final double maxWidth;

  /// true bila konfirmasi masih berlaku (pesan terakhir & belum dijawab).
  final bool pendingActive;
  final VoidCallback? onNavigate;
  final VoidCallback? onConfirm;
  final VoidCallback? onCancel;

  /// true bila pilihan klarifikasi masih bisa ditekan.
  final bool choicesActive;
  final ValueChanged<GyroChoice>? onChoose;

  const GyroReplyExtras({
    super.key,
    required this.reply,
    required this.maxWidth,
    required this.pendingActive,
    this.onNavigate,
    this.onConfirm,
    this.onCancel,
    this.choicesActive = false,
    this.onChoose,
  });

  static const TextStyle _title = TextStyle(
    fontFamily: GyroColors.font,
    fontSize: 13,
    fontWeight: FontWeight.w700,
    color: GyroColors.text,
  );
  static const TextStyle _rowTitle = TextStyle(
    fontFamily: GyroColors.font,
    fontSize: 13,
    fontWeight: FontWeight.w600,
    height: 1.25,
    color: GyroColors.text,
  );
  static const TextStyle _rowSub = TextStyle(
    fontFamily: GyroColors.font,
    fontSize: 12,
    height: 1.25,
    color: GyroColors.textMuted,
  );

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[];
    for (final card in reply.cards) {
      children.add(
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GyroColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(card.title, style: _title),
              const SizedBox(height: 6),
              for (final r in card.rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      GyroRowIcon(r.icon),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              r.title,
                              style: _rowTitle,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (r.subtitle != null && r.subtitle!.isNotEmpty)
                              Text(
                                r.subtitle!,
                                style: _rowSub,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      if (r.trailing != null && r.trailing!.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: maxWidth * 0.34,
                          ),
                          child: Text(
                            r.trailing!,
                            textAlign: TextAlign.right,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: _rowSub.copyWith(
                              fontWeight: FontWeight.w600,
                              color: GyroColors.secondary,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }

    final trace = reply.trace;
    if (trace != null && trace.kind != 'buka' && trace.changes.isNotEmpty) {
      children.add(GyroTraceCard(trace: trace, maxWidth: maxWidth));
    }

    if (reply.choices.isNotEmpty && choicesActive && onChoose != null) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in reply.choices)
                _Btn(
                  label: c.label,
                  filled: false,
                  onTap: () => onChoose!(c),
                  icon: Icons.touch_app_rounded,
                ),
            ],
          ),
        ),
      );
    }

    final buttons = <Widget>[];
    final p = reply.pending;
    if (p != null && pendingActive) {
      buttons.add(_Btn(label: p.confirmLabel, filled: true, onTap: onConfirm));
      buttons.add(_Btn(label: 'Batal', filled: false, onTap: onCancel));
    }
    if (reply.navigate != null &&
        reply.navigateLabel != null &&
        onNavigate != null) {
      buttons.add(
        _Btn(
          label: reply.navigateLabel!,
          filled: p == null,
          onTap: onNavigate,
          icon: Icons.open_in_new_rounded,
        ),
      );
    }
    if (p != null && pendingActive) {
      children.insert(
        0,
        Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFFBF1DC),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(
                Icons.shield_outlined,
                size: 18,
                color: Color(0xFF9B712E),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${p.title}\n${p.detail}',
                  style: _rowSub.copyWith(color: const Color(0xFF6B4E1E)),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (buttons.isNotEmpty) {
      children.add(
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(spacing: 8, runSpacing: 8, children: buttons),
        ),
      );
    }
    if (children.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  final String label;
  final bool filled;
  final VoidCallback? onTap;
  final IconData? icon;
  const _Btn({
    required this.label,
    required this.filled,
    required this.onTap,
    this.icon,
  });

  @override
  Widget build(BuildContext context) {
    final fg = filled ? Colors.white : GyroColors.primary;
    return Material(
      color: filled ? GyroColors.primary : Colors.white,
      shape: StadiumBorder(
        side: BorderSide(
          color: filled ? GyroColors.primary : GyroColors.border,
        ),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: fg),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontFamily: GyroColors.font,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: fg,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Ringkasan "yang diubah/diisi Gyro" di dalam chat (sebelum → sesudah).
class GyroTraceCard extends StatelessWidget {
  final GyroTrace trace;
  final double maxWidth;
  const GyroTraceCard({super.key, required this.trace, required this.maxWidth});

  static const _gold = Color(0xFFB98A2E);

  @override
  Widget build(BuildContext context) {
    final label = trace.kind == 'ubah' ? 'DIUBAH GYRO' : 'DIISI GYRO';
    return Container(
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBF2),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFEBD3A0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                decoration: BoxDecoration(
                  color: _gold,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 9.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  trace.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: GyroColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          for (final c in trace.changes.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: maxWidth * 0.3,
                    child: Text(
                      c.label,
                      style: const TextStyle(
                        fontFamily: GyroColors.font,
                        fontSize: 11.5,
                        color: GyroColors.textMuted,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        children: [
                          if (c.before != null && c.before!.isNotEmpty) ...[
                            TextSpan(
                              text: c.before,
                              style: const TextStyle(
                                decoration: TextDecoration.lineThrough,
                                color: GyroColors.textMuted,
                              ),
                            ),
                            const TextSpan(
                              text: '  →  ',
                              style: TextStyle(color: _gold),
                            ),
                          ],
                          TextSpan(
                            text: c.after,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2E7D4F),
                            ),
                          ),
                        ],
                      ),
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: GyroColors.font,
                        fontSize: 12,
                        height: 1.3,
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
