// Buku sidik suara Gyro: siapa saja yang dikenali, dan cara mencocokkannya.
//
// Sumber sidik suara:
//   1. assets/gyro/voice/voiceprints.json — dibuat dari rekaman sampel tim.
//   2. Rekaman "Latih Suaraku" di HP (disimpan lokal, tidak dikirim ke server).
// Rekaman dari mic HP sendiri jauh lebih akurat daripada sampel, jadi
// sidik suara lokal diberi prioritas saat dicocokkan.
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

enum VoiceConfidence { confident, maybe, unknown }

class VoicePerson {
  final String id;
  final String name;

  /// Sapaan yang dipakai Gyro, mis. "Pak Daniele".
  final String call;

  /// Peran akun dummy orang ini (praktikan/aslab/laboran/dosen) atau null.
  final String? role;

  /// NIM/NIP milik orang ini (untuk mencocokkan dengan akun yang login).
  final List<String> accounts;

  /// Sidik suara dari sampel tim.
  final List<Float32List> sampleEmbeddings;

  /// Sidik suara dari rekaman di HP ini (Latih Suaraku + adaptasi otomatis).
  final List<Float32List> localEmbeddings;

  VoicePerson({
    required this.id,
    required this.name,
    required this.call,
    required this.role,
    required this.accounts,
    required this.sampleEmbeddings,
    List<Float32List>? localEmbeddings,
  }) : localEmbeddings = localEmbeddings ?? <Float32List>[];

  bool get hasLocalTraining => localEmbeddings.isNotEmpty;

  bool ownsAccount(String? identifier) {
    if (identifier == null || identifier.isEmpty) return false;
    final id = identifier.trim();
    return accounts.any((a) => a == id);
  }
}

class VoiceMatch {
  final VoicePerson? person;
  final double score;
  final double margin;
  final VoiceConfidence confidence;

  /// Skor semua orang (untuk debug / layar Latih Suaraku).
  final Map<String, double> scores;

  const VoiceMatch({
    required this.person,
    required this.score,
    required this.margin,
    required this.confidence,
    required this.scores,
  });

  bool get isConfident => confidence == VoiceConfidence.confident;
  bool get isKnown => person != null && confidence != VoiceConfidence.unknown;

  /// Persentase keyakinan untuk ditampilkan (0–100).
  int get percent {
    // skor kosinus 0,55 → 0%, 0,90 → 100%
    final p = ((score - 0.55) / 0.35 * 100).round();
    return p.clamp(0, 100);
  }
}

class GyroVoiceprintBook {
  final List<VoicePerson> persons;
  double acceptThreshold;
  double maybeThreshold;
  double marginThreshold;
  double adaptThreshold;

  /// Maksimal sidik suara lokal per orang (yang lama dibuang lebih dulu).
  static const int maxLocal = 16;

  GyroVoiceprintBook({
    required this.persons,
    this.acceptThreshold = 0.75,
    this.maybeThreshold = 0.68,
    this.marginThreshold = 0.04,
    this.adaptThreshold = 0.82,
  });

  factory GyroVoiceprintBook.fromAssetJson(String json) {
    final data = jsonDecode(json) as Map<String, dynamic>;
    final th = (data['thresholds'] as Map?)?.cast<String, dynamic>() ?? {};
    final persons = <VoicePerson>[];
    for (final raw in (data['persons'] as List)) {
      final p = (raw as Map).cast<String, dynamic>();
      persons.add(
        VoicePerson(
          id: p['id'] as String,
          name: p['name'] as String,
          call: (p['call'] as String?) ?? (p['name'] as String),
          role: p['role'] as String?,
          accounts: [
            for (final a in (p['accounts'] as List? ?? const [])) a.toString(),
          ],
          sampleEmbeddings: [
            for (final e in (p['embeddings'] as List)) _vec(e as List),
          ],
        ),
      );
    }
    double t(String k, double d) => (th[k] as num?)?.toDouble() ?? d;
    return GyroVoiceprintBook(
      persons: persons,
      acceptThreshold: t('accept', 0.75),
      maybeThreshold: t('maybe', 0.68),
      marginThreshold: t('margin', 0.04),
      adaptThreshold: t('adapt', 0.82),
    );
  }

  static Float32List _vec(List raw) =>
      Float32List.fromList([for (final v in raw) (v as num).toDouble()]);

  VoicePerson? byId(String id) {
    for (final p in persons) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// Orang pemilik akun dengan NIM/NIP ini.
  VoicePerson? ownerOf(String? identifier) {
    for (final p in persons) {
      if (p.ownsAccount(identifier)) return p;
    }
    return null;
  }

  static double cosine(Float32List a, Float32List b) {
    var dot = 0.0, na = 0.0, nb = 0.0;
    for (var i = 0; i < a.length; i++) {
      dot += a[i] * b[i];
      na += a[i] * a[i];
      nb += b[i] * b[i];
    }
    if (na == 0 || nb == 0) return 0;
    return dot / math.sqrt(na * nb);
  }

  static Float32List _centroid(List<Float32List> list) {
    final c = Float32List(list.first.length);
    for (final e in list) {
      for (var i = 0; i < c.length; i++) {
        c[i] += e[i];
      }
    }
    var n = 0.0;
    for (final v in c) {
      n += v * v;
    }
    n = math.sqrt(n);
    if (n > 0) {
      for (var i = 0; i < c.length; i++) {
        c[i] = c[i] / n;
      }
    }
    return c;
  }

  /// Skor satu orang: gabungan kemiripan ke pusat sidik suara dan ke
  /// rekaman yang paling mirip. Rekaman lokal (mic HP ini) diutamakan.
  double scorePerson(VoicePerson p, Float32List e) {
    double scoreSet(List<Float32List> set) {
      if (set.isEmpty) return -1;
      final centroid = cosine(e, _centroid(set));
      var best = -1.0;
      for (final s in set) {
        final v = cosine(e, s);
        if (v > best) best = v;
      }
      return 0.5 * centroid + 0.5 * best;
    }

    final sample = scoreSet(p.sampleEmbeddings);
    final local = scoreSet(p.localEmbeddings);
    if (local < 0) return sample;
    if (sample < 0) return local;
    // Rekaman lokal lebih mewakili mic HP ini.
    return math.max(local, 0.35 * sample + 0.65 * local);
  }

  VoiceMatch identify(Float32List embedding) {
    final scores = <String, double>{};
    VoicePerson? best;
    var bestScore = -1.0;
    var second = -1.0;
    for (final p in persons) {
      if (p.sampleEmbeddings.isEmpty && p.localEmbeddings.isEmpty) continue;
      final s = scorePerson(p, embedding);
      scores[p.id] = s;
      if (s > bestScore) {
        second = bestScore;
        bestScore = s;
        best = p;
      } else if (s > second) {
        second = s;
      }
    }
    final margin = second < 0 ? 1.0 : bestScore - second;
    VoiceConfidence conf;
    if (best != null &&
        bestScore >= acceptThreshold &&
        margin >= marginThreshold) {
      conf = VoiceConfidence.confident;
    } else if (best != null &&
        bestScore >= maybeThreshold &&
        margin >= marginThreshold / 2) {
      conf = VoiceConfidence.maybe;
    } else {
      conf = VoiceConfidence.unknown;
    }
    return VoiceMatch(
      person: conf == VoiceConfidence.unknown ? null : best,
      score: bestScore,
      margin: margin,
      confidence: conf,
      scores: scores,
    );
  }

  /// Tambah sidik suara lokal (Latih Suaraku / adaptasi otomatis).
  void addLocal(String personId, Float32List embedding) {
    final p = byId(personId);
    if (p == null) return;
    p.localEmbeddings.add(embedding);
    while (p.localEmbeddings.length > maxLocal) {
      p.localEmbeddings.removeAt(0);
    }
  }

  void clearLocal(String personId) => byId(personId)?.localEmbeddings.clear();

  /// Orang untuk akun yang login. Bila akun ini belum ada di sampel tim,
  /// dibuat entri baru (sidik suaranya hanya dari Latih Suaraku di HP ini).
  VoicePerson ensureAccountPerson({
    required String identifier,
    required String name,
    String? role,
  }) {
    final existing = ownerOf(identifier);
    if (existing != null) return existing;
    final first = name
        .trim()
        .split(RegExp(r'\s+'))
        .firstWhere((w) => w.isNotEmpty, orElse: () => 'Kamu');
    final p = VoicePerson(
      id: 'akun_$identifier',
      name: name,
      call: first,
      role: role,
      accounts: [identifier],
      sampleEmbeddings: <Float32List>[],
    );
    persons.add(p);
    return p;
  }

  /// Simpan sidik suara lokal sebagai JSON (untuk SharedPreferences).
  String exportLocal() {
    final custom = [
      for (final p in persons)
        if (p.id.startsWith('akun_'))
          {
            'id': p.id,
            'name': p.name,
            'call': p.call,
            'role': p.role,
            'accounts': p.accounts,
          },
    ];
    final map = <String, dynamic>{
      for (final p in persons)
        if (p.localEmbeddings.isNotEmpty)
          p.id: [
            for (final e in p.localEmbeddings)
              [for (final v in e) double.parse(v.toStringAsFixed(5))],
          ],
    };
    return jsonEncode({'version': 1, 'custom': custom, 'local': map});
  }

  void importLocal(String? json) {
    if (json == null || json.isEmpty) return;
    try {
      final data = jsonDecode(json) as Map<String, dynamic>;
      for (final raw in (data['custom'] as List? ?? const [])) {
        final c = (raw as Map).cast<String, dynamic>();
        final id = c['id'] as String;
        if (byId(id) != null) continue;
        persons.add(
          VoicePerson(
            id: id,
            name: c['name'] as String? ?? id,
            call: c['call'] as String? ?? id,
            role: c['role'] as String?,
            accounts: [
              for (final a in (c['accounts'] as List? ?? const []))
                a.toString(),
            ],
            sampleEmbeddings: <Float32List>[],
          ),
        );
      }
      final local = (data['local'] as Map?)?.cast<String, dynamic>() ?? {};
      for (final entry in local.entries) {
        final p = byId(entry.key);
        if (p == null) continue;
        p.localEmbeddings
          ..clear()
          ..addAll([for (final e in entry.value as List) _vec(e as List)]);
      }
    } catch (_) {
      // data rusak → abaikan, sidik suara sampel tetap dipakai
    }
  }
}
