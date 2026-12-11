// Uji inti Gyro (tanpa UI): otak perintah, entitas, sidik suara, model suara.
// Jalankan: flutter test test/gyro_core_test.dart
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_agent.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_drafts.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_eleven.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_live_voice.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_speech.dart';
import 'package:itlg_mobile/features/gyro/agent/gyro_speech.dart';
import 'package:itlg_mobile/features/gyro/brain/gyro_brain.dart';
import 'package:itlg_mobile/features/gyro/brain/gyro_entities.dart';
import 'package:itlg_mobile/features/gyro/brain/gyro_intent_model.dart';
import 'package:itlg_mobile/features/gyro/brain/gyro_match.dart';
import 'package:itlg_mobile/features/gyro/voice/gyro_voice_engine.dart';
import 'package:itlg_mobile/features/gyro/voice/gyro_voiceprints.dart';

void main() {
  late GyroBrain brain;
  const courses = [
    GyroCourseRef('pemob', 'Pemrograman Mobile'),
    GyroCourseRef('basdat', 'Basis Data'),
    GyroCourseRef('desain', 'Desain Interaksi'),
  ];

  setUpAll(() {
    brain = GyroBrain(GyroIntentModel.fromJson(File('assets/gyro/brain/intent_model.json').readAsStringSync()));
  });

  group('Otak Gyro', () {
    final cases = <(String, String, String)>[
      ('praktikan', 'jadwal praktikum besok', 'p_jadwal'),
      ('praktikan', 'kapan deadline tugas pemob', 'p_deadline'),
      ('praktikan', 'aku mau absen sekarang', 'p_presensi'),
      ('praktikan', 'nilai rata rata aku berapa', 'p_nilai'),
      ('praktikan', 'mouse di pc 7 rusak', 'p_lapor_rusak'),
      ('aslab', 'jadwal ngajar hari kamis', 'a_jadwal_mengajar'),
      ('aslab', 'tutup sesi presensinya', 'a_akhiri_sesi'),
      // kata gaul "bikinkan" + salah dengar "jodoh"/"resensi" dari pengenal suara
      ('aslab', 'halo jodoh bisakah kamu bikinkan resensi untuk desain interaksi praktikan saya', 'a_buat_sesi'),
      ('aslab', 'bikinkan presensi desain interaksi', 'a_buat_sesi'),
      ('aslab', 'halo zero bisakah kamu bikinkan absensi untuk praktikum desain interaksi pertemuan kelima', 'a_buat_sesi'),
      ('aslab', 'ada izin praktikan yang menunggu', 'a_persetujuan_izin'),
      ('laboran', 'berapa laporan kerusakan baru', 'l_laporan_kerusakan'),
      ('laboran', 'buka laporan lk 0012', 'l_buka_laporan'),
      ('dosen', 'mahasiswa yang nilainya rendah siapa saja', 'd_peringatan'),
      ('dosen', 'unduh laporan kehadiran pdf', 'd_laporan'),
      ('dosen', 'halo gyro', 'sapa'),
      ('praktikan', 'iya lanjutkan', 'ya'),
      // perintah suara & spesifik
      ('praktikan', 'lihat absen yang sedang terbuka', 'p_presensi'),
      ('praktikan', 'halo jero disini aku mau lihat apakah ada absen di hari ini', 'p_presensi'),
      ('praktikan', 'ada absen hari ini gak', 'p_presensi'),
      ('praktikan', 'bukan saya mau masuk ke halaman nilainya', 'p_nilai'),
      ('praktikan', 'bisakah kamu ngambil nilai saya', 'p_nilai'),
      ('praktikan', 'masuk ke halaman jadwal', 'p_jadwal'),
      ('praktikan', 'eh gyro absen yang lagi buka', 'p_presensi'),
      ('praktikan', 'liat rekap absen aku', 'p_rekap_hadir'),
      ('praktikan', 'cari tugas implementasi state manajemen yang belum dikumpulkan', 'p_deadline'),
      ('praktikan', 'anu tolong kumpulin tugas pemop', 'p_kumpul_tugas'),
      ('praktikan', 'jairo ada pengumuman baru gak', 'p_pengumuman'),
      ('laboran', 'buka laporan monitor mati meja 5', 'l_buka_laporan'),
      ('dosen', 'gimana kondisi mahasiswa budi santoso', 'd_peringatan'),
    ];
    for (final (role, text, want) in cases) {
      test('[$role] "$text" → $want', () {
        final u = brain.understand(text, role: role, courses: courses);
        expect(u.intent, want);
        expect(u.foreignRole, isNull);
      });
    }

    test('fitur peran lain ditolak dengan sopan', () {
      final u = brain.understand('buka sesi presensi pemob pertemuan 6', role: 'praktikan', courses: courses);
      expect(u.foreignRole, 'aslab');
    });

    test('jadwal praktikum boleh ditanyakan semua peran', () {
      final u = brain.understand('jadwal praktikum hari ini', role: 'laboran');
      expect(u.intent, 'p_jadwal');
      expect(u.foreignRole, isNull);
    });
  });

  group('Kalimat panjang & berbelit', () {
    final cases = <(String, String, String)>[
      ('praktikan',
          'eh gyro jadi gini aku tuh dari tadi bingung banget soalnya besok kan ada praktikum, aku mau tahu dong jadwal praktikum aku besok jam berapa aja',
          'p_jadwal'),
      ('praktikan',
          'gyro tolong ya aku kemarin sakit demam jadi nggak bisa masuk, aku mau ngajuin izin sakit buat praktikum pemrograman mobile pertemuan enam',
          'p_izin'),
      ('praktikan',
          'komputer di meja nomor tujuh layarnya kedip kedip terus dari tadi pagi, bisa tolong laporkan kerusakannya ke laboran nggak',
          'p_lapor_rusak'),
      ('aslab',
          'gyro tolong umumkan ke semua praktikan kalau praktikum besok diundur ke lab jaringan tiga jam sepuluh',
          'a_buat_pengumuman'),
      ('aslab',
          'proyektor di lab tiga tidak mau menyala dari tadi, tolong laporkan ke laboran ya biar cepat dibetulin',
          'a_lapor_kendala'),
      ('laboran',
          'tolong laporan LK 0012 itu ubah statusnya jadi sudah selesai diperbaiki ya gyro',
          'l_buka_laporan'),
    ];
    for (final (role, text, want) in cases) {
      test('[$role] ${text.substring(0, 40)}… → $want', () {
        final u = brain.understand(text, role: role, courses: courses);
        expect(u.intent, want);
        expect(u.isLost, false);
      });
    }

    test('dua perintah dalam satu kalimat dipisah', () {
      final u = brain.understand('cek nilai basis data terus habis itu tampilkan jadwal besok',
          role: 'praktikan', courses: courses);
      expect(u.isMulti, true);
      expect(u.parts.map((p) => p.intent).join(','), 'p_nilai,p_jadwal');
      expect(u.parts.first.entities.courseId, 'basdat');
    });

    test('pertanyaan lanjutan memakai konteks sebelumnya', () {
      final first = brain.understand('nilai pemrograman mobile berapa', role: 'praktikan', courses: courses);
      final next = brain.understand('kalau basis data?', role: 'praktikan', courses: courses, previous: first);
      expect(next.intent, 'p_nilai');
      expect(next.entities.courseId, 'basdat');
      expect(next.isFollowUp, true);
    });

    test('perintah samar memberi pilihan, bukan menebak', () {
      final u = brain.understand('yang itu tuh', role: 'praktikan', courses: courses);
      expect(u.intent == 'p_jadwal' && u.isConfident, false);
    });
  });

  group('Draf isian form', () {
    test('pengumuman perubahan jadwal', () {
      final d = GyroDrafts.announcement(
          'gyro tolong umumkan ke semua praktikan kalau praktikum besok diundur ke lab jaringan tiga jam sepuluh');
      expect(d.kategori, 0);
      expect(d.judul, 'Perubahan Jadwal Praktikum');
      expect(d.isi.contains('diundur'), true);
    });
    test('kategori kerusakan & kendala', () {
      expect(GyroDrafts.damageCategory('mouse di pc 7 rusak'), 1);
      expect(GyroDrafts.damageCategory('internet di lab mati'), 2);
      expect(GyroDrafts.labIssueCategory('proyektor tidak menyala'), 1);
      expect(GyroDrafts.labIssueCategory('ac di lab bocor'), 2);
    });
    test('alasan izin memenuhi minimal 10 huruf', () {
      final a = GyroDrafts.leaveReason('ajukan izin', sick: false, course: 'Basis Data', meeting: 5);
      expect(a.length >= 10, true);
      expect(a.contains('Basis Data'), true);
    });
  });

  group('Entitas', () {
    final senin = DateTime(2026, 12, 7);
    test('hari relatif', () {
      expect(GyroEntityExtractor.extract('jadwal besok', now: senin).dayIndex, 1);
      expect(GyroEntityExtractor.extract('jadwal hari ini', now: senin).dayIndex, 0);
      expect(GyroEntityExtractor.extract('jadwal kamis', now: senin).dayIndex, 3);
    });
    test('angka kata & kursus', () {
      final e = GyroEntityExtractor.extract('kuis basdat pertemuan lima', courses: courses);
      expect(e.meeting, 5);
      expect(e.courseId, 'basdat');
    });
    test('meja, lab, kode laporan', () {
      final e = GyroEntityExtractor.extract('pc dua belas rusak di lab jaringan 3', courses: courses);
      expect(e.desk, 12);
      expect(e.labNumber, 3);
      expect(e.courseId, isNull);
      expect(GyroEntityExtractor.extract('buka laporan lk 12').ticketCode, 'LK-0012');
    });
  });

  group('Sidik suara', () {
    test('setiap anggota tim mengenali sampelnya sendiri', () {
      final book = GyroVoiceprintBook.fromAssetJson(File('assets/gyro/voice/voiceprints.json').readAsStringSync());
      expect(book.persons.map((p) => p.id), containsAll(['andre', 'abbil', 'daniele', 'reagan', 'yeremia']));
      for (final p in book.persons) {
        final m = book.identify(p.sampleEmbeddings.first);
        expect(m.person?.id, p.id, reason: 'sampel ${p.id}');
      }
      expect(book.ownerOf('241402105')?.id, 'andre');
      expect(book.ownerOf('198705122015041002')?.call, 'Pak Daniele');
    });

    test('latihan lokal tersimpan & termuat ulang', () {
      final book = GyroVoiceprintBook.fromAssetJson(File('assets/gyro/voice/voiceprints.json').readAsStringSync());
      final p = book.ensureAccountPerson(identifier: '999', name: 'Uji Coba', role: 'praktikan');
      book.addLocal(p.id, book.byId('reagan')!.sampleEmbeddings.first);
      final json = book.exportLocal();
      final again = GyroVoiceprintBook.fromAssetJson(File('assets/gyro/voice/voiceprints.json').readAsStringSync())
        ..importLocal(json);
      expect(again.ownerOf('999')?.localEmbeddings.length, 1);
    });
  });

  group('Model suara', () {
    late GyroVoiceModel model;
    setUpAll(() {
      model = GyroVoiceModel.fromBytes(
        File('assets/gyro/voice/voice_model.json').readAsStringSync(),
        File('assets/gyro/voice/ge2e_f16.bin').readAsBytesSync(),
      );
    });

    test('hening tidak menghasilkan sidik suara', () {
      expect(model.embedPcm(Int16List(16000 * 2)), isNull);
    });

    test('suara sintetis menghasilkan vektor ternormalisasi', () {
      final rnd = math.Random(1);
      final pcm = Int16List(16000 * 3);
      for (var i = 0; i < pcm.length; i++) {
        final t = i / 16000;
        final env = 0.5 + 0.5 * math.sin(2 * math.pi * 3 * t);
        pcm[i] = ((math.sin(2 * math.pi * 180 * t) * 0.4 + (rnd.nextDouble() - 0.5) * 0.05) * env * 32767).round();
      }
      final e = model.embedPcm(pcm);
      expect(e, isNotNull);
      var n = 0.0;
      for (final v in e!) {
        n += v * v;
      }
      expect(n, closeTo(1.0, 1e-3));
    });
  });

  group('Pencarian judul spesifik', () {
    const tugas = [
      'Implementasi State Management',
      'Tugas Regresi Linear',
      'Widget dan Layout',
      'Implementasi Navigasi dan Routing',
      'Klasifikasi dengan Decision Tree',
    ];
    String? pick(String text, [List<String> items = tugas]) =>
        GyroMatch.find<String>(text, items, (t) => [t]).best?.item;

    final cases = <(String, String?)>[
      ('cari tugas implementasi state manajemen yang belum dikumpulkan', 'Implementasi State Management'),
      ('kumpulin tugas implementasi state management', 'Implementasi State Management'),
      ('buka tugas state management', 'Implementasi State Management'),
      ('tugas stet manajemen udah dikumpul belum', 'Implementasi State Management'),
      ('kumpulkan tugas regresi', 'Tugas Regresi Linear'),
      ('tugas regression linear deadline kapan', 'Tugas Regresi Linear'),
      ('buka materi widget dan layout', 'Widget dan Layout'),
      ('tugas navigasi', 'Implementasi Navigasi dan Routing'),
      ('kerjakan tugas decision tree', 'Klasifikasi dengan Decision Tree'),
      // tanpa judul → jangan menebak
      ('Oke sekarang kamu cari tugas yang sedang berjalan sekarang', null),
      ('kumpulkan tugas', null),
      ('aku mau ngumpulin tugas yang belum', null),
      ('cari tugas implementasi', null),
    ];
    for (final (text, want) in cases) {
      test('"$text" → ${want ?? '(tidak ada)'}', () => expect(pick(text), want));
    }

    test('judul sama di dua praktikum → ditanyakan, bukan ditebak', () {
      final r = GyroMatch.find<(String, String)>(
        'kumpulkan tugas state management',
        const [('Pemrograman Mobile', 'State Management'), ('Pemrograman Web', 'State Management')],
        (x) => [x.$2],
      );
      expect(r.best, isNull);
      expect(r.isAmbiguous, isTrue);
    });

    test('nama praktikum yang disebut tidak dihitung sebagai judul', () {
      final r = GyroMatch.find<String>(
        'kumpulkan tugas basis data',
        const ['Normalisasi Basis Data', 'Query Join'],
        (t) => [t],
        ignore: 'Basis Data',
      );
      expect(r.best, isNull);
    });

    test('laporan kerusakan dicari dari judulnya', () {
      expect(
        pick('buka laporan monitor mati', const ['Monitor mati total', 'Keyboard tidak berfungsi', 'Jaringan putus']),
        'Monitor mati total',
      );
    });
  });

  group('Permintaan halaman & praktikum spesifik', () {
    test('kalimat minta masuk halaman dikenali', () {
      for (final t in [
        'bukan saya mau masuk ke halaman nilainya',
        'buka halaman jadwal',
        'bawa saya ke presensi',
        'pindah ke menu nilai',
      ]) {
        expect(GyroAgent.wantsPage(t), isTrue, reason: t);
      }
      for (final t in ['nilai saya berapa', 'ada laporan masuk hari ini', 'jadwal besok']) {
        expect(GyroAgent.wantsPage(t), isFalse, reason: t);
      }
    });

    test('judul jejak memakai nama halaman, bukan label tombol', () {
      expect(GyroAgent.traceLabel('Lihat di Beranda'), 'Beranda');
      expect(GyroAgent.traceLabel('Buka Nilai'), 'Nilai');
      expect(GyroAgent.traceLabel('Lihat Meja Kamu'), 'Meja Kamu');
      expect(GyroAgent.traceLabel('Jadwal Praktikum'), 'Jadwal Praktikum');
    });

    test('nama praktikum salah dengar tetap dikenali', () {
      const list = [
        GyroCourseRef('pemob', 'Pemrograman Mobile'),
        GyroCourseRef('ml', 'Machine Learning'),
        GyroCourseRef('adj', 'Analisis Desain Jaringan'),
        GyroCourseRef('di', 'Desain Interaksi'),
      ];
      expect(GyroEntityExtractor.extract('nilai mesin lerning saya', courses: list).courseId, 'ml');
      expect(GyroEntityExtractor.extract('nilai praktikum pemrograman mobil', courses: list).courseId, 'pemob');
      expect(GyroEntityExtractor.extract('nilai saya berapa', courses: list).courseId, isNull);
      expect(GyroEntityExtractor.extract('nilai desain saya', courses: list).courseId, isNull);
      expect(GyroEntityExtractor.extract('nilai desain interaksi', courses: list).courseId, 'di');
      expect(GyroEntityExtractor.extract('nilai jaringan', courses: list).courseId, 'adj');
    });
  });

  group('Prosodi & bahasa lisan Gyro', () {
    test('jam, skor, singkatan, dan emoji dinormalisasi jadi bahasa lisan', () {
      final spoken = GyroProsody.humanize(
        'Sen, 08:00–09:40 WIB • Pemob di Lab Jaringan 1 (Nilai 88 / 100) 😄',
      );
      expect(spoken.contains('Senin'), true);
      expect(spoken.contains('jam 8 pagi sampai 9 lewat 40'), true);
      expect(spoken.contains('Pemrograman Mobile'), true);
      expect(spoken.contains('88 dari 100'), true);
      expect(spoken.contains('😄'), false);
    });

    test('klausa dipisah dengan variasi pitch ekspresif dan jeda napas', () {
      final clauses = GyroProsody.segment(
        'Yeay! Jadwal kamu hari ini aman. Mau aku bukakan sekalian?',
        style: GyroVoiceStyle.ceriaImut,
        tone: GyroVoiceTone.cheerful,
      );
      expect(clauses.length, 3);
      expect(clauses.first.pitch > clauses[1].pitch, true);
      expect(clauses.first.pauseAfterMs > 0, true);
      expect(clauses.last.pauseAfterMs, 0);
    });
  });

  group('Suara: sambung segmen & teks ElevenLabs', () {
    test('segmen dengar disambung tanpa kata dobel', () {
      expect(GyroEars.joinSegments('', 'lihat absen'), 'lihat absen');
      expect(GyroEars.joinSegments('lihat absen', 'absen hari ini'), 'lihat absen hari ini');
      expect(GyroEars.joinSegments('lihat absen hari ini', 'hari ini'), 'lihat absen hari ini');
      expect(GyroEars.joinSegments('buka tugas', 'state management'), 'buka tugas state management');
    });

    test('klip ElevenLabs dipilih per kalimat, nama dibuang', () {
      final data = jsonDecode(File('assets/gyro/voice_lines/lines.json').readAsStringSync());
      final map = {for (final e in data['lines'] as List) e['text'] as String: e['id'] as String};
      final fillers = [for (final f in data['fillers'] as List) map[f]!];
      final v = GyroElevenVoice.instance
        ..debugSetClips(map, fillers)
        ..userNames = ['Andre'];
      final greet = v.plan('Halo Andre! Aku Gyro, mau aku bantu apa hari ini?')!;
      expect(greet.length, 2);
      expect(greet.any(fillers.contains), isFalse);
      final data2 = v.plan('Rata-rata nilai Pemrograman Mobile kamu 88,3 dari 4 modul yang sudah dinilai.')!;
      expect(data2.length, 1);
      expect(fillers.contains(data2.single), isTrue);
      expect(v.plan('Belum ada sesi presensi yang dibuka asisten.'), hasLength(1));
    });

    test('kalimat berisi data/nama diucapkan langsung, kalimat tetap pakai klip', () {
      final data = jsonDecode(File('assets/gyro/voice_lines/lines.json').readAsStringSync());
      final map = {for (final e in data['lines'] as List) e['text'] as String: e['id'] as String};
      final fillers = [for (final f in data['fillers'] as List) map[f]!];
      final v = GyroElevenVoice.instance
        ..debugSetClips(map, fillers)
        ..userNames = ['Andre'];

      // "Halo Andre!" menyebut nama → langsung (cadangan: klip "Halo!")
      final greet = v.planParts('Halo Andre! Aku Gyro, mau aku bantu apa hari ini?', live: true)!;
      expect(greet.first.live, 'Halo Andre!');
      expect(greet.first.fallback, isNotNull);
      expect(greet[1].clip, isNotNull);

      // kalimat data → langsung, cadangan kalimat umum
      const nilai = 'Rata-rata nilai Pemrograman Mobile kamu 88,3 dari 4 modul yang sudah dinilai.';
      final d = v.planParts(nilai, live: true)!.single;
      expect(d.live, nilai);
      expect(fillers.contains(d.fallback), isTrue);

      // tanpa suara langsung → sama seperti sebelumnya
      expect(v.planParts(nilai, live: false)!.single.clip, isIn(fillers));
      expect(v.planParts('Belum ada sesi presensi yang dibuka asisten.', live: true)!.single.clip, isNotNull);

      // batas per jawaban: paling banyak 4 kalimat langsung
      final banyak = List.generate(6, (i) => 'Modul ${i + 1} nilainya ${80 + i}.').join(' ');
      final parts = v.planParts(banyak, live: true)!;
      expect(parts.where((p) => p.live != null).length, 4);
    });

    test('permintaan suara langsung selalu selesai (tidak menunggu dirinya sendiri)', () async {
      // Tanpa Supabase (tes) → null, tapi harus SELESAI; dulu macet selamanya
      // sehingga Gyro tertahan di "Menjawab".
      final f = await GyroLiveVoice.instance
          .fetch('Kalimat uji suara langsung.')
          .timeout(const Duration(seconds: 5));
      expect(f, isNull);
      // permintaan kedua untuk kalimat yang sama juga selesai
      expect(
        await GyroLiveVoice.instance.fetch('Kalimat uji suara langsung.').timeout(const Duration(seconds: 5)),
        isNull,
      );
    });
  });
}
