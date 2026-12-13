import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import 'praktikan_ui.dart';

/// Alasan pengumpulan pengerjaan soal (Kuis / UTS / UAS Pilihan Ganda).
enum AttemptSubmitReason {
  manual,
  timeUp,
  violationLimit;

  bool get isAuto => this != AttemptSubmitReason.manual;
}

class _AttemptLifecycleObserver with WidgetsBindingObserver {
  final ValueChanged<AppLifecycleState> onStateChanged;
  _AttemptLifecycleObserver(this.onStateChanged);

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    onStateChanged(state);
  }
}

/// Pengerjaan kuis/ujian soal bertimer dengan pengamanan anti-keluar aplikasi.
///
/// Waktu mulai, jawaban, dan jumlah pelanggaran disimpan di perangkat sehingga
/// waktu tetap berjalan dan hitungan pelanggaran tidak hilang walau aplikasi
/// ditutup. Saat waktu habis atau pelanggaran keluar aplikasi mencapai
/// [maxViolations] (bawaan 3x), jawaban langsung diselesaikan dan dikumpulkan.
mixin TimedAttempt<T extends StatefulWidget> on State<T> {
  final Map<int, int> answers = {};
  int index = 0;
  int secondsLeft = 0;
  bool submitting = false;

  /// Jumlah pelanggaran keluar aplikasi/halaman yang sudah tercatat.
  int violationCount = 0;

  /// Alasan pengumpulan terakhir (manual, waktu habis, atau batas pelanggaran).
  AttemptSubmitReason lastSubmitReason = AttemptSubmitReason.manual;

  bool get autoSubmittedByViolation =>
      lastSubmitReason == AttemptSubmitReason.violationLimit;

  /// `false` sampai pengerjaan yang tersimpan selesai dibaca.
  bool attemptLoaded = false;
  DateTime? _startedAt;
  Timer? _ticker;
  Timer? _inactiveGraceTimer;
  _AttemptLifecycleObserver? _lifecycleObserver;

  bool _leftAppInCycle = false;
  bool _pendingViolationNotice = false;
  bool _showingViolationDialog = false;

  bool get attemptStarted => _startedAt != null;
  bool get timeUp => attemptStarted && secondsLeft == 0;
  bool get isViolationLocked => violationCount >= maxViolations;
  int get remainingChances =>
      (maxViolations - violationCount).clamp(0, maxViolations);

  /// Batas maksimal pelanggaran keluar aplikasi sebelum dikumpulkan otomatis.
  int get maxViolations => 3;

  /// Jeda toleransi untuk status `inactive` (mis. notifikasi singkat) sebelum
  /// dianggap keluar layar / split-screen.
  Duration get inactiveGraceDuration => const Duration(seconds: 2);

  /// Pembeda pengerjaan, misalnya `kuis:pemob:4`.
  String get attemptRef;

  /// Contoh: "Kuis", "UTS", "UAS".
  String get attemptLabel;
  int get durationSeconds;

  /// Batas akhir selain durasi (jam tutup ujian).
  DateTime? get closesAt => null;

  /// Kirim ke server; melempar [StateError] bila gagal.
  Future<void> sendAttempt(int elapsedSeconds);

  /// Dipanggil setelah jawaban tersimpan.
  void onAttemptSent({required bool auto});

  late final String _key =
      'pengerjaan.${AuthController.instance.userIdentifier}.$attemptRef';

  void _ensureLifecycleObserver() {
    if (_lifecycleObserver != null) return;
    _lifecycleObserver = _AttemptLifecycleObserver(_onAppLifecycleChanged);
    WidgetsBinding.instance.addObserver(_lifecycleObserver!);
  }

  void _onAppLifecycleChanged(AppLifecycleState state) {
    if (!mounted || !attemptStarted || submitting) return;

    switch (state) {
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        _inactiveGraceTimer?.cancel();
        _inactiveGraceTimer = null;
        if (!_leftAppInCycle) {
          _recordLeaveViolation();
        }
      case AppLifecycleState.inactive:
        if (!_leftAppInCycle && _inactiveGraceTimer == null) {
          _inactiveGraceTimer = Timer(inactiveGraceDuration, () {
            _inactiveGraceTimer = null;
            if (!mounted || !attemptStarted || submitting || _leftAppInCycle) {
              return;
            }
            _recordLeaveViolation();
          });
        }
      case AppLifecycleState.resumed:
        _inactiveGraceTimer?.cancel();
        _inactiveGraceTimer = null;
        if (_leftAppInCycle || _pendingViolationNotice) {
          _leftAppInCycle = false;
          _scheduleViolationHandling();
        }
      case AppLifecycleState.detached:
        _inactiveGraceTimer?.cancel();
        _inactiveGraceTimer = null;
    }
  }

  void _recordLeaveViolation() {
    _leftAppInCycle = true;
    if (violationCount < maxViolations) {
      violationCount++;
    }
    _pendingViolationNotice = true;
    if (violationCount >= maxViolations) {
      _ticker?.cancel();
    }
    if (mounted) setState(() {});
    _save();
  }

  void _scheduleViolationHandling() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _handleReturnAfterViolation();
    });
  }

  Future<void> _handleReturnAfterViolation() async {
    if (!mounted || !attemptStarted || submitting) return;
    if (violationCount >= maxViolations) {
      _pendingViolationNotice = false;
      await submitAttempt(reason: AttemptSubmitReason.violationLimit);
      return;
    }
    if (!_pendingViolationNotice || violationCount <= 0) return;
    if (_showingViolationDialog) return;

    _pendingViolationNotice = false;
    await _save();
    if (!mounted || !attemptStarted || submitting) return;

    _showingViolationDialog = true;
    try {
      await showAttemptViolationWarningDialog(
        context,
        attemptLabel: attemptLabel,
        violationCount: violationCount,
        maxViolations: maxViolations,
      );
    } finally {
      _showingViolationDialog = false;
    }
  }

  /// Lanjutkan pengerjaan yang belum dikirim, bila ada.
  Future<void> resumeAttempt() async {
    _ensureLifecycleObserver();
    Map<String, dynamic>? saved;
    try {
      final raw = (await SharedPreferences.getInstance()).getString(_key);
      if (raw != null) saved = jsonDecode(raw) as Map<String, dynamic>;
    } catch (e) {
      debugPrint('[TimedAttempt] Gagal membaca $attemptRef: $e');
    }
    if (!mounted) return;
    setState(() => attemptLoaded = true);
    if (saved == null) return;
    answers.addAll({
      for (final e in (saved['answers'] as Map).entries)
        int.parse(e.key.toString()): (e.value as num).toInt(),
    });
    violationCount =
        ((saved['violations'] as num?)?.toInt() ?? 0).clamp(0, maxViolations);
    _pendingViolationNotice = (saved['pendingNotice'] as bool?) ?? false;
    _run(DateTime.fromMillisecondsSinceEpoch(saved['started'] as int));

    if (violationCount >= maxViolations) {
      _ticker?.cancel();
      _scheduleViolationHandling();
    } else if (_pendingViolationNotice && !timeUp) {
      _scheduleViolationHandling();
    }
  }

  Future<void> startAttempt() async {
    _ensureLifecycleObserver();
    violationCount = 0;
    _leftAppInCycle = false;
    _pendingViolationNotice = false;
    _run(DateTime.now());
    await _save();
  }

  /// Layar HP yang mati sendiri saat membaca soal tidak boleh dianggap keluar
  /// aplikasi, jadi layar dijaga tetap menyala selama pengerjaan.
  Future<void> _keepScreenOn(bool on) async {
    try {
      await const MethodChannel(
        'com.example.itlg_mobile/config',
      ).invokeMethod<void>('keepScreenOn', on);
    } on MissingPluginException {
      // Platform tanpa dukungan: pengaturan layar HP yang berlaku.
    } on PlatformException catch (e) {
      debugPrint('[TimedAttempt] keepScreenOn: $e');
    }
  }

  void _run(DateTime startedAt) {
    _startedAt = startedAt;
    _keepScreenOn(true);
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    _tick();
  }

  void _tick() {
    if (!mounted || submitting || _startedAt == null) return;
    var end = _startedAt!.add(Duration(seconds: durationSeconds));
    final close = closesAt;
    if (close != null && close.isBefore(end)) end = close;
    final left = end.difference(DateTime.now()).inSeconds;
    setState(() => secondsLeft = left < 0 ? 0 : left);
    if (violationCount >= maxViolations) {
      _ticker?.cancel();
      return;
    }
    if (left <= 0) {
      _ticker?.cancel();
      submitAttempt(reason: AttemptSubmitReason.timeUp);
    }
  }

  void pickAnswer(int option) {
    if (timeUp || submitting || isViolationLocked) return;
    setState(() => answers[index] = option);
    _save();
  }

  void goToQuestion(int i) {
    if (isViolationLocked || submitting) return;
    setState(() => index = i);
  }

  Future<void> _save() async {
    if (_startedAt == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _key,
        jsonEncode({
          'started': _startedAt!.millisecondsSinceEpoch,
          'answers': {for (final e in answers.entries) '${e.key}': e.value},
          'violations': violationCount,
          'pendingNotice': _pendingViolationNotice,
        }),
      );
    } catch (e) {
      debugPrint('[TimedAttempt] Gagal menyimpan $attemptRef: $e');
    }
  }

  /// Tombol "Selesai": tanya dulu, kecuali waktu habis atau terkunci pelanggaran.
  Future<void> finishAttempt(int total) async {
    if (submitting) return;
    if (isViolationLocked) {
      return submitAttempt(reason: AttemptSubmitReason.violationLimit);
    }
    if (timeUp) return submitAttempt(reason: AttemptSubmitReason.timeUp);
    final kosong = [
      for (var n = 0; n < total; n++)
        if (!answers.containsKey(n)) n + 1,
    ];
    final ok = await labShowConfirmDialog(
      context,
      icon: 'triangle_alert',
      title: 'Kumpulkan $attemptLabel Sekarang?',
      message: kosong.isEmpty
          ? 'Anda telah menjawab semua $total soal. Yakin ingin mengakhiri dan mengumpulkan $attemptLabel?'
          : 'Anda telah menjawab ${answers.length} dari $total soal. Soal nomor ${kosong.join(', ')} belum dijawab. Yakin ingin mengakhiri dan mengumpulkan $attemptLabel?',
      cancelLabel: 'Periksa Kembali',
      confirmLabel: 'Ya, Kumpulkan',
    );
    if (ok && mounted) {
      await submitAttempt(reason: AttemptSubmitReason.manual);
    }
  }

  Future<void> submitAttempt({required AttemptSubmitReason reason}) async {
    if (submitting || _startedAt == null) return;
    if (reason.isAuto) {
      // Tutup dialog yang masih terbuka di atas halaman ini.
      final route = ModalRoute.of(context);
      if (route != null && !route.isCurrent) {
        Navigator.of(context).popUntil((r) => r == route);
      }
    }
    final finalViolations = violationCount;
    final byViolation = reason == AttemptSubmitReason.violationLimit;
    lastSubmitReason = reason;
    setState(() => submitting = true);
    try {
      await sendAttempt(
        DateTime.now()
            .difference(_startedAt!)
            .inSeconds
            .clamp(1, durationSeconds),
      );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => submitting = false);
        labToast(context, e.message, error: true);
      }
      return;
    }
    _ticker?.cancel();
    _keepScreenOn(false);
    _inactiveGraceTimer?.cancel();
    _inactiveGraceTimer = null;
    try {
      await (await SharedPreferences.getInstance()).remove(_key);
    } catch (e) {
      debugPrint('[TimedAttempt] Gagal menghapus $attemptRef: $e');
    }
    if (!mounted) {
      _startedAt = null;
      submitting = false;
      return;
    }

    if (byViolation) {
      await showAttemptAutoSubmittedDialog(
        context,
        attemptLabel: attemptLabel,
        violationCount: finalViolations,
        maxViolations: maxViolations,
      );
      if (!mounted) {
        _startedAt = null;
        submitting = false;
        return;
      }
    }

    _startedAt = null;
    _leftAppInCycle = false;
    _pendingViolationNotice = false;
    setState(() => submitting = false);
    onAttemptSent(auto: reason.isAuto);
  }

  /// Konfirmasi keluar dari halaman soal lewat tombol Kembali atau logo ITLG.
  /// Jika tetap keluar, dicatat sebagai 1 pelanggaran; pada pelanggaran ke-3
  /// pengerjaan langsung diselesaikan dan dikumpulkan otomatis.
  Future<bool> confirmLeave() async {
    if (!attemptStarted || submitting) return true;
    if (timeUp || isViolationLocked) {
      // Tinggal dikirim. Bila gagal (mis. tanpa internet) boleh keluar; jawaban
      // tersimpan dan dikirim lagi saat halaman ini dibuka kembali.
      await submitAttempt(
        reason: isViolationLocked
            ? AttemptSubmitReason.violationLimit
            : AttemptSubmitReason.timeUp,
      );
      return mounted && attemptStarted;
    }
    final nextCount = violationCount + 1;
    final willAutoSubmit = nextCount >= maxViolations;
    final ok = await labShowConfirmDialog(
      context,
      icon: 'triangle_alert',
      title: 'Keluar dari $attemptLabel?',
      message: willAutoSubmit
          ? 'Ini pelanggaran ke-$maxViolations. Jika keluar, $attemptLabel langsung dikumpulkan.'
          : 'Keluar dicatat sebagai pelanggaran ($nextCount/$maxViolations). Pelanggaran ke-$maxViolations, $attemptLabel langsung dikumpulkan.',
      cancelLabel: 'Lanjutkan',
      confirmLabel: willAutoSubmit ? 'Selesaikan' : 'Tetap Keluar',
    );
    if (!ok || !mounted) return false;

    violationCount = nextCount.clamp(0, maxViolations);
    if (violationCount >= maxViolations) {
      _ticker?.cancel();
      await _save();
      if (mounted) {
        await submitAttempt(reason: AttemptSubmitReason.violationLimit);
      }
      return false;
    }

    _pendingViolationNotice = true;
    await _save();
    return true;
  }

  /// Minta konfirmasi saat tombol kembali ditekan di tengah pengerjaan.
  Widget attemptScope(Widget child) => PopScope(
    canPop: !attemptStarted,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop || submitting) return;
      if (await confirmLeave() && mounted) Navigator.of(context).pop();
    },
    child: child,
  );

  @override
  void dispose() {
    _ticker?.cancel();
    if (attemptStarted) _keepScreenOn(false);
    _inactiveGraceTimer?.cancel();
    if (_lifecycleObserver != null) {
      WidgetsBinding.instance.removeObserver(_lifecycleObserver!);
      _lifecycleObserver = null;
    }
    super.dispose();
  }
}

/// Banner pengamanan anti-keluar aplikasi untuk halaman Intro Kuis/UTS/UAS.
class AttemptGuardIntroNotice extends StatelessWidget {
  final int maxViolations;
  const AttemptGuardIntroNotice({super.key, this.maxViolations = 3});

  @override
  Widget build(BuildContext context) {
    return PrakNotice.warn(
      icon: 'shield_check_outline',
      text:
          'Pengamanan Aktif: jangan keluar dari aplikasi. Keluar ${maxViolations}x, jawaban langsung dikumpulkan.',
    );
  }
}

/// Status bar pengamanan di dalam kartu header soal (seragam Kuis, UTS, UAS).
class AttemptGuardBanner extends StatelessWidget {
  final int violationCount;
  final int maxViolations;

  const AttemptGuardBanner({
    super.key,
    required this.violationCount,
    this.maxViolations = 3,
  });

  @override
  Widget build(BuildContext context) {
    final isLocked = violationCount >= maxViolations;
    final isDanger = violationCount >= maxViolations - 1 && violationCount > 0;
    final isWarn = violationCount > 0 && !isDanger;

    final Color bg;
    final Color fg;
    final Color iconColor;
    final Color dotActive;
    final String icon;
    final String text;
    final Border? border;

    if (isLocked) {
      bg = LabColors.tagRedBg;
      fg = ItlgColors.primary;
      iconColor = ItlgColors.primary;
      dotActive = ItlgColors.primary;
      icon = 'lock_on';
      text = 'Batas $maxViolations/$maxViolations tercapai • Mengumpulkan otomatis…';
      border = Border.all(
        color: ItlgColors.primary.withValues(alpha: 0.3),
        width: 1,
      );
    } else if (isDanger) {
      bg = LabColors.tagRedBg;
      fg = ItlgColors.primary;
      iconColor = ItlgColors.primary;
      dotActive = ItlgColors.primary;
      icon = 'triangle_alert';
      text = 'Peringatan Terakhir • Keluar 1x lagi otomatis dikumpulkan';
      border = Border.all(
        color: ItlgColors.primary.withValues(alpha: 0.3),
        width: 1,
      );
    } else if (isWarn) {
      bg = LabColors.warnBg;
      fg = LabColors.warnText;
      iconColor = LabColors.warnText;
      dotActive = LabColors.warnText;
      icon = 'triangle_alert';
      final sisa = (maxViolations - violationCount).clamp(0, maxViolations);
      text = 'Terdeteksi keluar aplikasi • Sisa $sisa kesempatan';
      border = null;
    } else {
      bg = PrakNeu.recessed;
      fg = ItlgColors.textMuted;
      iconColor = LabColors.green;
      dotActive = ItlgColors.primary;
      icon = 'shield_check_outline';
      text = 'Pengamanan Aktif • Jangan keluar aplikasi';
      border = Border.all(color: PrakNeu.innerBorder, width: 1);
    }

    return Container(
      key: const Key('attempt_guard_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: border,
      ),
      child: Row(
        children: [
          LabIcon(icon, size: 15, color: iconColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: labText(11, w: kSemiBold, c: fg),
            ),
          ),
          const SizedBox(width: 8),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < maxViolations; i++) ...[
                if (i > 0) const SizedBox(width: 4),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < violationCount ? dotActive : LabColors.divider,
                  ),
                ),
              ],
              const SizedBox(width: 6),
              Text(
                '$violationCount/$maxViolations',
                key: const Key('attempt_guard_counter'),
                style: labText(11, w: kBold, c: fg),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Notice pelanggaran di halaman hasil Kuis / UTS / UAS Pilihan Ganda.
class AttemptViolationResultNotice extends StatelessWidget {
  final String attemptLabel;
  final int violationCount;
  final bool autoSubmittedByViolation;
  final int maxViolations;

  const AttemptViolationResultNotice({
    super.key,
    required this.attemptLabel,
    required this.violationCount,
    required this.autoSubmittedByViolation,
    this.maxViolations = 3,
  });

  @override
  Widget build(BuildContext context) {
    if (violationCount <= 0 && !autoSubmittedByViolation) {
      return const SizedBox.shrink();
    }
    if (autoSubmittedByViolation) {
      final count = violationCount > 0 ? violationCount : maxViolations;
      return PrakNotice.danger(
        icon: 'lock_on',
        text:
            '$attemptLabel dihentikan dan dikumpulkan otomatis karena ${count}x keluar aplikasi.',
      );
    }
    return PrakNotice.warn(
      icon: 'triangle_alert',
      text:
          'Tercatat ${violationCount}x peringatan keluar aplikasi selama '
          'pengerjaan $attemptLabel ini.',
    );
  }
}

/// Dialog peringatan pengamanan saat praktikan keluar aplikasi (pelanggaran 1..max-1).
Future<void> showAttemptViolationWarningDialog(
  BuildContext context, {
  required String attemptLabel,
  required int violationCount,
  int maxViolations = 3,
}) {
  final remaining = (maxViolations - violationCount).clamp(0, maxViolations);
  final isLastWarning = remaining <= 1;

  return _showAttemptGuardDialog(
    context,
    dialogKey: const Key('attempt_violation_warning_dialog'),
    icon: 'triangle_alert',
    badge: isLastWarning
        ? LabChip.danger(
            'Peringatan Terakhir • $violationCount/$maxViolations',
          )
        : LabChip.warn('Peringatan $violationCount dari $maxViolations'),
    violationCount: violationCount,
    maxViolations: maxViolations,
    slotColor: isLastWarning ? ItlgColors.primary : LabColors.warnText,
    title: 'Terdeteksi Keluar Aplikasi',
    message: isLastWarning
        ? 'Keluar 1x lagi, $attemptLabel langsung dikumpulkan.'
        : 'Anda keluar dari halaman $attemptLabel. Sisa $remaining kesempatan sebelum dikumpulkan otomatis.',
    buttonLabel: 'Saya Mengerti, Lanjutkan',
    buttonKey: const Key('attempt_violation_continue_btn'),
  );
}

/// Dialog pemberitahuan saat batas pelanggaran tercapai dan jawaban dikumpulkan otomatis.
Future<void> showAttemptAutoSubmittedDialog(
  BuildContext context, {
  required String attemptLabel,
  required int violationCount,
  int maxViolations = 3,
}) {
  final count = violationCount > 0 ? violationCount : maxViolations;
  return _showAttemptGuardDialog(
    context,
    dialogKey: const Key('attempt_auto_submitted_dialog'),
    icon: 'lock_on',
    badge: LabChip.danger('Pelanggaran $count/$maxViolations • Otomatis'),
    violationCount: count,
    maxViolations: maxViolations,
    slotColor: ItlgColors.primary,
    title: '$attemptLabel Dihentikan & Dikumpulkan',
    message:
        'Anda ${count}x keluar aplikasi. Jawaban terakhir sudah dikumpulkan.',
    buttonLabel: 'Lihat Hasil',
    buttonKey: const Key('attempt_auto_submitted_ok_btn'),
  );
}

Future<void> _showAttemptGuardDialog(
  BuildContext context, {
  required Key dialogKey,
  required String icon,
  required Widget badge,
  required int violationCount,
  required int maxViolations,
  required Color slotColor,
  required String title,
  required String message,
  required String buttonLabel,
  required Key buttonKey,
}) {
  return showGeneralDialog<void>(
    context: context,
    barrierDismissible: false,
    barrierLabel: title,
    barrierColor: const Color(0x660A0B0C),
    transitionDuration: const Duration(milliseconds: 220),
    pageBuilder: (dialogCtx, _, __) => PopScope(
      canPop: false,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 370),
            child: Material(
              color: Colors.transparent,
              child: Container(
                key: dialogKey,
                padding: const EdgeInsets.fromLTRB(16, 22, 17, 22),
                decoration: BoxDecoration(
                  color: ItlgColors.surfaceDark,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: ItlgShadows.outline,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    SizedBox(
                      width: 79.5,
                      height: 79.5,
                      child: InnerShadowBox(
                        width: 79.5,
                        height: 79.5,
                        radius: 19.875,
                        color: ItlgColors.field,
                        shadows: ItlgShadows.innerLarge,
                        child: Center(
                          child: LabIcon(
                            icon,
                            size: 44,
                            color: ItlgColors.primary,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    badge,
                    const SizedBox(height: 10),
                    // 3 indikator langkah pelanggaran
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 24),
                      child: Row(
                        children: [
                          for (var i = 0; i < maxViolations; i++) ...[
                            if (i > 0) const SizedBox(width: 6),
                            Expanded(
                              child: Container(
                                height: 6,
                                decoration: BoxDecoration(
                                  color: i < violationCount
                                      ? slotColor
                                      : LabColors.divider,
                                  borderRadius: BorderRadius.circular(3),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: labText(20, w: kBold, c: ItlgColors.text),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: labText(13, c: ItlgColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    GestureDetector(
                      key: buttonKey,
                      behavior: HitTestBehavior.opaque,
                      onTap: () => Navigator.of(dialogCtx).pop(),
                      child: Container(
                        width: double.infinity,
                        height: 50,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: ItlgColors.primary,
                          borderRadius: BorderRadius.circular(12),
                          boxShadow: ItlgShadows.outline,
                        ),
                        child: Text(
                          buttonLabel,
                          style: labText(
                            15,
                            w: kBold,
                            c: ItlgColors.surfaceWhite,
                          ),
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
    transitionBuilder: (_, anim, __, child) => FadeTransition(
      opacity: CurvedAnimation(parent: anim, curve: Curves.easeOut),
      child: child,
    ),
  );
}
