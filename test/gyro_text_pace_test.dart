import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_eleven.dart';
import 'package:itlg_mobile/features/gyro/widgets/gyro_text_pace.dart';

const _tick = Duration(milliseconds: 40);

int _run(GyroTextPace p, Duration d) {
  var shown = 0;
  for (var t = Duration.zero; t < d; t += _tick) {
    shown = p.tick(_tick);
  }
  return shown;
}

void main() {
  group('Teks seirama suara', () {
    test('teks menunggu suara mulai, lalu mengikuti durasi kalimat', () {
      final p = GyroTextPace(100);
      // suara (mis. suara langsung) belum mulai → teks belum muncul
      expect(_run(p, const Duration(milliseconds: 1000)), 0);
      // kalimat 1 (separuh teks) berbunyi 2 detik
      p.part(0, 0.5, const Duration(seconds: 2));
      final mid = _run(p, const Duration(milliseconds: 1000));
      expect(mid, inInclusiveRange(20, 35)); // ±setengah dari 50 huruf
      expect(_run(p, const Duration(milliseconds: 1200)), 50);
      // tidak melewati kalimat yang sedang diucapkan
      expect(_run(p, const Duration(milliseconds: 1000)), 50);
      p.part(0.5, 1, const Duration(seconds: 2));
      expect(_run(p, const Duration(milliseconds: 2200)), 100);
    });

    test('suara selesai/mati → sisa teks tampil cepat', () {
      final p = GyroTextPace(200);
      p.finish();
      // 5 huruf / 40 ms seperti ketikan biasa
      expect(_run(p, const Duration(milliseconds: 1600)), 200);
    });

    test('suara tidak kunjung mulai → teks tetap berjalan pelan', () {
      final p = GyroTextPace(100);
      expect(_run(p, const Duration(milliseconds: 2400)), 0);
      final later = _run(p, const Duration(milliseconds: 2000));
      expect(later, greaterThan(0));
      expect(later, lessThan(100));
    });

    test('kalimat panjang dipecah untuk suara langsung', () {
      const long =
          'Ketemu: tugas Tugas 5 : Segmentasi Pelanggan di Machine Learning '
          'pertemuan 5, deadline Batas jam setengah 11 pagi, 15 Okt 2026.';
      final pieces = GyroElevenVoice.chunk(long);
      expect(pieces.length, greaterThan(1));
      expect(pieces.join(' '), long);
      for (final p in pieces) {
        expect(p.length, lessThanOrEqualTo(GyroElevenVoice.chunkOver + 30));
        expect(p.length, greaterThanOrEqualTo(GyroElevenVoice.minChunk));
      }
      // kalimat pendek utuh
      expect(GyroElevenVoice.chunk('Ada 6 tugas belum dikumpulkan.'), [
        'Ada 6 tugas belum dikumpulkan.',
      ]);
    });

    test('potongan kalimat panjang jadi beberapa bagian suara langsung', () {
      final v = GyroElevenVoice.instance;
      v.debugSetClips({'Oke.': 'L1'}, ['F1']);
      const long =
          'Rata-rata nilai Pemrograman Mobile kamu 88,3, Machine Learning 90, '
          'Desain Interaksi 85, dan Basis Data 87 dari semua modul.';
      final parts = v.planParts('Oke. $long', live: true)!;
      final live = parts.where((p) => p.live != null).toList();
      expect(live.length, greaterThan(1));
      expect(live.first.fallback, 'F1'); // cadangan hanya potongan pertama
      expect(live.skip(1).every((p) => p.fallback == null), isTrue);
      expect(parts.last.end, 1.0);
      for (var i = 1; i < parts.length; i++) {
        expect(parts[i].end, greaterThan(parts[i - 1].end));
      }
    });

    test('bagian suara membawa pecahan teks yang sudah terucap', () {
      final v = GyroElevenVoice.instance;
      v.debugSetClips({'Oke.': 'L1', 'Aku cek dulu ya.': 'L2'}, ['F1']);
      final parts = v.planParts('Oke. Aku cek dulu ya.', live: false)!;
      expect(parts.length, 2);
      expect(parts[0].end, closeTo(4 / 20, 0.001));
      expect(parts[1].end, 1.0);
    });
  });
}
