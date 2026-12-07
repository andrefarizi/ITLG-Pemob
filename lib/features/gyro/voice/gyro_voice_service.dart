// Layanan suara Gyro di HP: rekam mic, kenali siapa yang bicara, latih suara.
//
// Semua proses berjalan di HP (offline). Sidik suara hasil latihan disimpan
// lokal di SharedPreferences dan tidak dikirim ke server.
import 'dart:async';
import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart';
import 'package:record/record.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../agent/gyro_assets.dart';
import 'gyro_voiceprints.dart';

/// Hasil satu rekaman ucapan.
class GyroVoiceCapture {
  final Int16List pcm;
  final double voicedSeconds;
  const GyroVoiceCapture(this.pcm, this.voicedSeconds);
}

class GyroVoiceIdResult {
  final VoiceMatch match;
  final Float32List embedding;
  const GyroVoiceIdResult(this.match, this.embedding);
}

class GyroVoiceService {
  GyroVoiceService._();
  static final GyroVoiceService instance = GyroVoiceService._();

  static const int sampleRate = 16000;
  static const String _prefsKey = 'gyro_voiceprints_local_v1';

  AudioRecorder? _recorder;
  StreamSubscription<Uint8List>? _sub;
  Completer<GyroVoiceCapture?>? _capture;
  bool _localLoaded = false;

  /// Hasil pengenalan terakhir di sesi ini.
  VoiceMatch? lastMatch;
  DateTime? lastMatchAt;

  bool get isRecording => _capture != null && !_capture!.isCompleted;

  /// Identitas suara masih berlaku (10 menit sejak terakhir dikenali).
  bool get hasFreshIdentity =>
      lastMatch != null &&
      lastMatchAt != null &&
      DateTime.now().difference(lastMatchAt!) < const Duration(minutes: 10);

  void forgetSession() {
    lastMatch = null;
    lastMatchAt = null;
  }

  Future<bool> hasPermission() async {
    _recorder ??= AudioRecorder();
    return _recorder!.hasPermission();
  }

  /// Rekam satu ucapan. Berhenti otomatis setelah suara efektif ≥ [minVoiced]
  /// detik lalu hening [trailingSilence], atau setelah [maxDuration].
  /// Mengembalikan null bila tidak ada suara / izin mic ditolak.
  Future<GyroVoiceCapture?> captureUtterance({
    required void Function(double level) onLevel,
    Duration maxDuration = const Duration(milliseconds: 5500),
    double minVoiced = 2.2,
    Duration trailingSilence = const Duration(milliseconds: 750),
    Duration noSpeechTimeout = const Duration(seconds: 5),
  }) async {
    await cancel();
    _recorder ??= AudioRecorder();
    final rec = _recorder!;
    if (!await rec.hasPermission()) return null;

    final completer = Completer<GyroVoiceCapture?>();
    _capture = completer;
    final builder = BytesBuilder(copy: false);
    int? carry; // byte sisa bila potongan berukuran ganjil
    final started = DateTime.now();
    var voicedMs = 0.0;
    var silenceMs = 0.0;
    var noiseFloorDb = -55.0;
    var calibrated = 0.0;
    var heardSpeech = false;

    Future<void> finish(bool keep) async {
      if (completer.isCompleted) return;
      await _sub?.cancel();
      _sub = null;
      try {
        await rec.stop();
      } catch (_) {}
      onLevel(0);
      if (!keep || !heardSpeech) {
        completer.complete(null);
        return;
      }
      final bytes = builder.takeBytes();
      final pcm = Int16List(bytes.length ~/ 2);
      final bd = ByteData.sublistView(bytes);
      for (var i = 0; i < pcm.length; i++) {
        pcm[i] = bd.getInt16(i * 2, Endian.little);
      }
      completer.complete(GyroVoiceCapture(pcm, voicedMs / 1000));
    }

    try {
      final stream = await rec.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: sampleRate,
          numChannels: 1,
        ),
      );
      _sub = stream.listen(
        (chunk) {
          var data = chunk;
          if (carry != null) {
            data = Uint8List(chunk.length + 1)
              ..[0] = carry!
              ..setRange(1, chunk.length + 1, chunk);
            carry = null;
          }
          if (data.length.isOdd) {
            carry = data.last;
            data = Uint8List.sublistView(data, 0, data.length - 1);
          }
          if (data.isEmpty) return;
          builder.add(Uint8List.fromList(data));
          // energi potongan ini
          final bd = ByteData.sublistView(data);
          final n = data.length ~/ 2;
          var sum = 0.0;
          for (var i = 0; i < n; i++) {
            final v = bd.getInt16(i * 2, Endian.little) / 32768.0;
            sum += v * v;
          }
          final rms = math.sqrt(sum / math.max(1, n));
          final db = 20 * math.log(rms + 1e-9) / math.ln10;
          final ms = n * 1000 / sampleRate;
          // kalibrasi lantai bising 300 ms pertama
          if (calibrated < 300) {
            noiseFloorDb = calibrated == 0 ? db : math.min(noiseFloorDb, db);
            calibrated += ms;
          }
          final speech = db > math.max(noiseFloorDb + 10, -50);
          if (speech) {
            heardSpeech = true;
            voicedMs += ms;
            silenceMs = 0;
          } else {
            silenceMs += ms;
          }
          onLevel(((db + 50) / 38).clamp(0.0, 1.0));
          final elapsed = DateTime.now().difference(started);
          if (heardSpeech &&
              voicedMs >= minVoiced * 1000 &&
              silenceMs >= trailingSilence.inMilliseconds) {
            finish(true);
          } else if (elapsed >= maxDuration) {
            finish(true);
          } else if (!heardSpeech && elapsed >= noSpeechTimeout) {
            finish(false);
          }
        },
        onError: (Object e) {
          debugPrint('[GyroVoice] stream error: $e');
          finish(true);
        },
      );
    } catch (e) {
      debugPrint('[GyroVoice] gagal merekam: $e');
      if (!completer.isCompleted) completer.complete(null);
    }
    final result = await completer.future;
    _capture = null;
    return result;
  }

  /// Hentikan rekaman yang sedang berjalan (hasilnya dibuang).
  Future<void> cancel() async {
    final c = _capture;
    await _sub?.cancel();
    _sub = null;
    try {
      if (await (_recorder?.isRecording() ?? Future.value(false))) {
        await _recorder?.stop();
      }
    } catch (_) {}
    if (c != null && !c.isCompleted) c.complete(null);
    _capture = null;
  }

  /// Embedding suara (dihitung di isolate lain, ±0,5–2 dtk di HP).
  Future<Float32List?> embed(Int16List pcm) async {
    final model = await GyroAssets.instance.voiceModel();
    return Isolate.run(() => model.embedPcm(pcm, minSeconds: 1.0));
  }

  Future<GyroVoiceprintBook> book() async {
    final b = await GyroAssets.instance.voiceprints();
    if (!_localLoaded) {
      _localLoaded = true;
      try {
        final prefs = await SharedPreferences.getInstance();
        b.importLocal(prefs.getString(_prefsKey));
      } catch (e) {
        debugPrint('[GyroVoice] gagal memuat sidik suara lokal: $e');
      }
    }
    return b;
  }

  Future<void> _saveLocal(GyroVoiceprintBook b) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_prefsKey, b.exportLocal());
    } catch (e) {
      debugPrint('[GyroVoice] gagal menyimpan sidik suara lokal: $e');
    }
  }

  /// Kenali siapa pemilik suara pada rekaman ini.
  Future<GyroVoiceIdResult?> identify(Int16List pcm) async {
    final e = await embed(pcm);
    if (e == null) return null;
    final b = await book();
    final m = b.identify(e);
    lastMatch = m;
    lastMatchAt = DateTime.now();
    return GyroVoiceIdResult(m, e);
  }

  /// Adaptasi otomatis: suara pemilik akun yang dikenali dengan sangat yakin
  /// ditambahkan ke sidik suara lokal supaya makin akurat di mic HP ini.
  Future<void> maybeAdapt(
    GyroVoiceIdResult r, {
    required String? accountIdentifier,
  }) async {
    final b = await book();
    final p = r.match.person;
    if (p == null || !r.match.isConfident) return;
    if (r.match.score < b.adaptThreshold) return;
    if (!p.ownsAccount(accountIdentifier)) return;
    b.addLocal(p.id, r.embedding);
    await _saveLocal(b);
  }

  /// Tambahkan rekaman latihan untuk orang ini (Latih Suaraku).
  Future<void> addTraining(String personId, Float32List embedding) async {
    final b = await book();
    b.addLocal(personId, embedding);
    await _saveLocal(b);
  }

  Future<void> resetTraining(String personId) async {
    final b = await book();
    b.clearLocal(personId);
    await _saveLocal(b);
  }

  Future<void> dispose() async {
    await cancel();
    await _recorder?.dispose();
    _recorder = null;
  }
}
