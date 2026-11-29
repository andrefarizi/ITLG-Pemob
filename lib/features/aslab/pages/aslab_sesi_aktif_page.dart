import 'dart:async';

import 'package:flutter/material.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Sesi Aktif & QR Presensi Asisten Lab.
class AslabSesiAktifPage extends StatefulWidget {
  final AslabNav nav;
  const AslabSesiAktifPage({super.key, required this.nav});

  @override
  State<AslabSesiAktifPage> createState() => _AslabSesiAktifPageState();
}

class _AslabSesiAktifPageState extends State<AslabSesiAktifPage> {
  static const int _qrIntervalSeconds = 5 * 60; // 5 menit

  Timer? _timer;

  /// Token QR stabil selama siklus 5 menit.
  late String _qrData;

  /// Sisa waktu rotasi QR (detik).
  int _left = _qrIntervalSeconds;
  int _generation = 1;

  final PresensiSyncService _sync = PresensiSyncService.instance;

  String get _formattedLeft {
    final m = (_left ~/ 60).toString().padLeft(2, '0');
    final s = (_left % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  void initState() {
    super.initState();
    _sync.addListener(_onSyncChanged);
    _sync.refreshFromBackend();
    final existing = _sync.activeSession.qrToken;
    _qrData = existing.isNotEmpty
        ? existing
        : PresensiSyncService.buildQrToken(
            courseId: _sync.activeSession.courseId,
            meetingNumber: _sync.activeSession.meetingNumber,
            generation: _generation,
          );
    // Putar token setelah frame pertama: rotateActiveQrToken memanggil
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _rotateQr(publishImmediate: true);
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_left > 1) {
        setState(() => _left--);
      } else {
        setState(() {
          _left = _qrIntervalSeconds;
          _generation++;
        });
        _rotateQr();
      }
    });
  }

  Future<void> _rotateQr({bool publishImmediate = false}) async {
    final token = await _sync.rotateActiveQrToken(_generation);
    if (!mounted) return;
    if (publishImmediate || _qrData != token) {
      setState(() => _qrData = token);
    }
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    _timer?.cancel();
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  Future<void> _akhiri() async {
    final ok = await labShowConfirmDialog(
      context,
      icon: 'clock',
      title: 'Akhiri Sesi Presensi?',
      message: 'Praktikan tidak bisa presensi lagi dan meja yang masih '
          'ditempati akan dikosongkan.',
      confirmLabel: 'Akhiri Sesi',
    );
    if (!ok || !mounted) return;
    try {
      await _sync.endActiveSession();
    } on StateError catch (e) {
      if (!mounted) return;
      labToast(context, e.message);
      return;
    }
    if (!mounted) return;
    labToast(context, 'Sesi presensi diakhiri');
    widget.nav.goTab(AslabTab.absensi);
  }

  @override
  Widget build(BuildContext context) {
    final nav = widget.nav;
    final session = _sync.activeSession;
    final course = PraktikumSyncService.instance.courseById(session.courseId);
    return NeuSubPage(
      onLogoTap: nav.home,
      children: [
        NeuCard(
          children: [
            PrakSpaceRow(
              left: session.isActive
                  ? const LabChip.live('Sesi Berlangsung')
                  : const LabChip.idle('Sesi Ditutup'),
              right: AslabElapsedPill(start: session.startedAt),
            ),
            AslabClassTitle(kelas: course.kelas, name: course.name),
            Row(
              children: [
                Flexible(
                  child: LabMeta(icon: 'clock', text: course.jadwalAbsensi),
                ),
                const SizedBox(width: 24),
                Flexible(
                  child: LabMeta(icon: 'location', text: session.labName),
                ),
              ],
            ),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (session.allowQr) const LabTag.blue('QR Dinamis'),
                if (session.allowButton)
                  LabTag.blue(
                      'Tombol + Lokasi ${session.radiusMeters.toInt()} m'),
                if (session.requireSignature)
                  const LabTag.blue('Wajib Tanda Tangan'),
              ],
            ),
          ],
        ),
        NeuCard(
          children: [
            const PrakSpaceRow(
              left: LabSectionTitle(icon: 'qrcode', text: 'QR Code Presensi'),
              right: LabTag.blue('Dinamis'),
            ),
            NeuInsetBox(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 300),
                      child: QrImageView(
                        key: ValueKey<String>(_qrData),
                        data: _qrData,
                        version: QrVersions.auto,
                        errorCorrectionLevel: QrErrorCorrectLevel.M,
                        gapless: true,
                        size: 220,
                        eyeStyle: const QrEyeStyle(
                          eyeShape: QrEyeShape.square,
                          color: Color(0xFF8B1A1A),
                        ),
                        dataModuleStyle: const QrDataModuleStyle(
                          dataModuleShape: QrDataModuleShape.square,
                          color: Color(0xFF1A1A1A),
                        ),
                        backgroundColor: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text('Diperbarui otomatis dalam',
                      style: labText(12, c: ItlgColors.textSubtle)),
                  const SizedBox(height: 2),
                  Text(_formattedLeft,
                      style: labText(22, w: kBold, c: ItlgColors.primary)),
                ],
              ),
            ),
            NeuProgress(
              label: 'Auto-refresh setiap 5 menit',
              value: _formattedLeft,
              fraction: _left / _qrIntervalSeconds,
              color: ItlgColors.primary,
            ),
            Row(
              children: [
                const LabIcon('shield_check_outline',
                    size: 14, color: ItlgColors.secondary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Kode lama langsung hangus sehingga tangkapan layar tidak '
                    'dapat dipakai untuk presensi.',
                    style: labText(12, c: ItlgColors.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
        NeuCard(
          children: [
            Builder(
              builder: (_) {
                final session = _sync.activeSession;
                final allRecs = _sync.recordsForMeeting(
                    session.courseId, session.meetingNumber);
                final liveList =
                    allRecs.where((r) => r.status.name == 'hadir').toList();
                final totalHadir = liveList.length;
                final pct = allRecs.isEmpty
                    ? 0
                    : ((totalHadir * 100) / allRecs.length).round();
                return LabColumn(
                  gap: 14,
                  children: [
                    PrakSpaceRow(
                      left: const LabSectionTitle(
                          icon: 'people_group', text: 'Kehadiran Praktikan'),
                      right: Text('$totalHadir hadir',
                          style: labText(16, w: kBold, c: ItlgColors.primary)),
                    ),
                    NeuProgress(
                      label: 'Rasio Kehadiran',
                      value: '$pct%',
                      fraction: allRecs.isEmpty ? 0 : totalHadir / allRecs.length,
                    ),
                    LabColumn(
                      gap: 8,
                      children: [
                        for (final rec in liveList.take(5))
                          NeuListItem(
                            flat: true,
                            leading: LabAvatar(rec.initials),
                            title: rec.userName,
                            subtitle: rec.userIdentifier,
                            trailing: LabMeta(
                                icon: 'check',
                                text: rec.shortProofLabel,
                                color: LabColors.green),
                            onTap: () => nav.buktiPresensi(
                              context,
                              presence: AslabPresence(
                                AslabStudent(
                                  rec.initials,
                                  rec.userName,
                                  rec.userIdentifier,
                                ),
                                AslabAttend.hadir,
                              ),
                              courseId: session.courseId,
                              meetingNumber: session.meetingNumber,
                            ),
                          ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => nav.detailPresensi(
                          context,
                          courseId: session.courseId,
                          meetingNumber: session.meetingNumber,
                        ),
                        child: Text(
                          'Lihat Semua Praktikan (${allRecs.length}) →',
                          style: labText(12, w: kBold, c: ItlgColors.primary),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
        NeuOutlineButton(
          icon: 'stop',
          label: 'Akhiri Sesi',
          large: true,
          onTap: _akhiri,
        ),
      ],
    );
  }
}
