import 'package:flutter/material.dart';

import '../../../core/services/shift_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';

/// Halaman Ajukan Tukar Shift Asisten Lab.
class AslabAjukanTukarShiftPage extends StatefulWidget {
  final AslabNav nav;
  const AslabAjukanTukarShiftPage({super.key, required this.nav});

  @override
  State<AslabAjukanTukarShiftPage> createState() =>
      _AslabAjukanTukarShiftPageState();
}

class _AslabAjukanTukarShiftPageState extends State<AslabAjukanTukarShiftPage> {
  final ShiftSyncService _sync = ShiftSyncService.instance;
  final TextEditingController _alasan = TextEditingController();
  int _saya = 0;
  int _asst = 0;
  int _ganti = 0;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _sync.refreshFromBackend();
  }

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  Future<void> _pick(String title, List<String> options, int current,
      ValueChanged<int> onPicked) async {
    final i = await prakShowPicker(context,
        title: title, options: options, selected: current);
    if (i != null && mounted) setState(() => onPicked(i));
  }

  Future<void> _kirim(
    List<ShiftRecord> myShifts,
    List<String> assistants,
    List<ShiftRecord> replacementShifts,
  ) async {
    if (_submitting || myShifts.isEmpty || replacementShifts.isEmpty) return;
    setState(() => _submitting = true);

    final auth = AuthController.instance;
    final fromShift = myShifts[_saya.clamp(0, myShifts.length - 1)];
    final targetName = assistants[_asst.clamp(0, assistants.length - 1)];
    final toShift =
        replacementShifts[_ganti.clamp(0, replacementShifts.length - 1)];

    final ShiftSwapRecord rec;
    try {
      rec = await _sync.submitSwapRequest(
      requesterId: auth.userIdentifier,
      requesterName: auth.userName,
      targetName: targetName,
      fromShift: fromShift,
      fromShiftLabel: fromShift.shortLabel,
      toShift: toShift,
      toShiftLabel: toShift.shortLabel,
      reason: _alasan.text.trim(),
    );
    } on StateError catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        labToast(context, e.message);
      }
      return;
    }

    if (!mounted) return;
    setState(() => _submitting = false);
    Navigator.of(context).maybePop();
    labToast(
        context, 'Permintaan ${rec.swapCode} dikirim ke $targetName');
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _sync,
      builder: (context, _) {
        final me = AuthController.instance.userName;
        final myShifts = _sync.shiftsOf(me);
        final assistants = _sync.availableAssistantNames(excludeName: me);
        final selectedTarget =
            assistants[_asst.clamp(0, assistants.length - 1)];
        final safeSaya =
            myShifts.isEmpty ? 0 : _saya.clamp(0, myShifts.length - 1);
        // Hanya jadwal asisten itu yang benar-benar bisa ditukar.
        final replacements = [
          if (myShifts.isNotEmpty)
            for (final s in _sync.shiftsOf(selectedTarget))
              if (ShiftSyncService.swapProblem(
                    from: myShifts[safeSaya],
                    to: s,
                    requester: me,
                    target: selectedTarget,
                  ) ==
                  null)
                s,
        ];

        final myLabels = [for (final s in myShifts) s.pickerLabel];
        final replLabels = [for (final s in replacements) s.pickerLabel];
        final safeAsst = _asst.clamp(0, assistants.length - 1);
        final safeGanti =
            replLabels.isEmpty ? 0 : _ganti.clamp(0, replLabels.length - 1);

        return NeuSubPage(
          onLogoTap: widget.nav.home,
          children: [
            NeuCard(
              children: [
                const LabOverline(
                  overline: 'Koordinasi Jadwal Mengajar',
                  title: 'Ajukan Tukar Jadwal',
                ),
                Text(
                  'Pilih jadwal yang ingin ditukar dan asisten yang akan '
                  'menggantikan.',
                  style: labText(12, c: ItlgColors.textMuted),
                ),
              ],
            ),
            NeuCard(
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabSectionTitle(
                      icon: 'arrow_right_left', text: 'Detail Penukaran'),
                ),
                PrakField(
                  label: 'Jadwal Saya',
                  child: PrakSelect(
                    value: myLabels.isEmpty
                        ? 'Kamu tidak punya jadwal mengajar'
                        : myLabels[safeSaya],
                    onTap: () {
                      if (myLabels.isEmpty) return;
                      _pick('Jadwal Saya', myLabels, safeSaya, (i) {
                        _saya = i;
                        _ganti = 0;
                      });
                    },
                  ),
                ),
                PrakField(
                  label: 'Asisten Pengganti',
                  child: PrakSelect(
                    value: assistants[safeAsst],
                    onTap: () => _pick('Asisten Pengganti', assistants,
                        safeAsst, (i) {
                      _asst = i;
                      _ganti = 0;
                    }),
                  ),
                ),
                PrakField(
                  label: 'Jadwal Pengganti',
                  child: PrakSelect(
                    value: replLabels.isEmpty
                        ? 'Tidak ada jadwal yang bisa ditukar'
                        : replLabels[safeGanti],
                    onTap: () {
                      if (replLabels.isEmpty) return;
                      _pick('Jadwal Pengganti', replLabels, safeGanti,
                          (i) => _ganti = i);
                    },
                  ),
                ),
                PrakField(
                  label: 'Alasan :',
                  child: PrakTextArea(
                    controller: _alasan,
                    hint: 'Tulis alasan penukaran jadwal...',
                  ),
                ),
              ],
            ),
            const PrakNotice.info(
              icon: 'bell',
              text: 'Asisten tujuan menerima notifikasi dan harus menyetujui '
                  'sebelum jadwal berubah.',
            ),
            LabPrimaryButton(
              icon: 'send',
              label: 'Kirim Permintaan',
              large: true,
              onTap: () {
                if (replacements.isEmpty) {
                  labToast(
                    context,
                    myShifts.isEmpty
                        ? 'Kamu tidak punya jadwal mengajar untuk ditukar'
                        : 'Pilih asisten atau jadwal lain yang bisa ditukar',
                    error: true,
                  );
                  return;
                }
                _kirim(myShifts, assistants, replacements);
              },
            ),
          ],
        );
      },
    );
  }
}
