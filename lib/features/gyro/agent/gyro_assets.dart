// Memuat model Gyro dari assets sekali saja (dipakai bersama semua halaman).
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../brain/gyro_brain.dart';
import '../brain/gyro_intent_model.dart';
import '../voice/gyro_voice_engine.dart';
import '../voice/gyro_voiceprints.dart';

class GyroAssets {
  GyroAssets._();
  static final GyroAssets instance = GyroAssets._();

  static const String intentModelPath = 'assets/gyro/brain/intent_model.json';
  static const String voiceModelPath = 'assets/gyro/voice/voice_model.json';
  static const String voiceWeightsPath = 'assets/gyro/voice/ge2e_f16.bin';
  static const String voiceprintsPath = 'assets/gyro/voice/voiceprints.json';

  GyroBrain? _brain;
  GyroVoiceModel? _voiceModel;
  GyroVoiceprintBook? _book;
  Future<GyroBrain>? _brainFuture;
  Future<GyroVoiceModel>? _voiceFuture;
  Future<GyroVoiceprintBook>? _bookFuture;

  GyroBrain? get brainIfReady => _brain;
  GyroVoiceprintBook? get bookIfReady => _book;

  Future<GyroBrain> brain() {
    final ready = _brain;
    if (ready != null) return Future.value(ready);
    return _brainFuture ??= () async {
      final json = await rootBundle.loadString(intentModelPath);
      // parsing ±2 MB JSON di isolate lain supaya UI tidak tersendat
      final model = await _parseIntent(json);
      return _brain = GyroBrain(model);
    }();
  }

  Future<GyroVoiceModel> voiceModel() {
    final ready = _voiceModel;
    if (ready != null) return Future.value(ready);
    return _voiceFuture ??= () async {
      final meta = await rootBundle.loadString(voiceModelPath);
      final data = await rootBundle.load(voiceWeightsPath);
      final bytes = data.buffer.asUint8List(
        data.offsetInBytes,
        data.lengthInBytes,
      );
      final model = await _parseVoice(meta, bytes);
      return _voiceModel = model;
    }();
  }

  Future<GyroVoiceprintBook> voiceprints() {
    final ready = _book;
    if (ready != null) return Future.value(ready);
    return _bookFuture ??= () async {
      final json = await rootBundle.loadString(voiceprintsPath);
      return _book = GyroVoiceprintBook.fromAssetJson(json);
    }();
  }

  // Closure untuk Isolate.run harus dibuat di fungsi statis: closure di dalam
  // method objek ikut membawa `this` (berisi Future) yang tidak bisa dikirim
  // ke isolate lain → "object is unsendable" dan model gagal dimuat.
  static Future<GyroIntentModel> _parseIntent(String json) =>
      Isolate.run(() => GyroIntentModel.fromJson(json));

  static Future<GyroVoiceModel> _parseVoice(String meta, Uint8List bytes) =>
      Isolate.run(() => GyroVoiceModel.fromBytes(meta, bytes));

  /// Panaskan model di latar belakang (dipanggil saat halaman Gyro dibuka).
  void warmUp() {
    brain().then(
      (_) {},
      onError: (Object e) {
        _brainFuture = null;
        debugPrint('[Gyro] gagal memuat model intent: $e');
      },
    );
    voiceModel().then(
      (_) {},
      onError: (Object e) {
        _voiceFuture = null;
        debugPrint('[Gyro] gagal memuat model suara: $e');
      },
    );
    voiceprints().then(
      (_) {},
      onError: (Object e) {
        _bookFuture = null;
        debugPrint('[Gyro] gagal memuat sidik suara: $e');
      },
    );
  }
}
