// Suara Gyro langsung dari ElevenLabs untuk kalimat yang berisi data
// (nilai, jadwal, nama) yang tidak punya klip bawaan.
//
// Aplikasi tidak memegang kunci ElevenLabs: permintaan lewat Supabase Edge
// Function "gyro-tts" (supabase/functions/gyro-tts) yang menyimpan hasilnya,
// jadi kalimat yang sama tidak memakai credit lagi. Di HP, hasilnya juga
// disimpan di cache aplikasi.
//
// Bila fungsi belum di-deploy, kuota habis, belum login, atau offline,
// fetch() mengembalikan null dan Gyro kembali ke kalimat umum
// ("cek di layar ya"). Matikan sama sekali dengan
// --dart-define=GYRO_LIVE_VOICE=false.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/services/supabase_service.dart';

class GyroLiveVoice {
  GyroLiveVoice._();
  static final GyroLiveVoice instance = GyroLiveVoice._();

  static const bool enabled = bool.fromEnvironment(
    'GYRO_LIVE_VOICE',
    defaultValue: true,
  );

  /// Batas per jawaban supaya credit tidak bocor pada daftar panjang.
  static const int maxSentencesPerReply = 4;
  static const int maxCharsPerSentence = 300;
  static const int maxCharsPerReply = 480;

  /// Pengaman bila fungsi belum ada / kuota habis: berhenti mencoba sebentar.
  DateTime? _pauseUntil;
  final Map<String, Future<File?>> _inFlight = {};

  bool get available {
    if (!enabled || kIsWeb) return false;
    final until = _pauseUntil;
    if (until != null && DateTime.now().isBefore(until)) return false;
    final client = SupabaseService.instance.client;
    return client != null && client.auth.currentSession != null;
  }

  /// Nama file cache: FNV-1a 64-bit dari kalimat (cukup untuk cache lokal).
  /// Awalan versi (v2) sama dengan STYLE di Edge Function gyro-tts: dinaikkan
  /// saat gaya suara berubah supaya file lama tidak dipakai lagi.
  @visibleForTesting
  static String cacheName(String sentence) {
    var h = 0xcbf29ce484222325;
    for (final b in utf8.encode('v2|${sentence.trim()}')) {
      h ^= b;
      h *= 0x100000001b3; // bilangan bulat 64-bit, meluap dengan sendirinya
    }
    return '${h.toUnsigned(64).toRadixString(16).padLeft(16, '0')}.mp3';
  }

  Future<Directory> _dir() async {
    final d = Directory('${Directory.systemTemp.path}/gyro_live_voice');
    if (!await d.exists()) await d.create(recursive: true);
    return d;
  }

  /// File mp3 untuk [sentence], atau null bila tidak bisa (pakai kalimat umum).
  Future<File?> fetch(String sentence) {
    final text = sentence.trim();
    if (text.isEmpty || text.length > maxCharsPerSentence) {
      return Future.value(null);
    }
    // Catatan: callback whenComplete TIDAK boleh mengembalikan Future yang
    // sedang ditunggu (remove() mengembalikannya) — itu membuat Future
    // menunggu dirinya sendiri selamanya dan Gyro tertahan di "Menjawab".
    return _inFlight[text] ??= _fetch(text).whenComplete(() {
      _inFlight.remove(text);
    });
  }

  Future<File?> _fetch(String text) async {
    try {
      final file = File('${(await _dir()).path}/${cacheName(text)}');
      if (await file.exists() && await file.length() > 0) return file;
      if (!available) return null;
      final client = SupabaseService.instance.client!;
      final res = await client.functions
          .invoke('gyro-tts', body: {'text': text})
          .timeout(const Duration(seconds: 12));
      final data = res.data;
      if (data is Map && data['audio'] is String) {
        await file.writeAsBytes(base64Decode(data['audio'] as String));
        debugPrint(
          '[GyroLive] ${data['cached'] == true ? 'dari simpanan' : 'baru'}: $text',
        );
        return file;
      }
      debugPrint('[GyroLive] jawaban tidak dikenal: $data');
    } on FunctionException catch (e) {
      // 404 = fungsi belum di-deploy; 429/503 = kuota habis / kunci belum ada
      debugPrint('[GyroLive] fungsi gagal (${e.status}): ${e.details}');
      if (e.status == 404 || e.status == 429 || e.status == 503) {
        _pauseUntil = DateTime.now().add(const Duration(minutes: 10));
      }
    } on TimeoutException {
      debugPrint('[GyroLive] terlalu lama, pakai kalimat umum');
    } catch (e) {
      debugPrint('[GyroLive] gagal: $e');
    }
    return null;
  }
}
