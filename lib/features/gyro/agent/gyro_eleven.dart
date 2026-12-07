// Suara Gyro dari rekaman ElevenLabs (suara "Omar J – Very Young Storyteller")
// yang sudah dibuat sekali dan disimpan di assets/gyro/voice_lines/.
//
// Tidak ada pemanggilan API saat aplikasi dipakai: tidak butuh internet, tidak
// memakai kuota, dan tidak ada kunci di dalam APK. Klip dibuat ulang dengan:
//   python tool/gyro_voice_lines/extract_lines.py
//   python tool/gyro_voice_lines/generate_audio.py
//
// Cara memilih klip untuk satu jawaban:
// - nama panggilan pengguna dibuang dulu ("Halo Andre!" → "Halo!");
// - tiap kalimat dicari klipnya;
// - kalimat yang berisi data (nilai, judul, jam) tidak punya klip: diganti
//   satu kalimat umum ("cek di layar ya"), datanya tetap tampil di layar;
// - bila belum ada klip sama sekali, GyroMouth memakai suara HP.
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gyro_speech.dart' show GyroVoiceTone, GyroProsody;

class GyroElevenVoice {
  GyroElevenVoice._();
  static final GyroElevenVoice instance = GyroElevenVoice._();

  static const String _dir = 'gyro/voice_lines'; // relatif ke assets/

  AudioPlayer? _p; // dibuat saat pertama dipakai
  AudioPlayer get _player => _p ??= AudioPlayer(playerId: 'gyro_voice_lines');
  final math.Random _rnd = math.Random();
  Map<String, String>? _byKey; // kunci kalimat → ID klip
  List<String> _fillers = const [];
  Future<void>? _loading;
  Completer<void>? _playing;
  List<String> _names = const [];

  /// Nama panggilan pengguna yang dibuang sebelum mencari klip.
  set userNames(Iterable<String> names) {
    final out = <String>{};
    for (final n in names) {
      final t = n.trim();
      if (t.isEmpty) continue;
      out
        ..add(t)
        ..add(GyroProsody.humanize(t).trim());
      final parts = t.split(RegExp(r'\s+'));
      if (parts.length > 1) out.add(parts.last); // "Bapak/Ibu Rina" → "Rina"
    }
    _names = out.where((n) => n.length >= 2).toList()
      ..sort((a, b) => b.length.compareTo(a.length));
  }

  static String key(String s) => s
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9à-ÿ]+'), ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  static List<String> sentences(String text) => text
      .replaceAll(RegExp(r'\s*\n+\s*'), ' ')
      .split(RegExp(r'(?<=[.!?…])\s+'))
      .map((s) => s.trim())
      .where((s) => s.isNotEmpty)
      .toList();

  Future<void> _load() async {
    final map = <String, String>{};
    var fillers = <String>[];
    try {
      final clips = jsonDecode(
        await rootBundle.loadString('assets/$_dir/clips.json'),
      );
      final have = {for (final c in (clips['clips'] as List)) c.toString()};
      final data = jsonDecode(
        await rootBundle.loadString('assets/$_dir/lines.json'),
      );
      final fillerText = {
        for (final f in (data['fillers'] as List? ?? const [])) key('$f'),
      };
      for (final e in (data['lines'] as List)) {
        final id = e['id'].toString();
        if (!have.contains(id)) continue;
        final text = e['text'].toString();
        map[key(GyroProsody.humanize(text))] = id;
        map.putIfAbsent(key(text), () => id);
        if (fillerText.contains(key(text))) fillers.add(id);
      }
      debugPrint('[GyroVoice] ${map.length} kunci, ${have.length} klip');
    } catch (e) {
      // Belum ada klip (generate_audio.py belum dijalankan): pakai suara HP.
      debugPrint('[GyroVoice] klip ElevenLabs belum ada: $e');
    }
    _byKey = map;
    _fillers = fillers;
  }

  Future<void> ensureLoaded() => _loading ??= _load();

  String _stripNames(String s) {
    var t = s;
    for (final n in _names) {
      t = t.replaceAll(
        RegExp(
          '(?<![A-Za-z])${RegExp.escape(n)}(?![A-Za-z])',
          caseSensitive: false,
        ),
        '',
      );
    }
    return t
        .replaceAllMapped(RegExp(r'\s+([,!?.])'), (m) => m[1]!)
        .replaceAllMapped(RegExp(r',\s*([!?.])'), (m) => m[1]!)
        .replaceAll(RegExp(r'\s{2,}'), ' ')
        .trim();
  }

  /// Urutan klip untuk [spoken], atau null bila tidak ada klip yang cocok.
  @visibleForTesting
  List<String>? plan(String spoken) {
    final map = _byKey;
    if (map == null || map.isEmpty) return null;
    final ids = <String>[];
    var hit = 0;
    var fillerUsed = false;
    for (final s in sentences(_stripNames(spoken))) {
      final id = map[key(s)];
      if (id != null) {
        ids.add(id);
        hit++;
      } else if (!fillerUsed && _fillers.isNotEmpty) {
        ids.add(_fillers[_rnd.nextInt(_fillers.length)]);
        fillerUsed = true;
      }
    }
    debugPrint('[GyroVoice] $hit kalimat cocok, umum: $fillerUsed');
    return ids.isEmpty ? null : ids;
  }

  /// Muat data klip untuk pengujian.
  @visibleForTesting
  void debugSetClips(Map<String, String> textToId, List<String> fillerIds) {
    _byKey = {
      for (final e in textToId.entries)
        key(GyroProsody.humanize(e.key)): e.value,
    };
    _fillers = fillerIds;
    _loading = Future.value();
  }

  /// Putar suara ElevenLabs untuk [spoken]. Mengembalikan false bila tidak ada
  /// klip (pemanggil lalu memakai suara HP). [stillWanted] dicek tiap klip
  /// supaya jawaban yang sudah dibatalkan berhenti bersuara.
  Future<bool> speak(
    String spoken, {
    GyroVoiceTone tone = GyroVoiceTone.neutral,
    required bool Function() stillWanted,
  }) async {
    if (kIsWeb) return false;
    await ensureLoaded();
    final ids = plan(spoken);
    if (ids == null) return false;
    var played = 0;
    for (final id in ids) {
      if (!stillWanted()) return true;
      final done = Completer<void>();
      _playing = done;
      final sub = _player.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      });
      try {
        await _player.play(AssetSource('$_dir/$id.mp3'));
        await done.future.timeout(
          const Duration(seconds: 20),
          onTimeout: () {},
        );
        played++;
      } catch (e) {
        debugPrint('[GyroVoice] putar $id gagal: $e');
        return played > 0;
      } finally {
        await sub.cancel();
        if (identical(_playing, done)) _playing = null;
      }
    }
    return true;
  }

  Future<void> stop() async {
    final p = _playing;
    _playing = null;
    if (p != null && !p.isCompleted) p.complete();
    final pl = _p;
    if (pl == null) return;
    try {
      await pl.stop();
    } catch (_) {}
  }
}
