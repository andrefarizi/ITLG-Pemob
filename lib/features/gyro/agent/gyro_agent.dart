// Agen Gyro: memahami perintah, menjalankan fitur sesuai peran, dan menjaga
// aksi yang mengubah data lewat konfirmasi + pengecekan suara pemilik akun.
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../../core/services/notification_sync_service.dart';
import '../../../core/utils/constants.dart';
import '../../auth/auth_controller.dart';
import '../brain/gyro_brain.dart';
import '../brain/gyro_text.dart';
import '../voice/gyro_voiceprints.dart';
import 'gyro_assets.dart';
import 'gyro_common.dart';
import 'gyro_host.dart';
import 'gyro_types.dart';

class GyroAgent {
  GyroPendingAction? pending;
  VoiceMatch? voice;
  final math.Random _rnd = math.Random();

  /// Konteks percakapan untuk pertanyaan lanjutan ("kalau basdat?").
  GyroUnderstanding? _last;
  DateTime? _lastAt;

  /// Pemahaman yang sedang menunggu klarifikasi pengguna.
  GyroUnderstanding? _clarifyBase;

  GyroRoleAdapter? get adapter => GyroHost.instance.adapter;

  String get role {
    final a = adapter;
    if (a != null) return a.role;
    return AuthController.instance.currentRole.name;
  }

  String get roleLabel => AuthController.instance.currentRole.displayName;

  /// Nama sapaan dari akun yang login ("Pak Daniele", "Andre").
  String get callName {
    final owner = GyroAssets.instance.bookIfReady?.ownerOf(
      AuthController.instance.userIdentifier,
    );
    if (owner != null) return owner.call;
    final name = AuthController.instance.userName.trim();
    if (name.isEmpty) return 'kamu';
    final parts = name
        .replaceAll(RegExp(r'^(dr|ir|prof)\.?\s+', caseSensitive: false), '')
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty && !p.endsWith('.'))
        .toList();
    final first = parts.isEmpty ? name : parts.first.replaceAll(',', '');
    return role == 'dosen' ? 'Pak $first' : first;
  }

  /// Suara yang dikenali adalah orang lain (bukan pemilik akun) dengan yakin.
  bool get voiceIsSomeoneElse {
    final v = voice;
    if (v == null || !v.isConfident || v.person == null) return false;
    return !v.person!.ownsAccount(AuthController.instance.userIdentifier);
  }

  bool get voiceIsOwner {
    final v = voice;
    if (v == null || v.person == null || !v.isConfident) return false;
    return v.person!.ownsAccount(AuthController.instance.userIdentifier);
  }

  List<String> get starterSuggestions =>
      adapter?.starterSuggestions ??
      const ['Apa yang bisa kamu lakukan?', 'Jam berapa sekarang?'];

  /// Sapaan setelah suara dikenali.
  GyroReply greetVoice(VoiceMatch m) {
    final p = m.person;
    final account = AuthController.instance.userIdentifier;
    // Tidak dikenali atau belum yakin: cukup beri tahu singkat, tanpa
    // menyebut suaranya mirip siapa.
    if (p == null || !m.isConfident) {
      return GyroReply(
        'Suara tidak dikenali, tapi aku tetap bantu ya. Mau apa?',
        speech: 'Suara tidak dikenali, tapi aku tetap bantu ya.',
        suggestions: ['Latih suaraku', ...starterSuggestions.take(2)],
      );
    }
    if (p.ownsAccount(account)) {
      final g = GyroCommon.greetingByTime();
      return GyroReply(
        '$g, ${p.call}! Suaramu aku kenali (${m.percent}%). Mau aku bantu apa?',
        speech: '$g, ${p.call}! Mau aku bantu apa?',
        happy: true,
        suggestions: starterSuggestions,
      );
    }
    final roleText = p.role == null
        ? 'anggota tim ITLG'
        : 'pemilik akun ${_roleLabel(p.role!)}';
    return GyroReply(
      'Halo ${p.call}! Aku kenali suaramu ($roleText), tapi yang login sekarang akun '
      '${AuthController.instance.userName}. Aku tetap bisa menjawab pertanyaan, '
      'tapi aksi yang mengubah data aku kunci ya.',
      speech:
          'Halo ${p.call}! Tapi yang login sekarang akun orang lain, jadi aksi yang mengubah data aku kunci ya.',
      suggestions: starterSuggestions,
    );
  }

  static String _roleLabel(String role) => switch (role) {
    'praktikan' => 'Praktikan',
    'aslab' => 'Asisten Lab',
    'laboran' => 'Laboran',
    'dosen' => 'Dosen',
    _ => role,
  };

  String _pick(List<String> options) => options[_rnd.nextInt(options.length)];

  /// Proses satu kalimat dari pengguna (pendek, panjang, atau berisi
  /// beberapa perintah sekaligus).
  Future<GyroReply> handle(String text, BuildContext context) async {
    final GyroBrain brain;
    try {
      brain = await GyroAssets.instance.brain();
    } catch (_) {
      return const GyroReply(
        'Otakku belum siap dimuat. Coba tutup lalu buka Gyro lagi ya.',
      );
    }
    final a = adapter;
    final prevAt = _lastAt;
    final previous =
        prevAt != null &&
            DateTime.now().difference(prevAt) < const Duration(minutes: 3)
        ? _last
        : null;
    final u = brain.understand(
      text,
      role: role,
      courses: a?.courses ?? const [],
      previous: previous,
    );

    // Sedang menunggu konfirmasi?
    final p = pending;
    if (p != null) {
      if (u.intent == 'ya') return confirmPending();
      if (u.intent == 'tidak' || u.intent == 'batal') {
        pending = null;
        return const GyroReply(
          'Oke, aku batalkan.',
          suggestions: ['Apa yang bisa kamu lakukan?'],
        );
      }
      pending = null; // perintah baru → konfirmasi lama dianggap batal
    }

    // Sedang menunggu jawaban klarifikasi ("yang kedua", "nilai", dst.)?
    final base = _clarifyBase;
    _clarifyBase = null;
    if (base != null) {
      final picked = _pickChoice(text, u, base.clarify, brain);
      if (picked != null) {
        if (!context.mounted) return const GyroReply('');
        return _dispatch(base.forced(picked, role), context, brain);
      }
    }

    // Ucapan terpotong / belum jelas ("lihat", "buka yang") → tanya dulu,
    // jangan menebak halaman.
    final bare = _bareVerb(text);
    if (bare != null) {
      return GyroReply(
        'Mau $bare apa? Sebutkan lengkap ya, misalnya "$bare jadwal hari ini".',
        suggestions: starterSuggestions,
        emote: 'confused',
      );
    }

    if (u.isMulti) {
      if (!context.mounted) return const GyroReply('');
      return _handleMulti(u, context, brain);
    }
    if (u.foreignRole != null) {
      return GyroReply(
        'Itu fitur untuk ${_roleLabel(u.foreignRole!)}. Kamu sedang login sebagai $roleLabel, '
        'jadi aku belum bisa menjalankannya.',
        suggestions: starterSuggestions,
        emote: 'shy',
      );
    }
    if (u.needsClarification) {
      _clarifyBase = u;
      final opts = [for (final i in u.clarify) GyroChoice(brain.display(i), i)];
      final names = opts.map((o) => '"${o.label}"').toList();
      final list = names.length <= 2
          ? names.join(' atau ')
          : '${names.sublist(0, names.length - 1).join(', ')}, atau ${names.last}';
      return GyroReply(
        'Biar tepat, maksudmu $list?',
        speech:
            'Biar tepat, maksudmu ${opts.map((o) => o.label).join(', atau ')}?',
        choices: opts,
        emote: 'confused',
      );
    }
    if (u.outOfScope) {
      return GyroReply(
        'Maaf, pertanyaan itu di luar kemampuanku. Aku hanya bisa membantu '
        'urusan praktikum di ITLG Mobile, misalnya jadwal, nilai, presensi, '
        'atau tugas.',
        suggestions: starterSuggestions,
        emote: 'shy',
      );
    }
    if (u.isLost) {
      return GyroReply(
        _pick([
          'Maaf, aku belum paham maksudnya. Bisa diulang dengan kata lain?',
          'Hmm, aku belum menangkap maksudmu. Coba sebut fiturnya, misalnya "jadwal hari ini".',
        ]),
        suggestions: starterSuggestions,
        emote: 'confused',
      );
    }
    if (!context.mounted) return const GyroReply('');
    return _dispatch(u, context, brain);
  }

  static const Set<String> _bareVerbs = {
    'lihat',
    'buka',
    'cari',
    'cek',
    'tampilkan',
    'tunjukkan',
    'periksa',
    'kasih',
    'bantu',
  };
  static const Set<String> _bareFiller = {
    'gyro',
    'tolong',
    'coba',
    'dong',
    'ya',
    'aku',
    'saya',
    'mau',
    'eh',
    'ehm',
    'emm',
    'eee',
    'hmm',
    'anu',
    'sih',
    'deh',
    'nih',
    'yang',
    'itu',
    'ini',
    'kan',
    'dulu',
    'apa',
    'oke',
    'ok',
    'nah',
    'terus',
    'lalu',
    'sekarang',
  };

  /// Kata kerja tanpa objek ("lihat", "buka yang") → kata kerjanya, selain itu null.
  static String? _bareVerb(String text) {
    final toks = gyroNormalize(text)
        .split(' ')
        .where((t) => t.isNotEmpty && !_bareFiller.contains(t))
        .toList();
    if (toks.isEmpty || !toks.every(_bareVerbs.contains)) return null;
    return toks.first;
  }

  /// Pengguna memilih salah satu opsi klarifikasi.
  Future<GyroReply> choose(String intent, BuildContext context) async {
    final base = _clarifyBase;
    _clarifyBase = null;
    final GyroBrain brain;
    try {
      brain = await GyroAssets.instance.brain();
    } catch (_) {
      return const GyroReply('Otakku belum siap dimuat.');
    }
    if (base == null || !context.mounted) {
      return const GyroReply(
        'Pilihan itu sudah kedaluwarsa. Ulangi perintahnya ya.',
      );
    }
    return _dispatch(base.forced(intent, role), context, brain);
  }

  Future<GyroReply> _dispatch(
    GyroUnderstanding u,
    BuildContext context,
    GyroBrain brain,
  ) async {
    final r = await _resolve(u, context);
    if (!brain.model.filler.contains(u.intent)) {
      _last = u;
      _lastAt = DateTime.now();
    }
    return _remember(_autoTrace(r, u, brain));
  }

  Future<GyroReply> _resolve(GyroUnderstanding u, BuildContext context) async {
    final shared = await _shared(u, context);
    if (shared != null) return shared;
    final a = adapter;
    if (a == null) {
      return const GyroReply(
        'Buka Gyro dari halaman utama peranmu dulu ya, supaya aku bisa membuka fiturnya.',
      );
    }
    if (!context.mounted) return const GyroReply('');
    final r = await a.handle(
      GyroRequest(
        understanding: u,
        context: context,
        voice: voice,
        callName: callName,
      ),
    );
    if (r == null) {
      return GyroReply(
        'Aku paham maksudmu, tapi fitur itu belum bisa aku jalankan dari sini.',
        suggestions: starterSuggestions,
      );
    }
    // "masuk ke halaman nilai", "buka halaman jadwal", "pindah ke presensi":
    // pengguna ingin dibawa ke halamannya, bukan hanya diberi ringkasan.
    if (r.navigate != null &&
        !r.autoNavigate &&
        r.pending == null &&
        wantsPage(u.text)) {
      return r.withAutoNavigate();
    }
    return r;
  }

  static final RegExp _pageAsk = RegExp(
    r'\b(masuk ke|pindah ke|pergi ke|arahkan ke|bawa (aku|saya|gue) ke|ajak (aku|saya) ke'
    r'|ke (halaman|menu|tab|laman|page)'
    r'|(buka|bukain|bukakan|tampilkan|lihat|liat) (halaman|menu|tab|laman|page)'
    r'|halaman\w*|go to|open (the )?page)\b',
  );

  /// Kalimat yang meminta dibukakan sebuah halaman, bukan sekadar info.
  static bool wantsPage(String text) => _pageAsk.hasMatch(gyroNormalize(text));

  /// Beberapa perintah dalam satu kalimat → dijalankan berurutan.
  Future<GyroReply> _handleMulti(
    GyroUnderstanding u,
    BuildContext context,
    GyroBrain brain,
  ) async {
    final replies = <GyroReply>[];
    var stoppedAt = -1;
    for (var i = 0; i < u.parts.length; i++) {
      if (!context.mounted) break;
      final part = u.parts[i];
      final r = _autoTrace(await _resolve(part, context), part, brain);
      replies.add(r);
      if (r.pending != null) {
        stoppedAt = i;
        break;
      }
    }
    _last = u.parts.last;
    _lastAt = DateTime.now();
    if (replies.isEmpty) return const GyroReply('');
    final texts = <String>[];
    for (var i = 0; i < replies.length; i++) {
      texts.add('${i + 1}. ${replies[i].text}');
    }
    if (stoppedAt >= 0 && stoppedAt < u.parts.length - 1) {
      final rest = u.parts
          .skip(stoppedAt + 1)
          .map((p) => brain.display(p.intent))
          .join(', ');
      texts.add('Setelah ini dikonfirmasi, minta lagi: $rest.');
    }
    GyroReply? nav;
    for (final r in replies.reversed) {
      if (r.navigate != null) {
        nav = r;
        break;
      }
    }
    final pend = replies.last.pending;
    final navTrace = nav?.trace;
    final changes = <GyroChange>[
      for (final r in replies)
        if (r.trace != null) ...r.trace!.changes,
    ];
    return _remember(
      GyroReply(
        'Aku kerjakan ${replies.length} perintah sekaligus:\n${texts.join('\n')}',
        speech: replies.map((r) => r.spoken).join('. Lalu, '),
        cards: [for (final r in replies) ...r.cards],
        navigate: nav?.navigate,
        navigateLabel: nav?.navigateLabel,
        autoNavigate: pend == null && (nav?.autoNavigate ?? false),
        pending: pend,
        trace: navTrace == null
            ? null
            : GyroTrace(
                kind: navTrace.kind,
                title: navTrace.title,
                subtitle: 'Dari ${replies.length} perintah dalam satu kalimat',
                changes: changes,
              ),
      ),
    );
  }

  /// Jejak otomatis untuk navigasi: cukup judul singkat apa yang dibuka Gyro
  /// (tanpa mengulang perintah pengguna atau rincian konteks).
  GyroReply _autoTrace(GyroReply r, GyroUnderstanding u, GyroBrain brain) {
    if (r.trace != null || r.navigate == null) return r;
    return r.withTrace(
      GyroTrace(
        kind: 'buka',
        title:
            'Gyro membuka ${traceLabel(r.navigateLabel ?? brain.display(u.intent))}',
      ),
    );
  }

  /// Label tombol jadi nama halaman: "Lihat di Beranda" → "Beranda",
  /// "Buka Nilai" → "Nilai".
  static String traceLabel(String label) {
    final t = label.replaceFirst(
      RegExp(r'^(lihat|buka)\s+(di\s+)?', caseSensitive: false),
      '',
    );
    return t.isEmpty ? label : t;
  }

  GyroReply _remember(GyroReply r) {
    if (r.pending != null) pending = r.pending;
    return r;
  }

  /// Jalankan aksi yang menunggu konfirmasi (dari tombol atau ucapan "ya").
  Future<GyroReply> confirmPending() async {
    final p = pending;
    pending = null;
    if (p == null) return const GyroReply('Tidak ada yang perlu dikonfirmasi.');
    if (p.requireOwnerVoice && voiceIsSomeoneElse) {
      return GyroReply(
        'Maaf, suara ini dikenali sebagai ${voice!.person!.call}, bukan pemilik akun. '
        'Aksi "${p.title}" aku tolak demi keamanan.',
      );
    }
    try {
      return await p.run();
    } catch (e) {
      return GyroReply('Gagal menjalankan "${p.title}": ${_friendlyError(e)}');
    }
  }

  void cancelPending() => pending = null;

  static String _friendlyError(Object e) {
    final s = e.toString();
    if (s.startsWith('Bad state: ')) return s.substring(11);
    if (s.contains('SocketException') || s.contains('Failed host lookup')) {
      return 'koneksi internet bermasalah.';
    }
    return 'terjadi kesalahan. Coba lagi sebentar lagi.';
  }

  Future<GyroReply?> _shared(GyroUnderstanding u, BuildContext context) async {
    final a = adapter;
    final name = callName;
    switch (u.intent) {
      case 'sapa':
        return GyroReply(
          _pick([
            '${GyroCommon.greetingByTime()}, $name! Ada yang bisa aku bantu?',
            'Halo $name! Aku siap bantu nih. Mau cek apa hari ini?',
            'Hai $name! Gyro di sini, tinggal bilang aja mau dibantu apa ya!',
          ]),
          happy: true,
          suggestions: starterSuggestions,
        );
      case 'terima_kasih':
        return GyroReply(
          _pick([
            'Hehe, sama-sama $name! Semangat terus ya!',
            'Siap, senang banget bisa bantu kamu!',
            'Sama-sama! Panggil aku lagi kapan aja ya!',
          ]),
          happy: true,
        );
      case 'bantuan':
        return GyroReply(
          'Aku bisa ${a?.capabilitySummary ?? 'membantu fitur ITLG Mobile'}. '
          'Kamu bisa mengetik atau menekan tombol mikrofon lalu bicara.',
          speech:
              'Aku bisa ${a?.capabilitySummary ?? 'membantu fitur ITLG Mobile'}. '
              'Tekan tombol mikrofon lalu bicara saja.',
          suggestions: starterSuggestions,
        );
      case 'siapa_aku':
        final acc = AuthController.instance;
        final v = voice;
        final base =
            'Kamu login sebagai ${acc.userName} (${acc.currentRole.displayName}, ${acc.userIdentifier}).';
        if (v == null) {
          return GyroReply(
            '$base Aku belum mendengar suaramu di sesi ini. Tekan mikrofon dan sebut "Halo Gyro" supaya aku kenali.',
            suggestions: const ['Latih suaraku'],
          );
        }
        if (v.person == null) {
          return GyroReply(
            '$base Suaramu belum aku kenali. Coba "Latih Suaraku" supaya aku hafal.',
            suggestions: const ['Latih suaraku'],
          );
        }
        final match = v.person!.ownsAccount(acc.userIdentifier)
            ? 'Suaramu cocok dengan pemilik akun ini'
            : 'Tapi suaramu aku kenali sebagai ${v.person!.call}, bukan pemilik akun ini';
        return GyroReply('$base $match (keyakinan ${v.percent}%).');
      case 'tentang_gyro':
        return const GyroReply(
          'Aku Gyro, asisten virtual ITLG Mobile. Aku bisa mengenali suara tim, '
          'membuka fitur sesuai peranmu, dan menjawab dari data praktikum secara langsung. '
          'Semua pemrosesan suaraku berjalan di HP ini.',
          speech:
              'Kenalin, aku Gyro! Asisten virtual kamu di ITLG Mobile. '
              'Aku bisa kenali suaramu, bantu cek jadwal, nilai, presensi, dan buka fitur yang kamu butuhin!',
          happy: true,
        );
      case 'waktu':
        final now = DateTime.now();
        return GyroReply(
          'Sekarang ${GyroCommon.dateLabel(now)}, pukul ${GyroCommon.clock(now)} WIB.',
          speech:
              'Sekarang hari ${GyroCommon.dateLabel(now)}, pukul ${GyroCommon.clock(now)} WIB.',
        );
      case 'buka_beranda':
        if (a == null) return null;
        return GyroReply(
          'Aku buka Beranda ya.',
          speech: 'Siap, aku bukakan Beranda sekarang ya!',
          navigate: () async => a.openTab(0),
          navigateLabel: 'Buka Beranda',
          autoNavigate: true,
        );
      case 'buka_profil':
        if (a == null) return null;
        return GyroReply(
          'Membuka Profil.',
          speech: 'Oke, kita buka halaman Profil ya!',
          navigate: () async => a.openTab(4),
          navigateLabel: 'Buka Profil',
          autoNavigate: true,
        );
      case 'buka_notifikasi':
        if (a == null) return null;
        return GyroReply(
          'Membuka Notifikasi.',
          speech: 'Siap, aku bukakan Notifikasi kamu ya!',
          navigate: a.openNotifications,
          navigateLabel: 'Buka Notifikasi',
          autoNavigate: true,
        );
      case 'cek_notifikasi':
        final sync = NotificationSyncService.instance;
        final unread = sync.forRole(role).where((n) => n.unread).toList();
        if (unread.isEmpty) {
          return GyroReply(
            'Tidak ada notifikasi baru. Semua sudah kamu baca.',
            navigate: a?.openNotifications,
            navigateLabel: 'Buka Notifikasi',
          );
        }
        return GyroReply(
          'Ada ${unread.length} notifikasi belum dibaca. Yang terbaru: ${unread.first.title}.',
          cards: [
            GyroCard(
              title: 'Belum Dibaca',
              rows: [
                for (final n in unread.take(4))
                  GyroInfoRow(icon: 'bell', title: n.title, subtitle: n.body),
              ],
            ),
          ],
          navigate: a?.openNotifications,
          navigateLabel: 'Buka Notifikasi',
          suggestions: const ['Tandai semua dibaca'],
        );
      case 'tandai_dibaca':
        final count = NotificationSyncService.instance.unreadCountForRole(role);
        if (count == 0)
          return const GyroReply('Semua notifikasi sudah dibaca kok.');
        return GyroReply(
          'Tandai $count notifikasi sebagai sudah dibaca?',
          pending: GyroPendingAction(
            title: 'Tandai semua dibaca',
            detail: '$count notifikasi akan ditandai sudah dibaca.',
            requireOwnerVoice: false,
            run: () async {
              await NotificationSyncService.instance.markAllRead(role);
              final after = NotificationSyncService.instance.unreadCountForRole(
                role,
              );
              return GyroReply(
                'Beres! Semua notifikasi sudah ditandai dibaca.',
                happy: true,
                navigate: a?.openNotifications,
                navigateLabel: 'Lihat Notifikasi',
                trace: GyroTrace(
                  kind: 'ubah',
                  title: 'Gyro menandai semua notifikasi sudah dibaca',
                  changes: [
                    GyroChange('Belum dibaca', '$after', before: '$count'),
                  ],
                ),
              );
            },
          ),
        );
      case 'ubah_sandi':
        if (a == null) return null;
        return GyroReply(
          'Aku buka halaman Ubah Kata Sandi. Demi keamanan, kata sandi tetap kamu ketik sendiri ya.',
          navigate: a.openChangePassword,
          navigateLabel: 'Ubah Kata Sandi',
          autoNavigate: true,
        );
      case 'keluar_akun':
        return GyroReply(
          'Yakin mau keluar dari akun?',
          pending: GyroPendingAction(
            title: 'Keluar dari akun',
            detail: 'Kamu perlu login lagi untuk masuk.',
            confirmLabel: 'Ya, Keluar',
            requireOwnerVoice: false,
            run: () async => GyroReply(
              'Sampai jumpa, $name!',
              navigate: () => AuthController.instance.logout(),
              autoNavigate: true,
            ),
          ),
        );
      case 'latih_suara':
        return const GyroReply(
          'Ayo latih suaramu supaya aku makin hafal. Aku buka halamannya.',
          openVoiceTraining: true,
        );
      case 'batal':
        return const GyroReply('Oke.', speech: 'Siap, nggak jadi ya.');
      case 'ya':
      case 'tidak':
        return const GyroReply(
          'Tidak ada yang sedang menunggu konfirmasi. Mau aku bantu apa?',
        );
      case 'obrolan':
        return _smallTalk(u.text, name);
      case 'tips_belajar':
        return const GyroReply(
          'Tips dariku:\n1. Baca modul sebelum praktikum.\n2. Catat error yang sering muncul beserta solusinya.\n'
          '3. Cicil tugas, jangan mepet deadline.\n4. Tanyakan ke asisten kalau buntu lebih dari 15 menit.',
          speech:
              'Tips dariku. Satu, baca modul sebelum praktikum. Dua, catat error dan solusinya. '
              'Tiga, cicil tugas jangan mepet deadline. Empat, tanya asisten kalau buntu.',
        );
      case 'p_jadwal':
        if (role == 'praktikan') return null; // ditangani adapter praktikan
        return GyroCommon.schedule(
          u.entities,
          who: role == 'dosen' ? 'Bapak/Ibu' : 'kamu',
          forStudent: false,
        );
      case 'p_pengumuman':
        if (role == 'praktikan') return null;
        return GyroCommon.announcements(courseId: u.entities.courseId);
    }
    return null;
  }

  GyroReply _smallTalk(String text, String name) {
    final t = text.toLowerCase();
    if (t.contains('capek') ||
        t.contains('lelah') ||
        t.contains('sedih') ||
        t.contains('bosan')) {
      return GyroReply(
        _pick([
          'Istirahat sebentar nggak apa-apa, $name. Minum air, tarik napas, lalu lanjut pelan-pelan ya.',
          'Semangat, $name! Satu langkah kecil tetap kemajuan. Aku temani.',
        ]),
      );
    }
    if (t.contains('lompat') || t.contains('joget') || t.contains('nyanyi')) {
      return const GyroReply(
        'Hore! Lihat aku lompat! 🎉',
        speech: 'Hore! Lihat aku lompat!',
        happy: true,
      );
    }
    if (t.contains('lelucon') || t.contains('lucu')) {
      return const GyroReply(
        'Kenapa programmer suka gelap? Karena light mode bikin bug-nya kelihatan. 😄',
        speech:
            'Kenapa programmer suka gelap? Karena light mode bikin bugnya kelihatan.',
        happy: true,
      );
    }
    if (t.contains('kabar'))
      return GyroReply('Aku baik dan siap bantu! Kamu sendiri gimana, $name?');
    if (t.contains('motivasi') || t.contains('semangat')) {
      return const GyroReply(
        'Ilmu yang dicicil tiap hari jauh lebih kuat daripada belajar semalam suntuk. Gas!',
        happy: true,
      );
    }
    return GyroReply(
      _pick([
        'Hehe, makasih sudah ngobrol sama aku, $name!',
        'Aku senang ditemani. Ada fitur yang mau dibuka?',
      ]),
      happy: true,
    );
  }

  /// Cocokkan jawaban lisan dengan opsi klarifikasi: urutan ("yang kedua"),
  /// nama fitur ("nilai"), atau hasil pemahaman yang jatuh ke salah satu opsi.
  String? _pickChoice(
    String text,
    GyroUnderstanding u,
    List<String> options,
    GyroBrain brain,
  ) {
    if (options.isEmpty) return null;
    final t = ' ${gyroNormalize(text)} ';
    const ordinals = <List<String>>[
      [' pertama ', ' satu ', ' 1 ', ' awal '],
      [' kedua ', ' dua ', ' 2 '],
      [' ketiga ', ' tiga ', ' 3 '],
    ];
    if (t.contains(' terakhir ')) return options.last;
    final short = t.trim().split(' ').length <= 4;
    if (short) {
      for (var i = 0; i < options.length && i < ordinals.length; i++) {
        if (ordinals[i].any(t.contains)) return options[i];
      }
    }
    for (final o in options) {
      final label = gyroNormalize(brain.display(o));
      if (label.isNotEmpty && t.contains(' $label ')) return o;
    }
    if (options.contains(u.intent) && u.top.probability >= 0.25)
      return u.intent;
    return null;
  }
}
