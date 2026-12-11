import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/widgets/itlg_ui.dart';
import '../auth/auth_controller.dart';
import 'agent/gyro_action_log.dart';
import 'agent/gyro_agent.dart';
import 'agent/gyro_assets.dart';
import 'agent/gyro_common.dart';
import 'agent/gyro_eleven.dart';
import 'agent/gyro_speech.dart';
import 'agent/gyro_types.dart';
import 'gyro_latih_suara_page.dart';
import 'gyro_replies.dart';
import 'voice/gyro_voice_service.dart';
import 'widgets/gyro_mascot_view.dart';
import 'widgets/gyro_style.dart';
import 'widgets/gyro_text_pace.dart';
import 'widgets/gyro_trace_overlay.dart';
import 'widgets/gyro_widgets.dart';

/// Halaman asisten virtual Tanya Gyro (mode suara + teks).
class GyroPage extends StatefulWidget {
  /// Langsung mulai mendengarkan saat halaman dibuka.
  final bool startListening;
  const GyroPage({super.key, this.startListening = false});

  @override
  State<GyroPage> createState() => _GyroPageState();
}

class _ChatMessage {
  final bool fromUser;
  String text;
  final GyroReply? reply;
  _ChatMessage({required this.fromUser, required this.text, this.reply});
}

enum _Ear { off, voiceId, command }

class _GyroPageState extends State<GyroPage> with WidgetsBindingObserver {
  final GyroMascotController _mascot = GyroMascotController();
  final GyroAgent _agent = GyroAgent();
  final TextEditingController _input = TextEditingController();
  final FocusNode _focus = FocusNode();
  final ScrollController _scroll = ScrollController();
  final List<_ChatMessage> _messages = [];

  GyroMood _mood = GyroMood.hello;
  String _bubble = GyroReplies.greeting;
  bool _busy = false; // sedang berpikir / menjawab
  bool _showTyping = false;
  _Ear _ear = _Ear.off;
  double _level = 0;
  bool _hasText = false;
  Timer? _bubbleReset;
  Timer? _stream;
  int _session = 0;
  DateTime _lastTouchVoiceAt = DateTime.fromMillisecondsSinceEpoch(0);
  final math.Random _rnd = math.Random();

  bool get _chatMode => _messages.isNotEmpty;
  bool get _listening => _ear != _Ear.off;

  String get _restingBubble => _chatMode ? 'Ada lagi?' : GyroReplies.greeting;

  List<String> get _suggestions {
    for (var i = _messages.length - 1; i >= 0; i--) {
      final r = _messages[i].reply;
      if (r != null && r.suggestions.isNotEmpty) return r.suggestions;
      if (r != null) break;
    }
    return _agent.starterSuggestions;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _mascot.onMoodChanged = _onMascotMood;
    _mascot.onTouched = _onMascotTouched;
    _focus.addListener(_onFocusChanged);
    GyroAssets.instance.warmUp();
    GyroMouth.instance.init();
    // Suara rekaman ElevenLabs: nama pengguna dibuang sebelum mencari klip.
    GyroElevenVoice.instance
      ..userNames = [_agent.callName]
      ..ensureLoaded();
    final v = GyroVoiceService.instance;
    if (v.hasFreshIdentity) _agent.voice = v.lastMatch;
    _bubble = 'Halo, ${_agent.callName}!';
    if (widget.startListening) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _onMicTap());
    } else {
      Future<void>.delayed(
        const Duration(milliseconds: 420),
        _speakOpeningGreeting,
      );
    }
  }

  Future<void> _speakOpeningGreeting() async {
    if (!mounted || _busy || _listening || _messages.isNotEmpty) return;
    final name = _agent.callName;
    final greetTime = GyroCommon.greetingByTime();
    final lines = <String>[
      'Halo $name! Aku Gyro, mau aku bantu apa hari ini?',
      'Hai $name! Senang ketemu kamu lagi nih. Mau cek apa?',
      '$greetTime $name! Gyro siap bantu nih!',
    ];
    final spoken = lines[_rnd.nextInt(lines.length)];
    await GyroMouth.instance.speak(
      spoken,
      tone: GyroVoiceTone.cheerful,
      onWord: (s) => _mascot.word(s),
      onLevel: (l) => _mascot.voice(l, fromGyro: true),
    );
  }

  @override
  void dispose() {
    _session++;
    _bubbleReset?.cancel();
    _stream?.cancel();
    GyroEars.instance.cancel();
    GyroVoiceService.instance.cancel();
    GyroMouth.instance.stop();
    WidgetsBinding.instance.removeObserver(this);
    _focus.removeListener(_onFocusChanged);
    _focus.dispose();
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _mascot.resume();
    } else if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _mascot.pause();
      _stopListening();
      GyroMouth.instance.stop();
    }
  }

  // ---------------------------------------------------------------------------
  // Maskot
  // ---------------------------------------------------------------------------

  void _setMood(GyroMood mood) {
    _mascot.setMood(mood);
    if (mounted) setState(() => _mood = mood);
  }

  void _onMascotMood(GyroMood mood) {
    if (!mounted) return;
    setState(() => _mood = mood);
  }

  void _onMascotTouched(String part, GyroMood? mood) {
    if (!mounted) return;
    String text;
    String? spoken;
    var tone = GyroVoiceTone.playful;
    if (part == 'busy') {
      text = 'Sebentar ya, aku lagi fokus...';
    } else {
      switch (mood) {
        case GyroMood.pat:
          text = 'Hehe, makasih udah dielus!';
          spoken = _rnd.nextBool()
              ? 'Hehe, makasih ya udah dielus!'
              : 'Wah, nyaman banget dielus, hehe, makasih ya!';
          break;
        case GyroMood.giggle:
          text = 'Hihi, geli tau!';
          spoken = _rnd.nextBool()
              ? 'Hihi, geli tau!'
              : 'Hehe, jangan gelitikin aku dong, geli!';
          break;
        case GyroMood.poke:
          text = 'Eh! Kaget aku...';
          spoken = _rnd.nextBool()
              ? 'Eits! Kaget aku, hehe.'
              : 'Aduh, pelan-pelan dong coleknya!';
          break;
        case GyroMood.happy:
          text = 'Yeay! Seneng banget diajak main!';
          spoken = _rnd.nextBool()
              ? 'Yeay! Senang banget diajak main!'
              : 'Asik! Aku jadi makin semangat nih!';
          tone = GyroVoiceTone.cheerful;
          break;
        case GyroMood.surprised:
          text = 'Eh, kaget!';
          spoken = 'Wah! Bikin kaget aja nih, hehe.';
          break;
        case GyroMood.salute:
          text = 'Hai!';
          spoken = 'Hai! Gyro siap bantu nih!';
          tone = GyroVoiceTone.cheerful;
          break;
        case GyroMood.angry:
          text = 'Hmph! Jangan diganggu terus dong!';
          spoken = _rnd.nextBool()
              ? 'Hmph! Jangan dijailin terus dong.'
              : 'Ih, jangan diganggu terus dong, nanti aku ngambek nih.';
          tone = GyroVoiceTone.pouty;
          break;
        default:
          text = 'Halo lagi!';
          spoken = 'Halo lagi! Ada yang mau dibantu?';
          tone = GyroVoiceTone.cheerful;
      }
    }
    _showBubble(text, resetAfter: const Duration(milliseconds: 2600));

    final now = DateTime.now();
    if (spoken != null &&
        !_busy &&
        !_listening &&
        now.difference(_lastTouchVoiceAt).inMilliseconds >= 450) {
      _lastTouchVoiceAt = now;
      unawaited(
        GyroMouth.instance.speak(
          spoken,
          tone: tone,
          onWord: (s) => _mascot.word(s),
          onLevel: (l) => _mascot.voice(l, fromGyro: true),
        ),
      );
    }
  }

  void _showBubble(String text, {Duration? resetAfter}) {
    _bubbleReset?.cancel();
    if (!mounted) return;
    setState(() => _bubble = text);
    if (resetAfter != null) {
      _bubbleReset = Timer(resetAfter, () {
        if (!mounted || _busy || _listening) return;
        setState(() => _bubble = _restingBubble);
      });
    }
  }

  void _onLevel(double level) {
    _mascot.voice(level);
    if (!mounted) return;
    if ((level - _level).abs() > 0.04 || level == 0)
      setState(() => _level = level);
  }

  // ---------------------------------------------------------------------------
  // Input teks
  // ---------------------------------------------------------------------------

  void _onInputChanged(String text) {
    final has = text.trim().isNotEmpty;
    if (has != _hasText) setState(() => _hasText = has);
    if (_busy || _listening) return;
    if (has) {
      if (_mood != GyroMood.listening) {
        _setMood(GyroMood.listening);
        _showBubble('Aku dengerin kok, lanjut aja...');
      }
      _mascot.pulse(0.6);
    } else {
      _setMood(GyroMood.idle);
      _showBubble(_restingBubble);
    }
  }

  void _onFocusChanged() {
    if (!_focus.hasFocus &&
        _input.text.trim().isEmpty &&
        !_busy &&
        !_listening) {
      if (_mood == GyroMood.listening) _setMood(GyroMood.idle);
    }
    if (mounted) setState(() {});
  }

  // ---------------------------------------------------------------------------
  // Suara
  // ---------------------------------------------------------------------------

  Future<void> _onMicTap() async {
    if (_listening) {
      await _stopListening();
      return;
    }
    if (_busy) return;
    _focus.unfocus();
    await GyroMouth.instance.stop();
    final voice = GyroVoiceService.instance;
    if (!voice.hasFreshIdentity) {
      final ok = await _identifyVoice();
      if (!ok || !mounted) return;
      // setelah sapaan, langsung dengarkan perintah
      await _listenCommand();
    } else {
      await _listenCommand();
    }
  }

  /// Tekan lama mikrofon = kenali ulang suara.
  Future<void> _onMicLongPress() async {
    if (_busy || _listening) return;
    GyroVoiceService.instance.forgetSession();
    final ok = await _identifyVoice();
    if (ok && mounted) await _listenCommand();
  }

  Future<void> _stopListening() async {
    final ear = _ear;
    if (ear == _Ear.command) await GyroEars.instance.stop();
    if (ear == _Ear.voiceId) await GyroVoiceService.instance.cancel();
    if (mounted) setState(() => _ear = _Ear.off);
    _onLevel(0);
  }

  /// Rekam ±3 detik untuk mengenali siapa yang bicara.
  Future<bool> _identifyVoice() async {
    final voice = GyroVoiceService.instance;
    final allowed = await voice.hasPermission();
    if (!mounted) return false;
    if (!allowed) {
      _addGyroReply(
        const GyroReply(
          'Aku butuh izin mikrofon untuk mendengar suaramu. '
          'Aktifkan di pengaturan aplikasi, ya.',
        ),
      );
      return false;
    }
    setState(() => _ear = _Ear.voiceId);
    _setMood(GyroMood.listening);
    _showBubble('Sebut "Halo Gyro, ini aku" supaya aku kenali suaramu...');
    final capture = await voice.captureUtterance(onLevel: _onLevel);
    if (!mounted) return false;
    final cancelled = _ear != _Ear.voiceId;
    setState(() => _ear = _Ear.off);
    if (cancelled) return false;
    if (capture == null) {
      _setMood(GyroMood.idle);
      _showBubble(
        'Aku tidak mendengar suara. Coba lagi lebih dekat ke HP ya.',
        resetAfter: const Duration(seconds: 4),
      );
      return false;
    }
    setState(() => _busy = true);
    _setMood(GyroMood.thinking);
    _showBubble('Mengenali suaramu...');
    final result = await voice.identify(capture.pcm);
    if (!mounted) return false;
    setState(() => _busy = false);
    if (result == null) {
      _setMood(GyroMood.idle);
      _showBubble(
        'Suaranya terlalu pendek. Coba ucapkan kalimat yang lebih panjang ya.',
        resetAfter: const Duration(seconds: 4),
      );
      return false;
    }
    _agent.voice = result.match;
    await voice.maybeAdapt(
      result,
      accountIdentifier: AuthController.instance.userIdentifier,
    );
    final greet = _agent.greetVoice(result.match);
    await _deliver(greet);
    return mounted;
  }

  /// Dengarkan satu perintah (speech-to-text bahasa Indonesia).
  Future<void> _listenCommand() async {
    if (!mounted) return;
    setState(() => _ear = _Ear.command);
    _setMood(GyroMood.listening);
    _showBubble(
      'Aku mendengarkan... Diam 5 detik atau tekan mikrofon kalau sudah selesai.',
    );
    final text = await GyroEars.instance.listenOnce(
      onPartial: (p) {
        if (mounted && p.isNotEmpty) _showBubble('"$p"');
      },
      onLevel: _onLevel,
    );
    if (!mounted) return;
    final cancelled = _ear != _Ear.command;
    setState(() => _ear = _Ear.off);
    if (cancelled) return;
    if (text == null || text.trim().isEmpty) {
      if (!GyroEars.instance.isAvailable) {
        _addGyroReply(
          const GyroReply(
            'Pengenal ucapan di HP ini belum siap. Pastikan aplikasi Google terpasang dan izin mikrofon aktif. '
            'Sementara itu kamu bisa mengetik.',
          ),
        );
        return;
      }
      _setMood(GyroMood.idle);
      _showBubble(
        'Aku belum menangkap ucapanmu. Tekan mikrofon lagi ya.',
        resetAfter: const Duration(seconds: 4),
      );
      return;
    }
    await _send(preset: text, fromVoice: true);
  }

  // ---------------------------------------------------------------------------
  // Percakapan
  // ---------------------------------------------------------------------------

  Future<void> _send({String? preset, bool fromVoice = false}) async {
    final text = (preset ?? _input.text).trim();
    if (text.isEmpty || _busy) return;
    final session = _session;
    bool alive() => mounted && session == _session;

    _input.clear();
    _hasText = false;
    _bubbleReset?.cancel();
    await GyroMouth.instance.stop();
    if (!mounted) return;
    setState(() {
      _messages.add(_ChatMessage(fromUser: true, text: text));
      _busy = true;
      _showTyping = true;
      _bubble = _pickThinking();
    });
    _setMood(GyroMood.thinking);
    _scrollToEnd();

    final started = DateTime.now();
    GyroReply reply;
    try {
      if (!mounted) return;
      reply = await _agent.handle(text, context);
    } catch (e) {
      reply = const GyroReply(
        'Maaf, ada yang error saat aku memproses perintahmu.',
      );
    }
    // beri waktu animasi "berpikir" minimal 0,8 dtk supaya terasa alami
    final elapsed = DateTime.now().difference(started);
    if (elapsed < const Duration(milliseconds: 800)) {
      await Future<void>.delayed(const Duration(milliseconds: 800) - elapsed);
    }
    if (!alive()) return;
    setState(() => _showTyping = false);
    await _deliver(reply, fromVoice: fromVoice);
  }

  String _pickThinking() {
    const options = [
      'Hmm, aku cek dulu ya...',
      'Sebentar, aku carikan...',
      'Oke, aku proses...',
    ];
    return options[math.Random().nextInt(options.length)];
  }

  void _addGyroReply(GyroReply reply) {
    setState(
      () => _messages.add(
        _ChatMessage(fromUser: false, text: reply.text, reply: reply),
      ),
    );
    _scrollToEnd();
  }

  /// Tampilkan + ucapkan jawaban Gyro dengan animasi Eureka → Talk.
  Future<void> _deliver(GyroReply reply, {bool fromVoice = false}) async {
    final session = _session;
    bool alive() => mounted && session == _session;
    final msg = _ChatMessage(fromUser: false, text: '', reply: reply);
    setState(() {
      _busy = true;
      _messages.add(msg);
      // Kalimat maskot mengikuti jenis jawaban (bukan selalu "ketemu").
      _bubble = reply.happy
          ? 'Yeay!'
          : reply.choices.isNotEmpty
          ? 'Hmm, yang mana?'
          : (reply.cards.isNotEmpty ||
                reply.navigate != null ||
                reply.trace != null)
          ? 'Nah, ketemu!'
          : 'Oke!';
    });
    _setMood(GyroMood.answer);
    _scrollToEnd();
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!alive()) return;

    // Teks diketik seirama suara: tiap kalimat suara yang mulai berbunyi
    // membuka potongan teksnya selama durasi kalimat itu.
    final pace = GyroTextPace(reply.text.length);
    final speaking = GyroMouth.instance.speak(
      reply.spoken,
      tone: reply.voiceTone,
      onWord: (s) => _mascot.word(s),
      onLevel: (l) => _mascot.voice(l, fromGyro: true),
      onProgress: pace.part,
    );
    unawaited(speaking.whenComplete(pace.finish));
    await _streamText(msg, reply.text, pace: pace);
    if (!alive()) return;
    await speaking;
    if (!alive()) return;

    setState(() => _busy = false);
    final trace = reply.trace;
    if (trace != null && trace.kind == 'ubah') {
      GyroActionLog.instance.add(trace);
      // perubahan tanpa pindah halaman → tampilkan jejaknya di atas halaman Gyro
      if (!(reply.autoNavigate && reply.navigate != null) && mounted) {
        final overlay = Overlay.maybeOf(context, rootOverlay: true);
        if (overlay != null) GyroTraceOverlay.show(overlay, trace);
      }
    }
    final emote = GyroMood.tryParse(reply.emote);
    if (emote != null) {
      _setMood(emote);
    } else if (reply.happy) {
      _setMood(GyroMood.happy);
    } else {
      _setMood(GyroMood.idle);
    }
    _showBubble(
      reply.pending != null ? 'Bilang "ya" atau "batal" ya.' : _restingBubble,
      resetAfter: const Duration(seconds: 5),
    );

    if (reply.openVoiceTraining) {
      await _openTraining();
      return;
    }
    if (reply.autoNavigate && reply.navigate != null) {
      await Future<void>.delayed(const Duration(milliseconds: 250));
      if (alive()) _navigate(reply);
      return;
    }
    // Konfirmasi lewat suara: langsung dengarkan "ya"/"batal"
    if (fromVoice && reply.pending != null && alive()) {
      await _listenCommand();
    }
  }

  void _navigate(GyroReply reply) {
    final go = reply.navigate;
    if (go == null) return;
    GyroMouth.instance.stop();
    _stopListening();
    // Ambil overlay akar SEBELUM halaman Gyro ditutup, supaya jejak perubahan
    // bisa ditampilkan di atas halaman tujuan.
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final trace = reply.trace;
    if (trace != null && trace.kind != 'ubah')
      GyroActionLog.instance.add(trace);
    final nav = Navigator.of(context);
    if (nav.canPop()) nav.pop();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      // jangan di-await: Future push baru selesai saat halaman tujuan ditutup
      unawaited(go());
      if (trace != null && overlay != null && overlay.mounted) {
        Future<void>.delayed(const Duration(milliseconds: 420), () {
          if (overlay.mounted) GyroTraceOverlay.show(overlay, trace);
        });
      }
    });
  }

  /// Pengguna menekan salah satu pilihan klarifikasi.
  Future<void> _choose(GyroChoice c) async {
    if (_busy) return;
    final session = _session;
    setState(() {
      _messages.add(_ChatMessage(fromUser: true, text: c.label));
      _busy = true;
      _showTyping = true;
      _bubble = _pickThinking();
    });
    _setMood(GyroMood.thinking);
    _scrollToEnd();
    GyroReply reply;
    try {
      reply = await _agent.choose(c.intent, context);
    } catch (_) {
      reply = const GyroReply(
        'Maaf, ada yang error saat aku memproses pilihanmu.',
      );
    }
    if (!mounted || session != _session) return;
    setState(() => _showTyping = false);
    await _deliver(reply);
  }

  Future<void> _confirm() async {
    if (_busy) return;
    final p = _agent.pending;
    if (p == null) return;
    setState(() {
      _busy = true;
      _messages.add(_ChatMessage(fromUser: true, text: p.confirmLabel));
    });
    _setMood(GyroMood.thinking);
    final r = await _agent.confirmPending();
    if (!mounted) return;
    await _deliver(r);
  }

  void _cancelPending() {
    if (_agent.pending == null) return;
    _agent.cancelPending();
    setState(() => _messages.add(_ChatMessage(fromUser: true, text: 'Batal')));
    _addGyroReply(const GyroReply('Oke, aku batalkan.'));
  }

  Future<void> _openTraining() async {
    await GyroMouth.instance.stop();
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const GyroLatihSuaraPage()));
    if (!mounted) return;
    setState(() {});
  }

  void _openVoiceSheet() {
    final m = _agent.voice;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Pengaturan & Karakter Suara Gyro',
                  style: TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  m == null
                      ? 'Suaramu belum dicek di sesi ini. Tekan mikrofon dan sebut "Halo Gyro".'
                      : m.person == null || !m.isConfident
                      ? 'Suara terakhir tidak dikenali.'
                      : 'Suara terakhir dikenali sebagai ${m.person!.name} (${m.percent}%).',
                  style: const TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 13,
                    color: GyroColors.textMuted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Pengenalan suara dipakai untuk menyapa dan mengunci aksi bila suara bukan pemilik akun. '
                  'Ini bukan pengganti kata sandi.',
                  style: TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 12,
                    color: GyroColors.textMuted,
                    height: 1.35,
                  ),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.record_voice_over_rounded,
                    color: GyroColors.primary,
                  ),
                  title: const Text(
                    'Latih Suaraku',
                    style: TextStyle(
                      fontFamily: GyroColors.font,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Rekam 5 kalimat supaya Gyro makin hafal suaramu',
                    style: TextStyle(fontFamily: GyroColors.font, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openTraining();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.history_rounded,
                    color: GyroColors.primary,
                  ),
                  title: const Text(
                    'Riwayat Aksi Gyro',
                    style: TextStyle(
                      fontFamily: GyroColors.font,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  subtitle: const Text(
                    'Halaman yang dibuka, form yang diisi, dan data yang diubah Gyro',
                    style: TextStyle(fontFamily: GyroColors.font, fontSize: 12),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _openActionLog();
                  },
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(
                    Icons.refresh_rounded,
                    color: GyroColors.secondary,
                  ),
                  title: const Text(
                    'Kenali ulang suaraku',
                    style: TextStyle(
                      fontFamily: GyroColors.font,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _onMicLongPress();
                  },
                ),
                StatefulBuilder(
                  builder: (ctx2, setLocal) {
                    final mouth = GyroMouth.instance;
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          value: !mouth.muted,
                          activeTrackColor: GyroColors.primary,
                          title: const Text(
                            'Gyro menjawab dengan suara',
                            style: TextStyle(
                              fontFamily: GyroColors.font,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          onChanged: (v) {
                            mouth.muted = !v;
                            if (!v) mouth.stop();
                            setLocal(() {});
                            if (mounted) setState(() {});
                          },
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Karakter Suara Gyro',
                          style: TextStyle(
                            fontFamily: GyroColors.font,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            for (final s in GyroVoiceStyle.values)
                              ChoiceChip(
                                label: Text(
                                  s.code == 'ceria'
                                      ? 'Ceria & Imut'
                                      : (s.code == 'ramah'
                                            ? 'Ramah & Natural'
                                            : 'Mungil & Gemas'),
                                  style: TextStyle(
                                    fontFamily: GyroColors.font,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    color: mouth.style == s
                                        ? Colors.white
                                        : GyroColors.text,
                                  ),
                                ),
                                selected: mouth.style == s,
                                selectedColor: GyroColors.primary,
                                backgroundColor: GyroColors.surfaceDark,
                                checkmarkColor: Colors.white,
                                onSelected: (_) async {
                                  await mouth.setStyle(s);
                                  setLocal(() {});
                                  if (mounted) setState(() {});
                                  if (!mouth.muted) {
                                    unawaited(
                                      mouth.speak(
                                        'Halo ${_agent.callName}! Ini suaraku, gimana, udah pas dan lucu kan?',
                                        tone: GyroVoiceTone.cheerful,
                                        onWord: (w) => _mascot.word(w),
                                        onLevel: (l) =>
                                            _mascot.voice(l, fromGyro: true),
                                      ),
                                    );
                                  }
                                },
                              ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                mouth.style.subtitle,
                                style: const TextStyle(
                                  fontFamily: GyroColors.font,
                                  fontSize: 11.5,
                                  color: GyroColors.textMuted,
                                ),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: mouth.muted
                                  ? null
                                  : () {
                                      unawaited(
                                        mouth.speak(
                                          'Halo ${_agent.callName}! Aku Gyro, siap bantu praktikum kamu hari ini!',
                                          tone: GyroVoiceTone.cheerful,
                                          onWord: (w) => _mascot.word(w),
                                          onLevel: (l) =>
                                              _mascot.voice(l, fromGyro: true),
                                        ),
                                      );
                                    },
                              icon: const Icon(
                                Icons.volume_up_rounded,
                                size: 17,
                              ),
                              label: const Text(
                                'Tes Suara',
                                style: TextStyle(
                                  fontFamily: GyroColors.font,
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _openActionLog() async {
    final log = GyroActionLog.instance;
    await log.load();
    if (!mounted) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        final w = MediaQuery.of(ctx).size.width;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.75,
            ),
            child: ListenableBuilder(
              listenable: log,
              builder: (ctx, _) {
                final items = log.items;
                return Padding(
                  padding: const EdgeInsets.fromLTRB(20, 18, 20, 12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Riwayat Aksi Gyro',
                              style: TextStyle(
                                fontFamily: GyroColors.font,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (items.isNotEmpty)
                            TextButton(
                              onPressed: log.clear,
                              child: const Text(
                                'Hapus',
                                style: TextStyle(fontFamily: GyroColors.font),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Tersimpan di HP ini saja (30 aksi terakhir).',
                        style: TextStyle(
                          fontFamily: GyroColors.font,
                          fontSize: 12,
                          color: GyroColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (items.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'Belum ada aksi dari Gyro.',
                              style: TextStyle(
                                fontFamily: GyroColors.font,
                                color: GyroColors.textMuted,
                              ),
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: ListView.separated(
                            shrinkWrap: true,
                            itemCount: items.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final t = items[i];
                              final when = TimeOfDay.fromDateTime(
                                t.at,
                              ).format(ctx);
                              final day = '${t.at.day}/${t.at.month}';
                              if (t.kind == 'buka' || t.changes.isEmpty) {
                                return Row(
                                  children: [
                                    const Icon(
                                      Icons.open_in_new_rounded,
                                      size: 18,
                                      color: GyroColors.secondary,
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Text(
                                        t.title,
                                        style: const TextStyle(
                                          fontFamily: GyroColors.font,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ),
                                    Text(
                                      '$day $when',
                                      style: const TextStyle(
                                        fontFamily: GyroColors.font,
                                        fontSize: 11,
                                        color: GyroColors.textMuted,
                                      ),
                                    ),
                                  ],
                                );
                              }
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  GyroTraceCard(trace: t, maxWidth: w - 40),
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Text(
                                      '$day $when',
                                      style: const TextStyle(
                                        fontFamily: GyroColors.font,
                                        fontSize: 11,
                                        color: GyroColors.textMuted,
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
      },
    );
  }

  Future<void> _streamText(
    _ChatMessage target,
    String full, {
    GyroTextPace? pace,
  }) {
    final done = Completer<void>();
    var index = 0;
    _stream?.cancel();
    // 5 huruf tiap 40 ms = kecepatan sama dengan 3 huruf/24 ms, tapi halaman
    // lebih jarang digambar ulang (HP tidak sibuk saat suara Gyro diputar).
    // Dengan [pace], kecepatan mengikuti suara Gyro.
    _stream = Timer.periodic(const Duration(milliseconds: 40), (timer) {
      if (!mounted) {
        timer.cancel();
        if (!done.isCompleted) done.complete();
        return;
      }
      final next = pace == null
          ? math.min(full.length, index + 5)
          : pace.tick(const Duration(milliseconds: 40));
      if (next == index && index < full.length) return; // menunggu suara
      index = next;
      // Jangan memotong di tengah emoji (pasangan surrogate UTF-16).
      if (index < full.length) {
        final c = full.codeUnitAt(index - 1);
        if (c >= 0xD800 && c <= 0xDBFF) index++;
      }
      setState(() => target.text = full.substring(0, index));
      _scrollToEnd(animate: false);
      if (index >= full.length) {
        timer.cancel();
        if (!done.isCompleted) done.complete();
      }
    });
    return done.future;
  }

  void _scrollToEnd({bool animate = true}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (animate) {
        _scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
        );
      } else {
        _scroll.jumpTo(target);
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Build
  // ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final double topInset = mq.padding.top;
    final bool keyboardOpen = mq.viewInsets.bottom > 0;
    final double bottomSafe = keyboardOpen ? 0 : mq.padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: GyroColors.bgBottom,
        resizeToAvoidBottomInset: true,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final layout = _GyroLayout.compute(
              width: constraints.maxWidth,
              height: constraints.maxHeight,
              topInset: topInset,
              bottomSafe: bottomSafe,
              keyboardOpen: keyboardOpen,
              chatMode: _chatMode,
            );
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _mascot.setFraming(
                feetX: layout.feetX,
                feetY: layout.feetY,
                height: layout.mascotHeight,
              );
            });
            return _buildStack(layout, topInset);
          },
        ),
      ),
    );
  }

  (String?, Color?) get _statusOverride {
    switch (_ear) {
      case _Ear.voiceId:
        return ('Mengenali suara', GyroColors.warning);
      case _Ear.command:
        return ('Mendengarkan', GyroColors.warning);
      case _Ear.off:
        return (null, null);
    }
  }

  Widget _buildStack(_GyroLayout l, double topInset) {
    const duration = Duration(milliseconds: 450);
    const curve = Curves.easeOutCubic;
    final platformW = l.mascotHeight * 1.232;
    final platformH = l.mascotHeight * 0.264;
    final (statusLabel, statusColor) = _statusOverride;

    return Stack(
      children: [
        const Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [GyroColors.bgTop, GyroColors.bgBottom],
              ),
            ),
          ),
        ),
        AnimatedPositioned(
          duration: duration,
          curve: curve,
          left: l.feetX - platformW / 2,
          top: l.feetY - platformH * (30 / 66),
          width: platformW,
          height: platformH,
          child: const GyroPlatform(),
        ),
        if (GyroMascotView.isSupported)
          Positioned.fill(child: GyroMascotView(controller: _mascot))
        else
          AnimatedPositioned(
            duration: duration,
            curve: curve,
            left: l.feetX - l.mascotHeight * 0.4,
            top: l.feetY - l.mascotHeight,
            width: l.mascotHeight * 0.8,
            height: l.mascotHeight,
            child: const FittedBox(
              child: Icon(Icons.smart_toy_rounded, color: GyroColors.secondary),
            ),
          ),
        Positioned(
          top: topInset + 8,
          left: 16,
          child: ItlgBackButton(onTap: () => Navigator.of(context).maybePop()),
        ),
        Positioned(
          top: topInset + 8,
          right: 16,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (statusLabel != null ||
                      (_mood != GyroMood.idle && _mood != GyroMood.hello)) ...[
                    GyroStatusPill(
                      mood: _mood,
                      label: statusLabel,
                      color: statusColor,
                    ),
                    const SizedBox(width: 8),
                  ],
                  ListenableBuilder(
                    listenable: GyroMouth.instance,
                    builder: (_, __) {
                      final isMuted = GyroMouth.instance.muted;
                      return DecoratedBox(
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          boxShadow: GyroColors.outlineShadow,
                        ),
                        child: Material(
                          color: GyroColors.surfaceDark,
                          shape: const CircleBorder(),
                          clipBehavior: Clip.antiAlias,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: _openVoiceSheet,
                            child: SizedBox(
                              width: 40,
                              height: 40,
                              child: Icon(
                                isMuted
                                    ? Icons.volume_off_rounded
                                    : Icons.record_voice_over_rounded,
                                size: 20,
                                color: isMuted
                                    ? GyroColors.textMuted
                                    : GyroColors.primary,
                              ),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
              if (_agent.voice != null) ...[
                const SizedBox(height: 8),
                GyroVoiceChip(
                  match: _agent.voice,
                  isOwner: _agent.voiceIsOwner,
                  onTap: _openVoiceSheet,
                ),
              ],
            ],
          ),
        ),
        AnimatedPositioned(
          duration: duration,
          curve: curve,
          top: topInset + (_chatMode ? 74 : 72),
          left: 16,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 250),
            opacity: l.showBubble ? 1 : 0,
            child: GyroSpeechBubble(text: _bubble),
          ),
        ),
        AnimatedPositioned(
          duration: duration,
          curve: curve,
          left: 0,
          right: 0,
          bottom: 0,
          height: l.sheetHeight,
          child: _buildSheet(l),
        ),
      ],
    );
  }

  Widget _buildSheet(_GyroLayout l) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
        boxShadow: [
          BoxShadow(
            offset: Offset(0, -6),
            blurRadius: 20,
            color: Color(0x4DA3B0C7),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.only(top: l.sheetPadTop, bottom: 22 + l.bottomSafe),
        child: Column(
          children: [
            Expanded(
              child: _chatMode
                  ? _buildChatList()
                  : AnimatedOpacity(
                      duration: const Duration(milliseconds: 200),
                      opacity: l.showHint ? 1 : 0,
                      child: const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Align(
                          alignment: Alignment.topCenter,
                          child: Text(
                            GyroReplies.hint,
                            textAlign: TextAlign.center,
                            maxLines: 4,
                            overflow: TextOverflow.fade,
                            style: TextStyle(
                              fontFamily: GyroColors.font,
                              fontSize: 14,
                              height: 1.3,
                              color: GyroColors.textMuted,
                            ),
                          ),
                        ),
                      ),
                    ),
            ),
            if (_chatMode) const SizedBox(height: 12),
            _buildFooter(),
          ],
        ),
      ),
    );
  }

  Widget _buildChatList() {
    final itemCount = _messages.length + (_showTyping ? 1 : 0);
    var lastGyro = -1;
    for (var i = _messages.length - 1; i >= 0; i--) {
      if (!_messages[i].fromUser) {
        lastGyro = i;
        break;
      }
    }
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth - 32;
        return ListView.separated(
          controller: _scroll,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: itemCount,
          separatorBuilder: (_, __) => const SizedBox(height: 12),
          itemBuilder: (context, i) {
            if (i >= _messages.length) {
              return const Align(
                alignment: Alignment.centerLeft,
                child: GyroTypingIndicator(),
              );
            }
            final m = _messages[i];
            if (m.fromUser) {
              return Align(
                alignment: Alignment.centerRight,
                child: GyroUserBubble(text: m.text, maxWidth: w * 0.72),
              );
            }
            final r = m.reply;
            final isLast = i == lastGyro;
            final textDone = r == null || m.text.length >= r.text.length;
            return Align(
              alignment: Alignment.centerLeft,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GyroTextBubble(text: m.text, maxWidth: w * 0.86),
                  if (r != null && textDone)
                    GyroReplyExtras(
                      reply: r,
                      maxWidth: w * 0.92,
                      pendingActive:
                          isLast &&
                          _agent.pending != null &&
                          identical(_agent.pending, r.pending),
                      onNavigate: r.navigate == null
                          ? null
                          : () => _navigate(r),
                      onConfirm: _confirm,
                      onCancel: _cancelPending,
                      choicesActive: isLast && !_busy,
                      onChoose: _choose,
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildFooter() {
    final suggestions = _suggestions;
    return SizedBox(
      height: _GyroLayout.footerHeight,
      child: Column(
        children: [
          SizedBox(
            height: 40,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: suggestions.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, i) => GyroQuickReplyChip(
                label: suggestions[i],
                enabled: !_busy && !_listening,
                onTap: () => _send(preset: suggestions[i]),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, thickness: 1, color: GyroColors.border),
          const SizedBox(height: 14),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  child: GyroInputField(
                    controller: _input,
                    focusNode: _focus,
                    onChanged: _onInputChanged,
                    onSubmitted: (_) => _send(),
                  ),
                ),
                const SizedBox(width: 10),
                if (_hasText && !_listening)
                  GyroSendButton(enabled: !_busy, onTap: () => _send())
                else
                  GyroMicButton(
                    active: _listening,
                    enabled: !_busy || _listening,
                    level: _level,
                    onTap: _onMicTap,
                    onLongPress: _onMicLongPress,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// Layout responsif

class _GyroLayout {
  static const double footerHeight = 121;

  final double sheetHeight;
  final double sheetPadTop;
  final double bottomSafe;
  final double feetX;
  final double feetY;
  final double mascotHeight;
  final bool showHint;
  final bool showBubble;

  const _GyroLayout({
    required this.sheetHeight,
    required this.sheetPadTop,
    required this.bottomSafe,
    required this.feetX,
    required this.feetY,
    required this.mascotHeight,
    required this.showHint,
    required this.showBubble,
  });

  factory _GyroLayout.compute({
    required double width,
    required double height,
    required double topInset,
    required double bottomSafe,
    required bool keyboardOpen,
    required bool chatMode,
  }) {
    final headerBottom = topInset + 56;
    double sheetH;
    double padTop;
    bool showHint = false;

    if (!chatMode) {
      showHint = !keyboardOpen;
      padTop = showHint ? 28 : 18;
      sheetH = padTop + (showHint ? 139 : 0) + footerHeight + 22 + bottomSafe;
    } else {
      padTop = 22;
      final minSheet = padTop + 150 + 12 + footerHeight + 22 + bottomSafe;
      final desiredTop = topInset + 312;
      final top = math.min(desiredTop, height - minSheet);
      sheetH = height - top;
    }
    sheetH = sheetH.clamp(0.0, height);

    final sheetTop = height - sheetH;
    final area = math.max(0.0, sheetTop - headerBottom);

    double mascotH;
    double feetY;
    if (!chatMode) {
      mascotH = math.min(250.0, area * 0.56);
      feetY = sheetTop - (area - mascotH) * 0.717;
    } else {
      mascotH = math.min(172.0, area * 0.67);
      feetY = sheetTop - (area - mascotH) * 0.43;
    }
    mascotH = math.max(mascotH, 40);

    return _GyroLayout(
      sheetHeight: sheetH,
      sheetPadTop: padTop,
      bottomSafe: bottomSafe,
      feetX: width / 2 + 16 * width / 402,
      feetY: feetY,
      mascotHeight: mascotH,
      showHint: showHint,
      showBubble: area > 140,
    );
  }
}
