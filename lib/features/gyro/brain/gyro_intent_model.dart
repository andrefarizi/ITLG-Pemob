// Model pemahaman perintah Gyro (offline).
// TF-IDF biner + regresi logistik multinomial, dilatih dengan
// tool/gyro_brain/train_brain.py → assets/gyro/brain/intent_model.json.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'gyro_text.dart';

class GyroIntentScore {
  final String intent;

  /// Peran pemilik intent: all | praktikan | aslab | laboran | dosen.
  final String role;
  final double probability;
  const GyroIntentScore(this.intent, this.role, this.probability);

  @override
  String toString() => '$intent(${probability.toStringAsFixed(2)})';
}

class GyroIntentModel {
  final List<String> labels;
  final Map<String, String> roles;

  /// Label manusiawi & contoh ucapan tiap intent (untuk klarifikasi).
  final Map<String, String> display;
  final Map<String, String> examples;

  /// Intent pengisi (sapa, makasih, ya/tidak, ...) & intent terlalu umum.
  final Set<String> filler;
  final Set<String> weak;

  /// Kata penghubung urutan (terus, lalu, ...) & alasan (soalnya, karena, ...).
  final List<List<String>> seqConnectors;
  final List<List<String>> subConnectors;
  final Map<String, int> _vocab;
  final Float64List _idf;
  final Float64List _bias;
  final Float32List _w; // labels.length × vocab.length

  GyroIntentModel._(
    this.labels,
    this.roles,
    this._vocab,
    this._idf,
    this._bias,
    this._w, {
    required this.display,
    required this.examples,
    required this.filler,
    required this.weak,
    required this.seqConnectors,
    required this.subConnectors,
  });

  factory GyroIntentModel.fromJson(String json) {
    final m = jsonDecode(json) as Map<String, dynamic>;
    final labels = [for (final l in m['labels'] as List) l as String];
    final roles = (m['roles'] as Map).map(
      (k, v) => MapEntry(k as String, v as String),
    );
    final vocabList = m['vocab'] as List;
    final vocab = <String, int>{
      for (var i = 0; i < vocabList.length; i++) vocabList[i] as String: i,
    };
    final idf = Float64List.fromList([
      for (final v in m['idf'] as List) (v as num).toDouble(),
    ]);
    final bias = Float64List.fromList([
      for (final v in m['bias'] as List) (v as num).toDouble(),
    ]);
    final raw = base64Decode(m['weightsF16'] as String);
    final bd = ByteData.sublistView(raw);
    final w = Float32List(raw.length ~/ 2);
    for (var i = 0; i < w.length; i++) {
      w[i] = _halfToFloat(bd.getUint16(i * 2, Endian.little));
    }
    if (w.length != labels.length * vocab.length) {
      throw const FormatException('Ukuran bobot model intent tidak cocok');
    }
    Map<String, String> strMap(String key) => ((m[key] as Map?) ?? const {})
        .map((k, v) => MapEntry(k as String, v as String));
    List<List<String>> phrases(String key) {
      final list = [
        for (final c in (m[key] as List? ?? const [])) (c as String).split(' '),
      ]..sort((a, b) => b.length.compareTo(a.length));
      return list;
    }

    return GyroIntentModel._(
      labels,
      roles,
      vocab,
      idf,
      bias,
      w,
      display: strMap('display'),
      examples: strMap('examples'),
      filler: {for (final f in (m['filler'] as List? ?? const [])) f as String},
      weak: {
        for (final f in (m['weak'] as List? ?? const ['bantuan'])) f as String,
      },
      seqConnectors: phrases('seqConnectors'),
      subConnectors: phrases('subConnectors'),
    );
  }

  int get vocabSize => _vocab.length;

  /// Kata utuh (sudah dinormalisasi) dikenal model dari data latih.
  bool knowsWord(String word) => _vocab.containsKey('w|$word');

  /// Logit mentah (untuk uji paritas).
  Float64List logits(String text) {
    final idx = <int>[];
    final val = <double>[];
    var norm = 0.0;
    for (final f in gyroFeatures(text)) {
      final j = _vocab[f];
      if (j == null) continue;
      idx.add(j);
      val.add(_idf[j]);
      norm += _idf[j] * _idf[j];
    }
    norm = math.sqrt(norm);
    final z = Float64List.fromList(_bias);
    if (norm == 0) return z;
    final v = _vocab.length;
    for (var c = 0; c < labels.length; c++) {
      var s = 0.0;
      final base = c * v;
      for (var k = 0; k < idx.length; k++) {
        s += _w[base + idx[k]] * (val[k] / norm);
      }
      z[c] += s;
    }
    return z;
  }

  /// Probabilitas semua intent yang diizinkan untuk [role] (null = semua).
  Map<String, double> probabilities(String text, {String? role}) {
    final z = logits(text);
    final allowed = <int>[
      for (var c = 0; c < labels.length; c++)
        if (role == null ||
            roles[labels[c]] == 'all' ||
            roles[labels[c]] == role)
          c,
    ];
    var mx = double.negativeInfinity;
    for (final c in allowed) {
      if (z[c] > mx) mx = z[c];
    }
    var sum = 0.0;
    final e = <int, double>{};
    for (final c in allowed) {
      final v = math.exp(z[c] - mx);
      e[c] = v;
      sum += v;
    }
    return {for (final c in allowed) labels[c]: e[c]! / sum};
  }

  /// Peringkat intent. Bila [role] diberikan, hanya intent milik peran itu
  /// dan intent umum yang dipertimbangkan.
  List<GyroIntentScore> rank(String text, {String? role, int top = 3}) {
    final z = logits(text);
    final allowed = <int>[
      for (var c = 0; c < labels.length; c++)
        if (role == null ||
            roles[labels[c]] == 'all' ||
            roles[labels[c]] == role)
          c,
    ];
    var mx = double.negativeInfinity;
    for (final c in allowed) {
      if (z[c] > mx) mx = z[c];
    }
    var sum = 0.0;
    final p = <int, double>{};
    for (final c in allowed) {
      final e = math.exp(z[c] - mx);
      p[c] = e;
      sum += e;
    }
    final out = [
      for (final c in allowed)
        GyroIntentScore(labels[c], roles[labels[c]]!, p[c]! / sum),
    ]..sort((a, b) => b.probability.compareTo(a.probability));
    return out.take(top).toList();
  }

  static double _halfToFloat(int h) {
    final sign = (h & 0x8000) != 0 ? -1.0 : 1.0;
    final exp = (h >> 10) & 0x1f;
    final frac = h & 0x3ff;
    if (exp == 0) return sign * math.pow(2, -14).toDouble() * (frac / 1024);
    if (exp == 31) return frac == 0 ? sign * double.infinity : double.nan;
    return sign * math.pow(2, exp - 15).toDouble() * (1 + frac / 1024);
  }
}
