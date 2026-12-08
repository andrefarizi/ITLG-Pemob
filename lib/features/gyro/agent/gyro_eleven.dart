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
import 'dart:io';
import 'dart:math' as math;

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'gyro_live_voice.dart';
import 'gyro_speech.dart' show GyroVoiceTone, GyroProsody;

/// Dipanggil saat satu bagian suara mulai berbunyi: bagian itu mengucapkan
/// teks dari pecahan [from] sampai [to] (0..1) selama [duration] (null bila
/// tidak diketahui). Dipakai halaman Gyro supaya teks muncul seirama suara.
typedef GyroSpeechProgress =
    void Function(double from, double to, Duration? duration);

/// Satu bagian ucapan: klip bawaan [clip], atau suara langsung [live]
/// (kalimat berisi data/nama) dengan cadangan [fallback] bila gagal.
@immutable
class GyroVoicePart {
  final String? clip;
  final String? live;
  final String? fallback;

  /// Pecahan teks ucapan (0..1) yang sudah terucap saat bagian ini selesai.
  final double end;
  const GyroVoicePart.clip(String this.clip, {this.end = 1})
    : live = null,
      fallback = null;
  const GyroVoicePart.live(String this.live, this.fallback, {this.end = 1})
    : clip = null;

  @override
  String toString() => clip ?? 'live($live | $fallback)';
}

class GyroElevenVoice {
  GyroElevenVoice._();
  static final GyroElevenVoice instance = GyroElevenVoice._();

  static const String _dir = 'gyro/voice_lines'; // relatif ke assets/

  // Dua pemutar bergantian: selagi satu berbunyi, klip berikutnya sudah
  // disiapkan di pemutar lain, jadi tidak ada jeda/putus antar-kalimat.
  // Dibuat saat pertama dipakai (bukan di konstruktor) supaya aman di tes.
  List<AudioPlayer>? _players;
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

  /// Seperti [plan], tetapi kalimat tanpa klip (berisi data) atau yang
  /// menyebut nama pengguna diucapkan langsung bila [live] true, dengan batas
  /// jumlah/panjang per jawaban supaya credit ElevenLabs tidak bocor.
  @visibleForTesting
  List<GyroVoicePart>? planParts(String spoken, {required bool live}) {
    final map = _byKey;
    if (map == null || map.isEmpty) return null;
    final parts = <GyroVoicePart>[];
    var fillerUsed = false;
    var liveCount = 0;
    var liveChars = 0;
    String? filler() {
      if (fillerUsed || _fillers.isEmpty) return null;
      fillerUsed = true;
      return _fillers[_rnd.nextInt(_fillers.length)];
    }

    final all = sentences(spoken);
    final total = all.fold<int>(0, (n, s) => n + s.length);
    var said = 0;
    for (final s in all) {
      said += s.length;
      final end = total == 0 ? 1.0 : said / total;
      final bare = _stripNames(s);
      final id = map[key(bare)];
      final hasName = key(bare) != key(s);
      if (id != null && !hasName) {
        parts.add(GyroVoicePart.clip(id, end: end));
        continue;
      }
      final canLive =
          live &&
          liveCount < GyroLiveVoice.maxSentencesPerReply &&
          s.length <= GyroLiveVoice.maxCharsPerSentence &&
          liveChars + s.length <= GyroLiveVoice.maxCharsPerReply;
      if (canLive) {
        liveCount++;
        liveChars += s.length;
        parts.add(GyroVoicePart.live(s, id ?? filler(), end: end));
        continue;
      }
      final f = id ?? filler();
      if (f != null) parts.add(GyroVoicePart.clip(f, end: end));
    }
    debugPrint('[GyroVoice] bagian: $parts');
    return parts.isEmpty ? null : parts;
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

  Future<List<AudioPlayer>> _ensurePlayers() async {
    final existing = _players;
    if (existing != null) return existing;
    final players = [
      AudioPlayer(playerId: 'gyro_voice_a'),
      AudioPlayer(playerId: 'gyro_voice_b'),
    ];
    _players = players;
    for (final p in players) {
      try {
        // Sumber tetap disimpan setelah selesai (tidak dilepas tiap klip).
        await p.setReleaseMode(ReleaseMode.stop);
        if (defaultTargetPlatform == TargetPlatform.android) {
          // Suara ucapan; aplikasi lain cukup dipelankan sebentar. Hanya
          // Android: di iOS sesi audio diatur bersama pengenal ucapan.
          await p.setAudioContext(
            AudioContext(
              android: const AudioContextAndroid(
                contentType: AndroidContentType.speech,
                usageType: AndroidUsageType.media,
                audioFocus: AndroidAudioFocus.gainTransientMayDuck,
              ),
            ),
          );
        }
      } catch (e) {
        debugPrint('[GyroVoice] atur pemutar gagal: $e');
      }
    }
    return players;
  }

  static String _asset(String id) => '$_dir/$id.mp3';

  /// Suara langsung belum dirapikan seperti klip bawaan (polish_audio.py):
  /// terukur ±-12,5 LUFS, klip bawaan -18,4 LUFS. Diputar ±6 dB lebih pelan
  /// supaya kerasnya setara dengan klip di sebelahnya dan tidak pecah.
  static const double _liveVolume = 0.5;

  /// Batas tiap langkah pemutar. Tanpa batas, satu langkah yang macet di
  /// sisi Android membuat Gyro tertahan di "Menjawab" dan input terkunci.
  static const Duration _stepTimeout = Duration(seconds: 6);

  /// Batas menyiapkan satu bagian (termasuk menunggu suara langsung).
  static const Duration _partTimeout = Duration(seconds: 22);

  Future<bool?> _prepareSafe(
    AudioPlayer p,
    GyroVoicePart part,
    Future<File?>? liveFile,
  ) {
    final sw = Stopwatch()..start();
    return _prepareAt(p, part, liveFile)
        .timeout(
          _partTimeout,
          onTimeout: () {
            debugPrint('[GyroVoice] siapkan $part terlalu lama, dilewati');
            return null;
          },
        )
        .then((ok) {
          debugPrint(
            '[GyroVoice] siap $part: $ok (${sw.elapsedMilliseconds} ms)',
          );
          return ok;
        });
  }

  Future<bool> _prepare(AudioPlayer p, String id) async {
    try {
      await p.setSource(AssetSource(_asset(id))).timeout(_stepTimeout);
      return true;
    } catch (e) {
      debugPrint('[GyroVoice] siapkan $id gagal: $e');
      return false;
    }
  }

  /// Siapkan bagian ke-[i]: true = siap, false = gagal (berhenti),
  /// null = dilewati (suara langsung gagal dan tidak ada cadangan).
  Future<bool?> _prepareAt(
    AudioPlayer p,
    GyroVoicePart part,
    Future<File?>? liveFile,
  ) async {
    var id = part.clip;
    if (part.live != null) {
      final f = await (liveFile ?? Future<File?>.value());
      if (f != null) {
        try {
          await p.setVolume(_liveVolume).timeout(_stepTimeout);
          await p.setSource(DeviceFileSource(f.path)).timeout(_stepTimeout);
          return true;
        } catch (e) {
          debugPrint('[GyroVoice] siapkan suara langsung gagal: $e');
        }
      }
      id = part.fallback;
      if (id == null) return null;
    }
    try {
      await p.setVolume(1.0).timeout(_stepTimeout);
    } catch (_) {}
    return _prepare(p, id!);
  }

  /// Putar suara ElevenLabs untuk [spoken]. Mengembalikan false bila tidak ada
  /// klip (pemanggil lalu memakai suara HP). [stillWanted] dicek tiap klip
  /// supaya jawaban yang sudah dibatalkan berhenti bersuara.
  Future<bool> speak(
    String spoken, {
    GyroVoiceTone tone = GyroVoiceTone.neutral,
    required bool Function() stillWanted,
    GyroSpeechProgress? onProgress,
  }) async {
    if (kIsWeb) return false;
    await ensureLoaded();
    final live = GyroLiveVoice.instance;
    final parts = planParts(spoken, live: live.available);
    if (parts == null) return false;
    // Minta semua suara langsung sekaligus (paralel) sebelum mulai bicara.
    final liveFiles = <int, Future<File?>>{
      for (var i = 0; i < parts.length; i++)
        if (parts[i].live != null) i: live.fetch(parts[i].live!),
    };
    final players = await _ensurePlayers();
    // Salin semua klip jawaban ini ke cache sekaligus (Android memutar dari
    // file), supaya tidak ada salin-file di tengah kalimat.
    try {
      await players.first.audioCache
          .loadAll([
            for (final part in parts)
              for (final id in [part.clip, part.fallback])
                if (id != null) _asset(id),
          ])
          .timeout(_stepTimeout);
    } catch (e) {
      debugPrint('[GyroVoice] muat cache gagal: $e');
    }
    if (!stillWanted()) return true;

    var slot = 0;
    var pending = _prepareSafe(players[0], parts[0], liveFiles[0]);
    var played = 0;
    var i = 0;
    while (i < parts.length) {
      if (!stillWanted()) return true;
      final ok = await pending;
      if (ok == null) {
        // bagian ini dilewati; siapkan bagian berikutnya di pemutar yang sama
        i++;
        if (i < parts.length) {
          pending = _prepareSafe(players[slot], parts[i], liveFiles[i]);
        }
        continue;
      }
      if (!ok) return played > 0;
      final p = players[slot];
      final done = Completer<void>();
      _playing = done;
      final sub = p.onPlayerComplete.listen((_) {
        if (!done.isCompleted) done.complete();
      });
      try {
        await p.resume().timeout(_stepTimeout);
        debugPrint('[GyroVoice] putar ${parts[i]}');
        if (onProgress != null) {
          Duration? length;
          try {
            length = await p.getDuration().timeout(
              const Duration(milliseconds: 300),
            );
          } catch (_) {}
          onProgress(i == 0 ? 0 : parts[i - 1].end, parts[i].end, length);
        }
        // Siapkan bagian berikutnya selagi bagian ini berbunyi.
        final nextSlot = 1 - slot;
        if (i + 1 < parts.length) {
          pending = _prepareSafe(
            players[nextSlot],
            parts[i + 1],
            liveFiles[i + 1],
          );
        }
        await done.future.timeout(
          const Duration(seconds: 20),
          onTimeout: () {},
        );
        played++;
        slot = nextSlot;
        i++;
      } catch (e) {
        debugPrint('[GyroVoice] putar bagian $i gagal: $e');
        return played > 0;
      } finally {
        await sub.cancel();
        if (identical(_playing, done)) _playing = null;
      }
    }
    return played > 0;
  }

  Future<void> stop() async {
    final p = _playing;
    _playing = null;
    if (p != null && !p.isCompleted) p.complete();
    for (final pl in _players ?? const <AudioPlayer>[]) {
      try {
        await pl.stop();
      } catch (_) {}
    }
  }
}
