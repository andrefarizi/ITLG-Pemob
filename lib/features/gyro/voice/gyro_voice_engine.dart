// Mesin sidik suara Gyro (pure Dart, jalan offline di HP).
//
// Model: GE2E speaker encoder (Resemblyzer, 3 lapis LSTM 256 + linear 256),
// bobot float16 di assets/gyro/voice/ge2e_f16.bin. Pipeline ini disamakan
// 1:1 dengan referensi Python (tool/gyro_voice/ref_pipeline.py) dan diuji
// paritasnya dengan tool/gyro_voice/test_vectors.json.
//
// Alur: PCM 16 kHz → normalisasi volume (-30 dBFS, hanya menaikkan)
//       → buang jeda panjang (VAD energi) → mel spectrogram 40 kanal
//       → potongan 1,6 dtk → LSTM → rata-rata → vektor 256 (L2 = 1).
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

class GyroVoiceModel {
  final int sampleRate;
  final int nFft;
  final int hop;
  final int nMels;
  final int partialFrames;
  final double partialRate;
  final double minCoverage;
  final double normTargetDbfs;
  final int vadWindowMs;
  final double vadFloorPercentile;
  final double vadFloorMarginDb;
  final double vadMinDb;
  final int vadAvgWidth;
  final int vadDilation;

  /// Filterbank mel [nMels][nFft/2+1].
  final List<Float32List> _mel;

  /// Bobot gabungan [W_ih | W_hh] per lapis, 1024 baris × (in+256) kolom.
  final List<Float32x4List> _w;
  final List<int> _lanes; // jumlah Float32x4 per baris tiap lapis
  final List<Float32List> _b; // bias_ih + bias_hh per lapis (1024)
  final Float32List _linW; // 256 × 256
  final Float32List _linB; // 256

  // Tabel DFT (Float32x4) dan jendela Hann periodik.
  late final Float32x4List _cos;
  late final Float32x4List _sin;
  late final Float32List _hann;

  static const int hidden = 256;

  GyroVoiceModel._({
    required this.sampleRate,
    required this.nFft,
    required this.hop,
    required this.nMels,
    required this.partialFrames,
    required this.partialRate,
    required this.minCoverage,
    required this.normTargetDbfs,
    required this.vadWindowMs,
    required this.vadFloorPercentile,
    required this.vadFloorMarginDb,
    required this.vadMinDb,
    required this.vadAvgWidth,
    required this.vadDilation,
    required List<Float32List> mel,
    required List<Float32x4List> w,
    required List<int> lanes,
    required List<Float32List> b,
    required Float32List linW,
    required Float32List linB,
  }) : _mel = mel,
       _w = w,
       _lanes = lanes,
       _b = b,
       _linW = linW,
       _linB = linB {
    _buildDft();
  }

  /// Bangun model dari isi `voice_model.json` dan `ge2e_f16.bin`.
  factory GyroVoiceModel.fromBytes(String metaJson, Uint8List weights) {
    final meta = jsonDecode(metaJson) as Map<String, dynamic>;
    final half = ByteData.sublistView(weights);
    Float32List tensor(String name) {
      final t = (meta['tensors'] as List)
          .cast<Map<String, dynamic>>()
          .firstWhere((e) => e['name'] == name);
      final offset = t['offset'] as int;
      final count = t['count'] as int;
      final out = Float32List(count);
      for (var i = 0; i < count; i++) {
        out[i] = _halfToFloat(half.getUint16((offset + i) * 2, Endian.little));
      }
      return out;
    }

    final nMels = meta['nMels'] as int;
    final mel = <Float32List>[
      for (final row in (meta['melFilterbank'] as List))
        Float32List.fromList([
          for (final v in row as List) (v as num).toDouble(),
        ]),
    ];
    if (mel.length != nMels) {
      throw const FormatException('Filterbank mel tidak cocok');
    }

    final w = <Float32x4List>[];
    final lanes = <int>[];
    final b = <Float32List>[];
    for (var l = 0; l < 3; l++) {
      final wi = tensor('lstm.weight_ih_l$l');
      final wh = tensor('lstm.weight_hh_l$l');
      final bi = tensor('lstm.bias_ih_l$l');
      final bh = tensor('lstm.bias_hh_l$l');
      final inSize = wi.length ~/ (4 * hidden);
      final cols = inSize + hidden;
      if (cols % 4 != 0)
        throw const FormatException('Ukuran bobot tidak kelipatan 4');
      final combined = Float32List(4 * hidden * cols);
      for (var r = 0; r < 4 * hidden; r++) {
        final base = r * cols;
        for (var c = 0; c < inSize; c++) {
          combined[base + c] = wi[r * inSize + c];
        }
        for (var c = 0; c < hidden; c++) {
          combined[base + inSize + c] = wh[r * hidden + c];
        }
      }
      w.add(Float32x4List.view(combined.buffer));
      lanes.add(cols ~/ 4);
      final bias = Float32List(4 * hidden);
      for (var i = 0; i < bias.length; i++) {
        bias[i] = bi[i] + bh[i];
      }
      b.add(bias);
    }
    final vad = meta['vad'] as Map<String, dynamic>;
    return GyroVoiceModel._(
      sampleRate: meta['sampleRate'] as int,
      nFft: meta['nFft'] as int,
      hop: meta['hop'] as int,
      nMels: nMels,
      partialFrames: meta['partialFrames'] as int,
      partialRate: (meta['partialRate'] as num).toDouble(),
      minCoverage: (meta['minCoverage'] as num).toDouble(),
      normTargetDbfs: (meta['normTargetDbfs'] as num).toDouble(),
      vadWindowMs: vad['windowMs'] as int,
      vadFloorPercentile: (vad['floorPercentile'] as num).toDouble(),
      vadFloorMarginDb: (vad['floorMarginDb'] as num).toDouble(),
      vadMinDb: (vad['minDb'] as num).toDouble(),
      vadAvgWidth: vad['avgWidth'] as int,
      vadDilation: vad['dilation'] as int,
      mel: mel,
      w: w,
      lanes: lanes,
      b: b,
      linW: tensor('linear.weight'),
      linB: tensor('linear.bias'),
    );
  }

  void _buildDft() {
    final bins = nFft ~/ 2 + 1;
    final cosT = Float32List(bins * nFft);
    final sinT = Float32List(bins * nFft);
    for (var k = 0; k < bins; k++) {
      for (var n = 0; n < nFft; n++) {
        final a = 2 * math.pi * k * n / nFft;
        cosT[k * nFft + n] = math.cos(a);
        sinT[k * nFft + n] = math.sin(a);
      }
    }
    _cos = Float32x4List.view(cosT.buffer);
    _sin = Float32x4List.view(sinT.buffer);
    _hann = Float32List(nFft);
    for (var n = 0; n < nFft; n++) {
      _hann[n] = 0.5 - 0.5 * math.cos(2 * math.pi * n / nFft);
    }
  }

  // ---------------------------------------------------------------------------
  // Pra-proses
  // ---------------------------------------------------------------------------

  /// PCM16 → float -1..1 (sama dengan librosa: dibagi 32768).
  static Float32List pcm16ToFloat(Int16List pcm) {
    final out = Float32List(pcm.length);
    for (var i = 0; i < pcm.length; i++) {
      out[i] = pcm[i] / 32768.0;
    }
    return out;
  }

  /// Naikkan volume ke target dBFS (tidak pernah menurunkan).
  Float32List normalizeVolume(Float32List wav) {
    if (wav.isEmpty) return wav;
    var sum = 0.0;
    for (final v in wav) {
      final s = v * 32767.0;
      sum += s * s;
    }
    final rms = math.sqrt(sum / wav.length);
    if (rms <= 0) return wav;
    final db = 20 * math.log(rms / 32767.0) / math.ln10;
    final change = normTargetDbfs - db;
    if (change < 0) return wav;
    final gain = math.pow(10, change / 20).toDouble();
    final out = Float32List(wav.length);
    for (var i = 0; i < wav.length; i++) {
      out[i] = wav[i] * gain;
    }
    return out;
  }

  /// Topeng suara per jendela 30 ms (VAD energi), sebelum ada cadangan.
  List<bool> _voiceMask(Float32List wav) {
    final win = sampleRate * vadWindowMs ~/ 1000;
    final nWin = (wav.length - wav.length % win) ~/ win;
    if (nWin == 0) return const <bool>[];
    final db = Float64List(nWin);
    for (var i = 0; i < nWin; i++) {
      var s = 0.0;
      for (var j = 0; j < win; j++) {
        final v = wav[i * win + j];
        s += v * v;
      }
      db[i] = 20 * math.log(math.sqrt(s / win) + 1e-9) / math.ln10;
    }
    final floor = _percentile(db, vadFloorPercentile);
    final thr = math.max(floor + vadFloorMarginDb, vadMinDb);
    final flags = Float64List(nWin);
    for (var i = 0; i < nWin; i++) {
      flags[i] = db[i] > thr ? 1 : 0;
    }
    // Rata-rata bergerak (sama dengan moving_average Resemblyzer).
    final width = vadAvgWidth;
    final padL = (width - 1) ~/ 2;
    final padded = Float64List(nWin + width - 1);
    for (var i = 0; i < nWin; i++) {
      padded[padL + i] = flags[i];
    }
    final cum = Float64List(padded.length);
    var acc = 0.0;
    for (var i = 0; i < padded.length; i++) {
      acc += padded[i];
      cum[i] = acc;
    }
    final mask = List<bool>.filled(nWin, false);
    for (var i = 0; i < nWin; i++) {
      final hi = i + width - 1;
      final lo = hi - width;
      final sum = cum[hi] - (lo >= 0 ? cum[lo] : 0);
      mask[i] = sum / width > 0.5;
    }
    // Dilatasi biner (lebar ganjil, berpusat).
    final r = vadDilation ~/ 2;
    final keep = List<bool>.filled(nWin, false);
    for (var i = 0; i < nWin; i++) {
      for (var j = math.max(0, i - r); j <= math.min(nWin - 1, i + r); j++) {
        if (mask[j]) {
          keep[i] = true;
          break;
        }
      }
    }
    return keep;
  }

  /// Lama suara (detik) menurut VAD, tanpa cadangan.
  double speechSeconds(Float32List wav) {
    var n = 0;
    for (final k in _voiceMask(wav)) {
      if (k) n++;
    }
    return n * vadWindowMs / 1000;
  }

  /// Buang jeda panjang memakai VAD energi per jendela 30 ms.
  Float32List trimSilences(Float32List wav) {
    final win = sampleRate * vadWindowMs ~/ 1000;
    final usable = wav.length - wav.length % win;
    final keep = _voiceMask(wav);
    final nWin = keep.length;
    if (nWin == 0) return Float32List(0);
    var count = 0;
    for (final k in keep) {
      if (k) count++;
    }
    if (count * win < sampleRate ~/ 2) {
      return Float32List.sublistView(wav, 0, usable);
    }
    final out = Float32List(count * win);
    var o = 0;
    for (var i = 0; i < nWin; i++) {
      if (!keep[i]) continue;
      out.setRange(o, o + win, wav, i * win);
      o += win;
    }
    return out;
  }

  static double _percentile(Float64List values, double p) {
    final s = Float64List.fromList(values)..sort();
    if (s.length == 1) return s[0];
    final pos = p / 100 * (s.length - 1);
    final lo = pos.floor();
    final hi = math.min(lo + 1, s.length - 1);
    final frac = pos - lo;
    return s[lo] + (s[hi] - s[lo]) * frac;
  }

  /// Normalisasi + buang jeda. Hasil kosong berarti tidak ada suara.
  Float32List preprocess(Float32List wav) => trimSilences(normalizeVolume(wav));

  /// Durasi suara efektif (detik) setelah pra-proses.
  double voicedSeconds(Float32List preprocessed) =>
      preprocessed.length / sampleRate;

  // ---------------------------------------------------------------------------
  // Fitur
  // ---------------------------------------------------------------------------

  /// Indeks frame awal tiap potongan (sama dengan compute_partial_slices).
  List<int> partialStarts(int nSamples) {
    final nFrames = ((nSamples + 1) / hop).ceil();
    final step = ((sampleRate / partialRate) / hop).round();
    final steps = math.max(1, nFrames - partialFrames + step + 1);
    final starts = <int>[for (var i = 0; i < steps; i += step) i];
    final last = starts.last;
    final coverage = (nSamples - last * hop) / (partialFrames * hop);
    if (coverage < minCoverage && starts.length > 1) starts.removeLast();
    return starts;
  }

  /// Mel spectrogram daya (bukan log), [frame][nMels] dalam satu buffer.
  Float32List melSpectrogram(Float32List wav, {required int frames}) {
    final half = nFft ~/ 2;
    final padded = Float32List(wav.length + nFft);
    padded.setRange(half, half + wav.length, wav);
    final bins = half + 1;
    final lanes = nFft ~/ 4;
    final seg = Float32List(nFft);
    final seg4 = Float32x4List.view(seg.buffer);
    final power = Float32List(bins);
    final out = Float32List(frames * nMels);
    final available = 1 + (padded.length - nFft) ~/ hop;
    for (var t = 0; t < frames; t++) {
      if (t >= available) break;
      final start = t * hop;
      for (var n = 0; n < nFft; n++) {
        seg[n] = padded[start + n] * _hann[n];
      }
      for (var k = 0; k < bins; k++) {
        var re = Float32x4.zero();
        var im = Float32x4.zero();
        final base = k * lanes;
        for (var j = 0; j < lanes; j++) {
          final s = seg4[j];
          re += _cos[base + j] * s;
          im += _sin[base + j] * s;
        }
        final r = re.x + re.y + re.z + re.w;
        final i = im.x + im.y + im.z + im.w;
        power[k] = r * r + i * i;
      }
      for (var m = 0; m < nMels; m++) {
        final f = _mel[m];
        var s = 0.0;
        for (var k = 0; k < bins; k++) {
          final fv = f[k];
          if (fv != 0) s += fv * power[k];
        }
        out[t * nMels + m] = s;
      }
    }
    return out;
  }

  // ---------------------------------------------------------------------------
  // Jaringan
  // ---------------------------------------------------------------------------

  static double _sigmoid(double x) => 1 / (1 + math.exp(-x));
  static double _tanh(double x) {
    if (x > 20) return 1;
    if (x < -20) return -1;
    final e = math.exp(2 * x);
    return (e - 1) / (e + 1);
  }

  /// Embedding satu potongan mel [partialFrames][nMels] mulai `frameStart`.
  Float32List _embedPartial(Float32List mel, int frameStart) {
    var inSize = nMels;
    var input = Float32List(partialFrames * nMels);
    input.setRange(0, input.length, mel, frameStart * nMels);
    final h = Float32List(hidden);
    for (var l = 0; l < 3; l++) {
      final cols = inSize + hidden;
      final xh = Float32List(cols);
      final xh4 = Float32x4List.view(xh.buffer);
      final w = _w[l];
      final lanes = _lanes[l];
      final bias = _b[l];
      final c = Float32List(hidden);
      h.fillRange(0, hidden, 0);
      final outSeq = Float32List(partialFrames * hidden);
      final gates = Float32List(4 * hidden);
      for (var t = 0; t < partialFrames; t++) {
        xh.setRange(0, inSize, input, t * inSize);
        xh.setRange(inSize, cols, h);
        for (var r = 0; r < 4 * hidden; r++) {
          var acc = Float32x4.zero();
          final base = r * lanes;
          for (var j = 0; j < lanes; j++) {
            acc += w[base + j] * xh4[j];
          }
          gates[r] = acc.x + acc.y + acc.z + acc.w + bias[r];
        }
        for (var k = 0; k < hidden; k++) {
          final ig = _sigmoid(gates[k]);
          final fg = _sigmoid(gates[hidden + k]);
          final gg = _tanh(gates[2 * hidden + k]);
          final og = _sigmoid(gates[3 * hidden + k]);
          final cv = fg * c[k] + ig * gg;
          c[k] = cv;
          h[k] = og * _tanh(cv);
        }
        outSeq.setRange(t * hidden, (t + 1) * hidden, h);
      }
      input = outSeq;
      inSize = hidden;
    }
    final e = Float32List(hidden);
    var norm = 0.0;
    for (var r = 0; r < hidden; r++) {
      var s = _linB[r];
      final base = r * hidden;
      for (var k = 0; k < hidden; k++) {
        s += _linW[base + k] * h[k];
      }
      final v = s > 0 ? s : 0.0;
      e[r] = v;
      norm += v * v;
    }
    norm = math.sqrt(norm) + 1e-12;
    for (var r = 0; r < hidden; r++) {
      e[r] = e[r] / norm;
    }
    return e;
  }

  /// Embedding suara dari wav yang SUDAH dipra-proses.
  Float32List embedPreprocessed(Float32List wav) {
    final starts = partialStarts(wav.length);
    final need = (starts.last + partialFrames) * hop;
    Float32List w = wav;
    if (need >= wav.length) {
      w = Float32List(need)..setRange(0, wav.length, wav);
    }
    final frames = 1 + w.length ~/ hop;
    final mel = melSpectrogram(w, frames: frames);
    final mean = Float32List(hidden);
    for (final s in starts) {
      final e = _embedPartial(mel, s);
      for (var i = 0; i < hidden; i++) {
        mean[i] += e[i];
      }
    }
    return l2normalize(mean);
  }

  /// PCM16 mentah → embedding, atau null bila suara kurang dari `minSeconds`.
  Float32List? embedPcm(Int16List pcm, {double minSeconds = 1.0}) {
    final norm = normalizeVolume(pcm16ToFloat(pcm));
    // tolak rekaman tanpa suara (hening / hanya bising rata)
    if (speechSeconds(norm) < minSeconds) return null;
    final pre = trimSilences(norm);
    if (pre.length < minSeconds * sampleRate) return null;
    return embedPreprocessed(pre);
  }

  static Float32List l2normalize(Float32List v) {
    var n = 0.0;
    for (final x in v) {
      n += x * x;
    }
    n = math.sqrt(n);
    if (n == 0) return v;
    final out = Float32List(v.length);
    for (var i = 0; i < v.length; i++) {
      out[i] = v[i] / n;
    }
    return out;
  }

  static double _halfToFloat(int h) {
    final sign = (h & 0x8000) != 0 ? -1.0 : 1.0;
    final exp = (h >> 10) & 0x1f;
    final frac = h & 0x3ff;
    if (exp == 0) {
      return sign * math.pow(2, -14).toDouble() * (frac / 1024);
    }
    if (exp == 31) return frac == 0 ? sign * double.infinity : double.nan;
    return sign * math.pow(2, exp - 15).toDouble() * (1 + frac / 1024);
  }
}
