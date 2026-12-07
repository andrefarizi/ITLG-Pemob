// Kemampuan Gyro untuk peran Laboran.
import 'package:flutter/widgets.dart';

import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/services/lab_desk_sync_service.dart';
import '../../../core/services/shift_sync_service.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/laboran_store.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/praktikan_store.dart';
import '../../shared/ubah_kata_sandi_page.dart';
import '../agent/gyro_common.dart';
import '../agent/gyro_host.dart';
import '../agent/gyro_types.dart';
import '../brain/gyro_entities.dart';
import '../brain/gyro_match.dart';

class GyroLaboranAdapter extends GyroRoleAdapter {
  final BuildContext Function() rootContext;
  final void Function(int tab) goTab;
  final void Function([String? lab]) openDenah;
  final void Function() openPresensi;
  final void Function(LabTicket ticket) openTicket;
  final void Function() openNotifikasi;

  /// Store halaman Laboran (untuk menyelaraskan kode akses yang dibuat Gyro).
  final LaboranStore? store;

  /// Indeks tab di LaboranShell.
  static const int tabTiket = 1;
  static const int tabRuangan = 2;
  static const int tabInventaris = 3;

  GyroLaboranAdapter({
    required this.rootContext,
    required this.goTab,
    required this.openDenah,
    required this.openPresensi,
    required this.openTicket,
    required this.openNotifikasi,
    this.store,
  });

  @override
  String get role => 'laboran';

  LabDeskSyncService get _desk => LabDeskSyncService.instance;

  static const List<String> labs = [
    'Lab Jaringan 1',
    'Lab Jaringan 2',
    'Lab Jaringan 3',
    'Lab Jaringan 4',
  ];

  @override
  List<GyroCourseRef> get courses => const [];

  @override
  List<String> get starterSuggestions => const [
    'Berapa laporan kerusakan baru?',
    'Permintaan ruangan',
    'Berapa meja rusak di Lab Jaringan 1?',
    'Buat kode presensi asisten',
    'Denah meja Lab Jaringan 2',
  ];

  @override
  String get capabilitySummary =>
      'cek dan membuka laporan kerusakan (termasuk per kode LK), permintaan peminjaman ruangan, '
      'kesiapan meja dan software tiap Lab Jaringan, denah meja, presensi dan kode akses asisten, '
      'serta inventaris perangkat';

  @override
  void openTab(int tab) => goTab(tab);

  @override
  Future<void> openNotifications() async => openNotifikasi();

  @override
  Future<void> openChangePassword() =>
      labPush(rootContext(), UbahKataSandiPage(onLogoTap: () => goTab(0)));

  String _lab(GyroEntities e) => e.labName ?? labs.first;

  @override
  Future<GyroReply?> handle(GyroRequest r) async {
    final e = r.e;
    if (e.ticketCode != null &&
        (r.intent == 'l_buka_laporan' || r.intent == 'l_laporan_kerusakan')) {
      final upd = _ticketUpdate(r, e.ticketCode!);
      if (upd != null) return upd;
    }
    switch (r.intent) {
      case 'l_laporan_kerusakan':
        final baru = _desk.ticketCountByStatus(0);
        final proses = _desk.ticketCountByStatus(1);
        final selesai = _desk.ticketCountByStatus(2);
        final list = _desk.ticketsByStatus(0);
        return GyroReply(
          baru == 0
              ? 'Tidak ada laporan kerusakan baru. $proses laporan sedang ditangani.'
              : 'Ada $baru laporan kerusakan baru dan $proses sedang ditangani. Terbaru: ${list.first.title} di ${list.first.place}.',
          cards: [
            GyroCard(
              title: 'Laporan Kerusakan',
              rows: [
                GyroInfoRow(icon: 'ticket', title: 'Baru', trailing: '$baru'),
                GyroInfoRow(
                  icon: 'wrench_outline',
                  title: 'Ditangani',
                  trailing: '$proses',
                ),
                GyroInfoRow(
                  icon: 'circle_check',
                  title: 'Selesai',
                  trailing: '$selesai',
                ),
              ],
            ),
            if (list.isNotEmpty)
              GyroCard(
                title: 'Laporan Baru',
                rows: [
                  for (final t in list.take(4))
                    GyroInfoRow(
                      icon: t.icon,
                      title: t.title,
                      subtitle: t.place,
                      trailing: t.time,
                    ),
                ],
              ),
          ],
          navigate: () async => goTab(tabTiket),
          navigateLabel: 'Buka Perbaikan',
        );

      case 'l_buka_laporan':
        final code = e.ticketCode;
        if (code == null) {
          // Tanpa kode: cari dari meja/lab atau judul yang disebut
          // ("buka laporan monitor mati meja 5 lab 2").
          final pool = _desk.allTickets
              .where(
                (t) =>
                    (e.desk == null || t.deskNumber == e.desk) &&
                    (e.labName == null || t.labName == e.labName),
              )
              .toList();
          final byTitle = GyroMatch.find<LabTicketRecord>(
            r.text,
            pool,
            (t) => [t.title, t.category],
            ignore: e.labName,
          );
          final pick =
              byTitle.best?.item ??
              ((e.desk != null || e.labName != null) && pool.length == 1
                  ? pool.first
                  : null);
          if (pick != null) {
            final t = pick.toLabTicket();
            return GyroReply(
              'Membuka laporan ${pick.ticketCode}: ${t.title} di ${t.place}.',
              navigate: () async => openTicket(t),
              navigateLabel: 'Buka ${pick.ticketCode}',
              autoNavigate: true,
            );
          }
          final cands = byTitle.isAmbiguous
              ? [for (final h in byTitle.ambiguous) h.item]
              : (e.desk != null || e.labName != null
                    ? pool
                    : const <LabTicketRecord>[]);
          if (cands.isNotEmpty) {
            return GyroReply(
              'Ada ${cands.length} laporan yang cocok. Yang mana?',
              cards: [
                GyroCard(
                  title: 'Laporan Cocok',
                  rows: [
                    for (final x in cands.take(5))
                      GyroInfoRow(
                        icon: x.icon,
                        title: x.title,
                        subtitle: '${x.ticketCode} • ${x.labName}',
                      ),
                  ],
                ),
              ],
              suggestions: [
                for (final x in cands.take(4)) 'Buka laporan ${x.ticketCode}',
              ],
              emote: 'confused',
            );
          }
          return const GyroReply(
            'Sebutkan kode atau judul laporannya ya, misalnya "buka laporan LK 0012" '
            'atau "buka laporan monitor mati meja 5".',
          );
        }
        final rec = _desk.ticketByCode(code);
        if (rec == null) {
          return GyroReply(
            'Laporan $code tidak aku temukan.',
            suggestions: const ['Laporan kerusakan'],
          );
        }
        final t = rec.toLabTicket();
        return GyroReply(
          'Membuka laporan $code: ${t.title} di ${t.place}.',
          navigate: () async => openTicket(t),
          navigateLabel: 'Buka $code',
          autoNavigate: true,
        );

      case 'l_ruangan':
        final waiting = JadwalSyncService.instance.roomRequests
            .where((x) => x.status == RoomStatus.menunggu)
            .toList();
        return GyroReply(
          waiting.isEmpty
              ? 'Tidak ada permintaan ruangan yang menunggu.'
              : 'Ada ${waiting.length} permintaan ruangan menunggu persetujuan.',
          cards: [
            if (waiting.isNotEmpty)
              GyroCard(
                title: 'Permintaan Ruangan',
                rows: [
                  for (final x in waiting.take(4))
                    GyroInfoRow(
                      icon: 'door',
                      title: x.labName,
                      subtitle:
                          '${x.requesterName} • ${x.dateLabel} ${x.timeRange}',
                    ),
                ],
              ),
          ],
          navigate: () async => goTab(tabRuangan),
          navigateLabel: 'Buka Ruangan',
        );

      case 'l_inventaris':
        final lab = _lab(e);
        final desks = _desk.inventoryDesks(lab);
        final broken = desks.where((d) => d.status == PrakDesk.broken).length;
        final sw = _desk.softwareReadinessPct(lab);
        return GyroReply(
          '$lab punya ${desks.length} PC, $broken perlu perbaikan, kesiapan software $sw%.',
          cards: [
            GyroCard(
              title: 'Inventaris $lab',
              rows: [
                GyroInfoRow(
                  icon: 'desktop_device',
                  title: 'Total PC',
                  trailing: '${desks.length}',
                ),
                GyroInfoRow(
                  icon: 'triangle_alert',
                  title: 'Perlu perbaikan',
                  trailing: '$broken',
                ),
                GyroInfoRow(
                  icon: 'code_tags',
                  title: 'Kesiapan software',
                  trailing: '$sw%',
                ),
              ],
            ),
          ],
          navigate: () async => goTab(tabInventaris),
          navigateLabel: 'Buka Inventaris',
        );

      case 'l_denah':
        final lab = _lab(e);
        if (e.desk != null) {
          final rec = _desk.deskRecord(e.desk!, labName: lab);
          final who = rec?.bookedByName;
          final st = rec?.status;
          final text = rec == null
              ? 'Meja ${e.desk} tidak ada di $lab.'
              : st == PrakDesk.taken
              ? 'Meja ${e.desk} di $lab sedang dipakai ${who ?? 'praktikan'}.'
              : st == PrakDesk.broken
              ? 'Meja ${e.desk} di $lab sedang rusak.'
              : 'Meja ${e.desk} di $lab kosong.';
          return GyroReply(
            text,
            navigate: () async => openDenah(lab),
            navigateLabel: 'Buka Denah',
          );
        }
        return GyroReply(
          'Membuka denah meja $lab.',
          navigate: () async => openDenah(lab),
          navigateLabel: 'Buka Denah',
          autoNavigate: true,
        );

      case 'l_meja_rusak':
        final target = e.labName != null ? [e.labName!] : labs;
        final rows = <GyroInfoRow>[];
        var total = 0;
        for (final lab in target) {
          final map = _desk.deskStatusMap(labName: lab);
          final broken = map.values.where((v) => v == PrakDesk.broken).length;
          final taken = map.values.where((v) => v == PrakDesk.taken).length;
          total += broken;
          rows.add(
            GyroInfoRow(
              icon: broken > 0 ? 'triangle_alert' : 'circle_check',
              title: lab,
              subtitle:
                  '$taken dipakai • ${map.length - taken - broken} kosong',
              trailing: '$broken rusak',
            ),
          );
        }
        return GyroReply(
          target.length == 1
              ? 'Di ${target.first} ada $total meja yang rusak.'
              : 'Total $total meja rusak di ${target.length} lab.',
          cards: [GyroCard(title: 'Kesiapan Meja', rows: rows)],
          navigate: () async => openDenah(target.first),
          navigateLabel: 'Buka Denah',
        );

      case 'l_presensi_asisten':
        final shift = ShiftSyncService.instance;
        if (RegExp(
              r'\b(buat|bikin|buatkan|generate|ganti|ubah|perbarui|baru|reset|refresh)\b',
            ).hasMatch(r.text.toLowerCase()) &&
            r.text.toLowerCase().contains('kode')) {
          final before = shift.accessCode;
          return GyroReply(
            'Buat kode akses presensi asisten yang baru? Kode lama ($before) tidak berlaku lagi.',
            pending: GyroPendingAction(
              title: 'Buat kode akses baru',
              detail: 'Kode saat ini: $before',
              confirmLabel: 'Ya, Buat',
              run: () async {
                final code = await shift.generateAccessCode(
                  generatedBy: AuthController.instance.userName,
                );
                store?.accessCode = code;
                return GyroReply(
                  'Kode akses baru: $code. Asisten sudah bisa presensi dengan kode ini.',
                  happy: true,
                  navigate: () async => openPresensi(),
                  navigateLabel: 'Buka Presensi Asisten',
                  autoNavigate: true,
                  trace: GyroTrace(
                    kind: 'ubah',
                    title: 'Gyro membuat kode akses asisten baru',
                    changes: [GyroChange('Kode akses', code, before: before)],
                  ),
                );
              },
            ),
          );
        }
        final today = shift.shiftsForDay(GyroCommon.todayIndex());
        final hadir = today.where((s) => s.attendanceStatus == 'hadir').length;
        return GyroReply(
          today.isEmpty
              ? 'Hari ini tidak ada jadwal mengajar asisten. Kode akses aktif: ${shift.accessCode}.'
              : '$hadir dari ${today.length} asisten sudah presensi hari ini. Aku buka halaman presensi asisten untuk menampilkan QR atau membuat kode baru.',
          cards: [
            if (today.isNotEmpty)
              GyroCard(
                title: 'Presensi Asisten Hari Ini',
                rows: [
                  for (final s in today.take(6))
                    GyroInfoRow(
                      icon: s.attendanceStatus == 'hadir'
                          ? 'circle_check'
                          : 'clock',
                      title: s.asistenName,
                      subtitle: '${s.courseName} • ${s.timeRange}',
                      trailing: s.attendanceStatus == 'hadir'
                          ? (s.checkInTime ?? 'Hadir')
                          : 'Belum',
                    ),
                ],
              ),
          ],
          navigate: () async => openPresensi(),
          navigateLabel: 'Buka Presensi Asisten',
          autoNavigate:
              r.text.toLowerCase().contains('kode') ||
              r.text.toLowerCase().contains('qr'),
        );

      case 'l_tambah_perangkat':
        return GyroReply(
          'Aku buka Inventaris. Pilih lab lalu tekan "Tambah Perangkat" ya.',
          navigate: () async => goTab(tabInventaris),
          navigateLabel: 'Buka Inventaris',
          autoNavigate: true,
        );
    }
    return null;
  }

  /// "tandai LK 0012 selesai" / "laporan LK 7 sedang ditangani".
  GyroReply? _ticketUpdate(GyroRequest r, String code) {
    final t = ' ${r.text.toLowerCase()} ';
    int? target;
    if (RegExp(
      r'\b(selesai|beres|sudah (di)?perbaiki|tuntas|done|tutup)\b',
    ).hasMatch(t)) {
      target = 2;
    } else if (RegExp(
      r'\b(ditangani|tangani|proses|diproses|dikerjakan|kerjakan|sedang (di)?perbaiki)\b',
    ).hasMatch(t)) {
      target = 1;
    } else if (RegExp(r'\b(baru lagi|buka lagi|kembalikan)\b').hasMatch(t)) {
      target = 0;
    }
    if (target == null ||
        !RegExp(
          r'\b(tandai|ubah|ganti|set|jadikan|update|status|sudah|udah|lagi|sedang)\b',
        ).hasMatch(t)) {
      return null;
    }
    final rec = _desk.ticketByCode(code);
    if (rec == null)
      return GyroReply(
        'Laporan $code tidak aku temukan.',
        suggestions: const ['Laporan kerusakan'],
      );
    const names = ['Baru', 'Ditangani', 'Selesai'];
    final before = rec.status;
    final to = target;
    if (before == to) {
      return GyroReply(
        'Laporan $code sudah berstatus ${names[to]}.',
        navigate: () async => openTicket(rec.toLabTicket()),
        navigateLabel: 'Buka $code',
      );
    }
    final note = to == 2
        ? 'Sudah diperbaiki (ditandai lewat Gyro).'
        : to == 1
        ? 'Sedang ditangani (ditandai lewat Gyro).'
        : rec.handlingNote;
    return GyroReply(
      'Ubah status laporan $code (${rec.title} • ${rec.labName}) dari ${names[before]} menjadi ${names[to]}?',
      pending: GyroPendingAction(
        title: 'Tandai $code ${names[to]}',
        detail: '${rec.title} • ${rec.labName}',
        confirmLabel: 'Ya, Ubah',
        run: () async {
          final oldNote = rec.handlingNote;
          await _desk.updateTicketStatus(
            ticketCode: code,
            status: to,
            handlingNote: note,
          );
          final fresh = _desk.ticketByCode(code) ?? rec;
          return GyroReply(
            'Status laporan $code sekarang ${names[to]}.',
            happy: to == 2,
            navigate: () async => openTicket(fresh.toLabTicket()),
            navigateLabel: 'Buka $code',
            autoNavigate: true,
            trace: GyroTrace(
              kind: 'ubah',
              title: 'Gyro mengubah status laporan $code',
              subtitle: '${rec.title} • ${rec.labName}',
              changes: [
                GyroChange('Status', names[to], before: names[before]),
                if (note != oldNote)
                  GyroChange(
                    'Catatan penanganan',
                    note,
                    before: oldNote.isEmpty ? '—' : oldNote,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
