// Latih Suaraku: rekam beberapa kalimat supaya Gyro mengenali suara pemilik
// akun dengan mic HP ini. Sidik suara disimpan lokal di HP.
import 'package:flutter/material.dart';

import '../../core/widgets/itlg_ui.dart';
import '../auth/auth_controller.dart';
import 'voice/gyro_voice_service.dart';
import 'voice/gyro_voiceprints.dart';
import 'widgets/gyro_style.dart';
import 'widgets/gyro_widgets.dart';

class GyroLatihSuaraPage extends StatefulWidget {
  const GyroLatihSuaraPage({super.key});

  @override
  State<GyroLatihSuaraPage> createState() => _GyroLatihSuaraPageState();
}

enum _Step { ready, recording, processing }

class _GyroLatihSuaraPageState extends State<GyroLatihSuaraPage> {
  static const List<String> _phrases = [
    'Halo Gyro, ini aku.',
    'Tolong tampilkan jadwal praktikumku hari ini.',
    'Aku mau mengumpulkan tugas pemrograman mobile.',
    'Gyro, berapa meja yang masih kosong di lab jaringan?',
    'Terima kasih Gyro, sampai jumpa nanti.',
  ];

  VoicePerson? _person;
  int _index = 0;
  int _done = 0;
  _Step _step = _Step.ready;
  double _level = 0;
  String? _message;
  VoiceMatch? _test;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    GyroVoiceService.instance.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final book = await GyroVoiceService.instance.book();
    final auth = AuthController.instance;
    final p = book.ensureAccountPerson(
      identifier: auth.userIdentifier,
      name: auth.userName.isEmpty ? 'Pengguna' : auth.userName,
      role: auth.currentRole.name,
    );
    if (!mounted) return;
    setState(() {
      _person = p;
      _done = p.localEmbeddings.length.clamp(0, _phrases.length).toInt();
      _index = _done % _phrases.length;
    });
  }

  Future<void> _record() async {
    final p = _person;
    if (p == null || _step != _Step.ready) return;
    final voice = GyroVoiceService.instance;
    if (!await voice.hasPermission()) {
      setState(
        () => _message =
            'Izin mikrofon belum diberikan. Aktifkan di pengaturan aplikasi.',
      );
      return;
    }
    setState(() {
      _step = _Step.recording;
      _message = null;
    });
    final cap = await voice.captureUtterance(
      onLevel: (l) {
        if (mounted) setState(() => _level = l);
      },
      minVoiced: 1.8,
      maxDuration: const Duration(seconds: 7),
    );
    if (!mounted) return;
    if (cap == null) {
      setState(() {
        _step = _Step.ready;
        _level = 0;
        _message = 'Tidak terdengar suara. Coba lagi lebih dekat ke HP.';
      });
      return;
    }
    setState(() {
      _step = _Step.processing;
      _level = 0;
    });
    final e = await voice.embed(cap.pcm);
    if (!mounted) return;
    if (e == null || cap.voicedSeconds < 1.2) {
      setState(() {
        _step = _Step.ready;
        _message = 'Kalimatnya terlalu pendek atau terlalu pelan. Ulangi ya.';
      });
      return;
    }
    await voice.addTraining(p.id, e);
    if (!mounted) return;
    setState(() {
      _step = _Step.ready;
      _done = (_done + 1).clamp(0, 99).toInt();
      _index = (_index + 1) % _phrases.length;
      _message = _done >= _phrases.length
          ? 'Mantap! Gyro sudah hafal suaramu. Coba tombol "Uji Kenali Suaraku".'
          : 'Tersimpan ($_done/${_phrases.length}). Lanjut kalimat berikutnya.';
    });
  }

  Future<void> _testRecognize() async {
    if (_step != _Step.ready) return;
    final voice = GyroVoiceService.instance;
    setState(() {
      _testing = true;
      _step = _Step.recording;
      _test = null;
      _message = 'Ucapkan kalimat apa saja...';
    });
    final cap = await voice.captureUtterance(
      onLevel: (l) {
        if (mounted) setState(() => _level = l);
      },
    );
    if (!mounted) return;
    if (cap == null) {
      setState(() {
        _testing = false;
        _step = _Step.ready;
        _level = 0;
        _message = 'Tidak terdengar suara.';
      });
      return;
    }
    setState(() {
      _step = _Step.processing;
      _level = 0;
    });
    final r = await voice.identify(cap.pcm);
    if (!mounted) return;
    setState(() {
      _testing = false;
      _step = _Step.ready;
      _test = r?.match;
      final m = r?.match;
      _message = m == null
          ? 'Suaranya terlalu pendek.'
          : m.person == null
          ? 'Belum dikenali (skor ${(m.score * 100).round()}). Tambah latihan lagi ya.'
          : 'Dikenali sebagai ${m.person!.name} (${m.percent}%).';
    });
  }

  Future<void> _reset() async {
    final p = _person;
    if (p == null) return;
    await GyroVoiceService.instance.resetTraining(p.id);
    if (!mounted) return;
    setState(() {
      _done = 0;
      _index = 0;
      _test = null;
      _message = 'Latihan suara dihapus dari HP ini.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = _person;
    final top = MediaQuery.of(context).padding.top;
    const title = TextStyle(
      fontFamily: GyroColors.font,
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: GyroColors.text,
    );
    const body = TextStyle(
      fontFamily: GyroColors.font,
      fontSize: 14,
      height: 1.4,
      color: GyroColors.textMuted,
    );
    final recording = _step == _Step.recording;
    final processing = _step == _Step.processing;

    return Scaffold(
      backgroundColor: GyroColors.bgTop,
      body: ListView(
        padding: EdgeInsets.fromLTRB(20, top + 8, 20, 32),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: ItlgBackButton(
              onTap: () => Navigator.of(context).maybePop(),
            ),
          ),
          const SizedBox(height: 16),
          const Text('Latih Suaraku', style: title),
          const SizedBox(height: 6),
          Text(
            p == null
                ? 'Memuat...'
                : 'Gyro akan belajar mengenali suara ${p.name} dari mic HP ini. '
                      'Bacakan ${_phrases.length} kalimat dengan suara normal di tempat yang tidak terlalu bising.',
            style: body,
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              value: (_done / _phrases.length).clamp(0.0, 1.0),
              minHeight: 8,
              backgroundColor: GyroColors.border,
              color: GyroColors.success,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${_done.clamp(0, _phrases.length)} dari ${_phrases.length} kalimat',
            style: body.copyWith(fontSize: 12),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24),
              boxShadow: GyroColors.outlineShadow,
            ),
            child: Column(
              children: [
                Text(
                  'Bacakan kalimat ini:',
                  style: body.copyWith(fontSize: 12),
                ),
                const SizedBox(height: 10),
                Text(
                  '"${_phrases[_index]}"',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: GyroColors.font,
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                    color: GyroColors.text,
                  ),
                ),
                const SizedBox(height: 24),
                Transform.scale(
                  scale: 1.35,
                  child: GyroMicButton(
                    active: recording && !_testing,
                    enabled: p != null && !processing && !_testing,
                    level: _level,
                    onTap: recording
                        ? () => GyroVoiceService.instance.cancel()
                        : _record,
                  ),
                ),
                const SizedBox(height: 22),
                Text(
                  processing
                      ? 'Memproses suara...'
                      : recording
                      ? 'Merekam... berhenti otomatis saat kamu selesai bicara'
                      : 'Tekan mikrofon lalu bacakan',
                  style: body.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: 14),
            Text(
              _message!,
              textAlign: TextAlign.center,
              style: body.copyWith(color: GyroColors.text),
            ),
          ],
          if (_test != null && _test!.scores.isNotEmpty) ...[
            const SizedBox(height: 12),
            _ScoreTable(match: _test!),
          ],
          const SizedBox(height: 24),
          OutlinedButton.icon(
            onPressed: p == null || _step != _Step.ready
                ? null
                : _testRecognize,
            icon: const Icon(Icons.hearing_rounded),
            label: const Text('Uji Kenali Suaraku'),
            style: OutlinedButton.styleFrom(
              foregroundColor: GyroColors.secondary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
            ),
          ),
          const SizedBox(height: 10),
          TextButton(
            onPressed: p == null || _step != _Step.ready ? null : _reset,
            child: const Text(
              'Hapus latihan suara di HP ini',
              style: TextStyle(color: Color(0xFFB3261E)),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Catatan: pengenalan suara membantu Gyro menyapa dan mengunci aksi jika suara bukan pemilik akun. '
            'Suara bisa ditiru rekaman, jadi ini bukan pengganti kata sandi.',
            textAlign: TextAlign.center,
            style: body.copyWith(fontSize: 11),
          ),
        ],
      ),
    );
  }
}

class _ScoreTable extends StatelessWidget {
  final VoiceMatch match;
  const _ScoreTable({required this.match});

  @override
  Widget build(BuildContext context) {
    final entries = match.scores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Kemiripan suara',
            style: TextStyle(
              fontFamily: GyroColors.font,
              fontSize: 13,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          for (final e in entries.take(6))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  SizedBox(
                    width: 90,
                    child: Text(
                      e.key.startsWith('akun_') ? 'Akun ini' : e.key,
                      style: const TextStyle(
                        fontFamily: GyroColors.font,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: ((e.value - 0.4) / 0.6).clamp(0.0, 1.0),
                        minHeight: 8,
                        backgroundColor: GyroColors.border,
                        color: e.key == match.person?.id
                            ? GyroColors.success
                            : GyroColors.secondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    (e.value * 100).round().toString(),
                    style: const TextStyle(
                      fontFamily: GyroColors.font,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
