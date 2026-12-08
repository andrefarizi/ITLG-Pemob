import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/services/lab_desk_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_nav.dart';
import '../praktikan_session_window.dart';
import '../praktikan_store.dart';
import '../widgets/desk_map.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Meja Kamu Praktikan.
///
/// Pindah meja dilakukan di halaman ini juga (tanpa halaman baru/pop-up):
/// tekan "Pindah Meja" → denah masuk mode pindah (meja kamu bergoyang, meja
/// kosong bisa diketuk) → ketuk meja tujuan → "Pindah ke Meja NN".
class PraktikanMejaKamuPage extends StatefulWidget {
  final PraktikanNav nav;
  const PraktikanMejaKamuPage({super.key, required this.nav});

  @override
  State<PraktikanMejaKamuPage> createState() => _PraktikanMejaKamuPageState();
}

class _PraktikanMejaKamuPageState extends State<PraktikanMejaKamuPage> {
  final GlobalKey _mapKey = GlobalKey();

  /// Mode pindah meja aktif.
  bool _moving = false;

  /// Meja tujuan yang dipilih saat mode pindah.
  int? _target;
  bool _submitting = false;

  PraktikanNav get nav => widget.nav;

  static String _two(int n) => n.toString().padLeft(2, '0');

  void _startMove() {
    HapticFeedback.selectionClick();
    setState(() {
      _moving = true;
      _target = null;
    });
    // Bawa denah ke layar supaya langsung bisa memilih.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _mapKey.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(
          ctx,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOutCubic,
          // denah di tengah layar: judul kartu tidak tertutup bar atas
          alignment: 0.5,
        );
      }
    });
  }

  void _cancelMove() {
    setState(() {
      _moving = false;
      _target = null;
    });
  }

  void _pickTarget(int desk, {required int current, required String labName}) {
    if (_submitting) return;
    if (desk == current) {
      // Ketuk meja sendiri = batalkan pilihan tujuan.
      setState(() => _target = null);
      return;
    }
    final status = LabDeskSyncService.instance.deskStatusMap(
      labName: labName,
    )[desk];
    if (status == PrakDesk.broken) {
      labToast(context, 'Meja ${_two(desk)} sedang rusak', error: true);
      return;
    }
    if (status != PrakDesk.available) {
      labToast(context, 'Meja ${_two(desk)} sudah terisi', error: true);
      return;
    }
    HapticFeedback.selectionClick();
    setState(() => _target = desk);
  }

  Future<void> _confirmMove(String labName) async {
    final target = _target;
    if (target == null || _submitting) return;
    setState(() => _submitting = true);
    final auth = AuthController.instance;
    final result = await LabDeskSyncService.instance.bookDesk(
      labName: labName,
      deskNumber: target,
      userKey: auth.userIdentifier,
      userName: auth.userName,
    );
    if (!mounted) return;
    if (!result.success) {
      setState(() {
        _submitting = false;
        _target = null; // status meja berubah; pilih lagi dari denah terbaru
      });
      labToast(
        context,
        result.errorMessage ?? 'Meja gagal dipilih, coba lagi.',
        error: true,
      );
      return;
    }
    nav.store.selectedDesk = target;
    nav.store.bookedDesk = target;
    setState(() {
      _submitting = false;
      _moving = false;
      _target = null;
    });
    labToast(context, 'Berhasil pindah ke Meja $target', error: false);
  }

  Future<void> _akhiriMeja({
    required String labName,
    required int deskNumber,
  }) async {
    final ok = await labShowConfirmDialog(
      context,
      icon: 'stop',
      title: 'Akhiri Pemakaian Meja?',
      message:
          'Meja $deskNumber akan dikosongkan dan bisa dipilih praktikan lain. Pastikan berkas kamu sudah tersimpan.',
      cancelLabel: 'Batal',
      confirmLabel: 'Ya, Akhiri',
    );
    if (!ok || !mounted) return;
    final userKey = AuthController.instance.userIdentifier;
    await LabDeskSyncService.instance.releaseDesk(
      labName: labName,
      deskNumber: deskNumber,
      userKey: userKey,
    );
    nav.store.bookedDesk = null;
    if (!mounted) return;
    nav.home();
    labToast(context, 'Pemakaian Meja $deskNumber diakhiri dan dikosongkan');
  }

  @override
  Widget build(BuildContext context) {
    final sync = LabDeskSyncService.instance;
    final presensi = PresensiSyncService.instance;
    final praktikum = PraktikumSyncService.instance;
    final s = nav.store;
    return PopScope(
      // Kembali saat mode pindah = batal pindah, bukan keluar halaman.
      canPop: !_moving,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _moving) _cancelMove();
      },
      child: ListenableBuilder(
        listenable: Listenable.merge([sync, presensi, praktikum]),
        builder: (context, _) {
          final session = presensi.activeSession;
          final course = praktikum.courseById(session.courseId);
          final window = PrakSessionWindow.of(
            session,
            JadwalSyncService.instance.schedules,
          );
          final labName = session.labName;
          final userKey = AuthController.instance.userIdentifier;
          final n =
              sync.bookedDeskForUser(userKey, labName: labName) ??
              s.bookedDesk ??
              s.selectedDesk;
          final shown = _moving ? (_target ?? n) : n;
          final liveMap = sync.deskStatusMap(labName: labName);
          final taken = sync.takenCount(labName: labName);
          final deskRec = sync.deskRecord(shown, labName: labName);
          final spec = deskRec?.spec ?? 'Core i5-12400 • 16 GB • SSD 512 GB';
          final hasActiveTicket =
              sync.activeTicketForDesk(shown, labName: labName) != null;
          final target = _target;

          return NeuSubPage(
            onLogoTap: nav.home,
            onBack: _moving ? _cancelMove : nav.home,
            gap: 24,
            children: [
              NeuCard(
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: LabTag.blue(window.sessionLabel ?? 'Kom C'),
                  ),
                  LabOverline(
                    overline: '$labName • ${course.name}',
                    title: 'Meja Kamu',
                  ),
                  Row(
                    children: [
                      Flexible(
                        child: LabMeta(
                          icon: 'clock',
                          text: course.jadwalAbsensi,
                        ),
                      ),
                      const SizedBox(width: 24),
                      Flexible(
                        child: LabMeta(
                          icon: 'people_group',
                          text: '$taken / 30 terisi',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              NeuCard(
                children: [
                  PrakSpaceRow(
                    left: LabSectionTitle(
                      icon: _moving ? 'arrow_right_left' : 'desktop_device',
                      text: _moving ? 'Pilih Meja Tujuan' : 'Denah Meja',
                    ),
                    right: _moving
                        ? const LabTag.red('Mode Pindah')
                        : const LabTag.blue('30 PC'),
                  ),
                  if (_moving)
                    Text(
                      target == null
                          ? 'Ketuk meja kosong (bergaris merah) untuk pindah dari Meja ${_two(n)}.'
                          : 'Meja ${_two(n)} → Meja ${_two(target)}. Ketuk meja lain untuk mengganti.',
                      style: labText(
                        12,
                        c: LabColors.textGrey,
                      ).copyWith(height: 1.4),
                    ),
                  PrakDeskMap(
                    key: _mapKey,
                    desks: liveMap,
                    selected: shown,
                    origin: _moving ? n : null,
                    choosing: _moving,
                    onTap: _moving
                        ? (d) => _pickTarget(d, current: n, labName: labName)
                        : null,
                  ),
                  // Sebelum tujuan dipilih, kotak merah masih meja kamu.
                  PrakDeskLegend(
                    selectedLabel: _moving && target != null
                        ? 'Tujuan'
                        : 'Meja Kamu',
                    originLabel: _moving && target != null ? 'Meja Kamu' : null,
                  ),
                ],
              ),
              NeuListItem(
                leading: const NeuIconTile('desktop_device'),
                title: 'Meja $shown • PC-${_two(shown)}',
                subtitle: spec,
                titleSize: 12,
                trailing: _moving && target != null
                    ? const LabChip.live('Tujuan')
                    : (deskRec?.status == PrakDesk.broken || hasActiveTicket)
                    ? const LabChip.danger('Dilaporkan Rusak')
                    : const LabChip.live('Sedang Dipakai'),
              ),
              if (!_moving)
                Text(
                  'Meja $n tercatat atas namamu sampai sesi berakhir pukul ${window.endLabel}. '
                  'Kalau PC bermasalah, pindah ke meja lain atau laporkan kendalanya. '
                  'Akhiri pemakaian saat praktikum selesai.',
                  style: labText(
                    13,
                    c: LabColors.textGrey,
                  ).copyWith(height: 1.4),
                ),
              if (_moving)
                LabColumn(
                  gap: 12,
                  children: [
                    Opacity(
                      opacity: target == null || _submitting ? 0.5 : 1,
                      child: LabPrimaryButton(
                        icon: 'arrow_right_left',
                        label: _submitting
                            ? 'Memproses...'
                            : target == null
                            ? 'Pilih meja tujuan'
                            : 'Pindah ke Meja ${_two(target)}',
                        large: true,
                        onTap: target == null || _submitting
                            ? null
                            : () => _confirmMove(labName),
                      ),
                    ),
                    NeuOutlineButton(
                      icon: 'cross',
                      label: 'Batal',
                      large: true,
                      onTap: _submitting ? null : _cancelMove,
                    ),
                  ],
                )
              else
                LabColumn(
                  gap: 12,
                  children: [
                    LabPrimaryButton(
                      icon: 'home',
                      label: 'Kembali ke Beranda',
                      large: true,
                      onTap: nav.home,
                    ),
                    LabButtonPair(
                      left: NeuOutlineButton(
                        icon: 'arrow_right_left',
                        label: 'Pindah Meja',
                        onTap: _startMove,
                      ),
                      right: NeuOutlineButton(
                        icon: 'triangle_alert',
                        label: 'Lapor Kendala',
                        onTap: () => nav.laporkanKerusakan(context),
                      ),
                    ),
                    LabSoftDangerButton(
                      icon: 'stop',
                      label: 'Akhiri Pemakaian Meja',
                      onTap: () => _akhiriMeja(labName: labName, deskNumber: n),
                    ),
                  ],
                ),
            ],
          );
        },
      ),
    );
  }
}
