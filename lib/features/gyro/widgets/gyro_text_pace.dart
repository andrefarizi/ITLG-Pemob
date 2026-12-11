import 'dart:math' as math;

/// Mengatur seberapa banyak teks jawaban yang sudah tampil supaya seirama
/// dengan suara Gyro (bukan selesai duluan).
class GyroTextPace {
  GyroTextPace(this.length);

  final int length;

  /// Kecepatan saat suara selesai/mati: sama dengan ketikan biasa.
  static const double _fastPerMs = 5 / 40;

  /// Kecepatan bicara kira-kira (±15 huruf/detik) bila suara belum mulai.
  static const double _speechPerMs = 15 / 1000;

  /// Bila suara belum juga mulai (mis. suara langsung lambat), teks tetap
  /// berjalan pelan setelah jeda ini supaya tidak terlihat macet.
  static const Duration _waitForVoice = Duration(milliseconds: 2500);

  double _shown = 0;
  int _goal = 0;
  double _perMs = 0;
  bool _started = false;
  bool _finished = false;
  Duration _waited = Duration.zero;

  /// Satu bagian suara mulai: buka teks sampai [to] selama [duration].
  void part(double from, double to, Duration? duration) {
    if (_finished) return;
    _started = true;
    _goal = math.max(_goal, (to.clamp(0.0, 1.0) * length).round());
    final remaining = _goal - _shown;
    if (remaining <= 0) return;
    final ms = duration?.inMilliseconds ?? 0;
    // selesai sedikit sebelum suaranya selesai (terasa lebih pas)
    _perMs = ms > 0 ? remaining / math.max(200, ms * 0.9) : _speechPerMs;
  }

  /// Suara selesai/berhenti/mati: tampilkan sisa teks dengan cepat.
  void finish() {
    _finished = true;
    _goal = length;
    _perMs = math.max(_perMs, _fastPerMs);
  }

  /// Jumlah huruf yang tampil setelah [step].
  int tick(Duration step) {
    if (!_started && !_finished) {
      _waited += step;
      if (_waited < _waitForVoice) return _shown.floor();
      _goal = length;
      _perMs = _speechPerMs;
    }
    final ms = step.inMicroseconds / 1000;
    _shown = math.min(_goal.toDouble(), _shown + _perMs * ms);
    return _shown.floor().clamp(0, length);
  }
}
