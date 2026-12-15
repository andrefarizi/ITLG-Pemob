// Kemampuan Gyro untuk peran Dosen.
import 'package:flutter/widgets.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../auth/auth_controller.dart';
import '../../dosen/dosen_store.dart';
import '../../dosen/pages/dosen_rekap_nilai_page.dart';
import '../../dosen/pages/dosen_riwayat_page.dart';
import '../../praktikan/praktikan_store.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../shared/ubah_kata_sandi_page.dart';
import '../agent/gyro_host.dart';
import '../agent/gyro_types.dart';
import '../brain/gyro_entities.dart';
import '../brain/gyro_match.dart';

class GyroDosenAdapter extends GyroRoleAdapter {
  final BuildContext Function() rootContext;
  final DosenStore store;
  final void Function(int tab) goTab;
  final void Function() openNotifikasi;

  /// Indeks tab di DosenShell.
  static const int tabValidasi = 1;
  static const int tabLaporan = 2;
  static const int tabPeringatan = 3;

  GyroDosenAdapter({
    required this.rootContext,
    required this.store,
    required this.goTab,
    required this.openNotifikasi,
  });

  @override
  String get role => 'dosen';

  NilaiSyncService get _nilai => NilaiSyncService.instance;
  PraktikumSyncService get _prak => PraktikumSyncService.instance;

  @override
  List<GyroCourseRef> get courses => [
    for (final c in _prak.courses) GyroCourseRef(c.id, c.name),
  ];

  @override
  List<String> get starterSuggestions => const [
    'Rekap yang perlu divalidasi',
    'Mahasiswa berisiko',
    'Sanggahan yang menunggu',
    'Unduh laporan kehadiran PDF',
    'Jadwal praktikum hari ini',
  ];

  @override
  String get capabilitySummary =>
      'cek rekap nilai yang perlu divalidasi, sanggahan yang menunggu keputusan, mahasiswa berisiko '
      '(kehadiran di bawah 75% atau nilai di bawah 70), membuka rekap nilai per praktikum, '
      'laporan kehadiran/nilai/kedisiplinan asisten, riwayat unduhan, dan mengirim arahan ke asisten';

  @override
  void openTab(int tab) => goTab(tab);

  @override
  Future<void> openNotifications() async => openNotifikasi();

  @override
  Future<void> openChangePassword() =>
      labPush(rootContext(), UbahKataSandiPage(onLogoTap: () => goTab(0)));

  @override
  Future<GyroReply?> handle(GyroRequest r) async {
    final e = r.e;
    switch (r.intent) {
      case 'd_validasi':
        final act = _validateAction(r);
        if (act != null) return act;
        final rows = <GyroInfoRow>[];
        for (final c in _prak.courses) {
          if (e.courseId != null && c.id != e.courseId) continue;
          final v = _nilai.validationFor(c.id);
          final label = v.isValidated
              ? 'Tervalidasi'
              : v.isRevisionRequested
              ? 'Revisi diminta'
              : 'Menunggu';
          rows.add(
            GyroInfoRow(
              icon: v.isValidated ? 'circle_check' : 'shield_check_outline',
              title: c.name,
              trailing: label,
            ),
          );
        }
        final waiting = rows.where((x) => x.trailing == 'Menunggu').length;
        return GyroReply(
          waiting == 0
              ? 'Tidak ada rekap nilai yang menunggu validasi.'
              : 'Ada $waiting rekap nilai menunggu validasi Bapak/Ibu.',
          cards: [
            if (rows.isNotEmpty) GyroCard(title: 'Status Validasi', rows: rows),
          ],
          navigate: () async => goTab(tabValidasi),
          navigateLabel: 'Buka Validasi',
          autoNavigate: r.text.toLowerCase().contains('buka'),
        );

      case 'd_rekap_nilai':
        final courseId =
            e.courseId ??
            (_prak.courses.isNotEmpty ? _prak.courses.first.id : 'pemob');
        final name = e.courseName ?? _prak.courseById(courseId).name;
        return GyroReply(
          'Membuka rekap nilai $name.',
          navigate: () => labPush(
            rootContext(),
            DosenRekapNilaiPage(
              store: store,
              courseId: courseId,
              onLogoTap: () => goTab(0),
            ),
          ),
          navigateLabel: 'Rekap Nilai',
          autoNavigate: true,
        );

      case 'd_laporan':
        final t = r.text.toLowerCase();
        final jenis = t.contains('disiplin') || t.contains('asisten')
            ? 'Rekap Kedisiplinan Asisten'
            : t.contains('nilai')
            ? 'Nilai Akhir'
            : 'Kehadiran';
        final fmt = e.format == 'xlsx'
            ? 'Excel (XLSX)'
            : e.format == 'pdf'
            ? 'PDF'
            : null;
        return GyroReply(
          'Aku buka menu Laporan. Pilih jenis "$jenis"${fmt != null ? ' dengan format $fmt' : ''}, lalu tekan Unduh.',
          navigate: () async => goTab(tabLaporan),
          navigateLabel: 'Buka Laporan',
          autoNavigate: true,
        );

      case 'd_riwayat_unduhan':
        final list = _nilai.reportDownloads;
        return GyroReply(
          list.isEmpty
              ? 'Belum ada laporan yang diunduh.'
              : 'Unduhan terakhir: ${list.first.title}.',
          cards: [
            if (list.isNotEmpty)
              GyroCard(
                title: 'Riwayat Unduhan',
                rows: [
                  for (final d in list.take(4))
                    GyroInfoRow(
                      icon: 'download',
                      title: d.title,
                      subtitle: d.metaLabel,
                      trailing: d.format.toUpperCase(),
                    ),
                ],
              ),
          ],
          navigate: () => labPush(
            rootContext(),
            DosenRiwayatPage(store: store, onLogoTap: () => goTab(0)),
          ),
          navigateLabel: 'Buka Riwayat',
        );

      case 'd_peringatan':
        final risky = _nilai.liveAtRiskStudents(store.students);
        // "kondisi mahasiswa Budi Santoso" → mahasiswa itu saja.
        final named = GyroMatch.find<DosenStudent>(
          r.text,
          risky,
          (s) => [s.name, s.nim],
        ).best?.item;
        if (named != null) {
          return GyroReply(
            '${named.name} (${named.nim}, ${named.kelas}): kehadiran ${named.attendance}%, '
            'nilai ${named.score < 0 ? '-' : named.score}'
            '${named.highRisk ? ', berisiko tinggi' : ''}.',
            cards: [
              GyroCard(
                title: 'Mahasiswa Berisiko',
                rows: [
                  GyroInfoRow(
                    icon: 'triangle_alert',
                    title: named.name,
                    subtitle: '${named.nim} • ${named.kelas}',
                    trailing:
                        'Hadir ${named.attendance}% • Nilai ${named.score < 0 ? '-' : named.score}',
                  ),
                ],
              ),
            ],
            navigate: () async => goTab(tabPeringatan),
            navigateLabel: 'Buka Peringatan',
          );
        }
        return GyroReply(
          risky.isEmpty
              ? 'Tidak ada mahasiswa berisiko saat ini.'
              : 'Ada ${risky.length} mahasiswa perlu perhatian. Contohnya ${risky.first.name}: '
                    'kehadiran ${risky.first.attendance}%, nilai ${risky.first.score < 0 ? '-' : risky.first.score}.',
          cards: [
            if (risky.isNotEmpty)
              GyroCard(
                title: 'Mahasiswa Berisiko',
                rows: [
                  for (final s in risky.take(5))
                    GyroInfoRow(
                      icon: 'triangle_alert',
                      title: s.name,
                      subtitle: '${s.nim} • ${s.kelas}',
                      trailing:
                          'Hadir ${s.attendance}% • Nilai ${s.score < 0 ? '-' : s.score}',
                    ),
                ],
              ),
          ],
          navigate: () async => goTab(tabPeringatan),
          navigateLabel: 'Buka Peringatan',
        );

      case 'd_sanggahan':
        final n = _nilai.pendingDosenAppealCount;
        return GyroReply(
          n == 0
              ? 'Tidak ada sanggahan yang menunggu keputusan Bapak/Ibu.'
              : 'Ada $n sanggahan nilai yang sudah direkomendasikan asisten dan menunggu keputusan.',
          navigate: () async => goTab(tabValidasi),
          navigateLabel: 'Buka Validasi',
        );

      case 'd_hubungi':
        return GyroReply(
          'Untuk mengirim arahan, pilih mahasiswanya dulu di menu Peringatan, lalu tekan "Hubungi Asisten".',
          navigate: () async => goTab(tabPeringatan),
          navigateLabel: 'Buka Peringatan',
          autoNavigate: true,
        );
    }
    return null;
  }

  /// "validasi nilai Basis Data" → konfirmasi lalu kunci nilai.
  GyroReply? _validateAction(GyroRequest r) {
    final t = ' ${r.text.toLowerCase()} ';
    final command =
        RegExp(
          r'\b(validasi|validasikan|validasiin|sahkan|kunci|finalkan)\b',
        ).hasMatch(t) &&
        !RegExp(
          r'\b(belum|status|berapa|apa|cek|lihat|mana|apakah|udah|sudah)\b',
        ).hasMatch(t);
    if (!command) return null;
    final e = r.e;
    final waiting = [
      for (final c in _prak.courses)
        if (!_nilai.validationFor(c.id).isValidated) c,
    ];
    final targets = e.courseId != null
        ? waiting.where((c) => c.id == e.courseId).toList()
        : (waiting.length == 1 ? waiting : const <PrakCourse>[]);
    if (e.courseId != null && targets.isEmpty) {
      return GyroReply(
        'Nilai ${e.courseName ?? 'praktikum itu'} sudah tervalidasi sebelumnya.',
        navigate: () async => goTab(tabValidasi),
        navigateLabel: 'Buka Validasi',
      );
    }
    if (targets.isEmpty) {
      if (waiting.isEmpty)
        return const GyroReply('Semua rekap nilai sudah tervalidasi.');
      return GyroReply(
        'Praktikum mana yang mau divalidasi? Yang menunggu: ${waiting.map((c) => c.name).join(', ')}.',
        suggestions: [
          for (final c in waiting.take(3)) 'Validasi nilai ${c.name}',
        ],
      );
    }
    final c = targets.first;
    if (_nilai.pendingDosenAppealCount > 0) {
      return GyroReply(
        'Masih ada ${_nilai.pendingDosenAppealCount} sanggahan nilai yang menunggu keputusan Bapak/Ibu. '
        'Putuskan dulu sebelum validasi ya.',
        navigate: () async => goTab(tabValidasi),
        navigateLabel: 'Buka Validasi',
      );
    }
    final problem = _nilai.validationProblem(c.id);
    if (problem != null) {
      return GyroReply(
        '$problem (${c.name})',
        navigate: () async => goTab(tabValidasi),
        navigateLabel: 'Buka Validasi',
      );
    }
    return GyroReply(
      'Validasi nilai akhir ${c.name} (${c.kelas})? Nilai akan dikunci dan tidak bisa diubah asisten lagi.',
      pending: GyroPendingAction(
        title: 'Validasi nilai ${c.name}',
        detail: '${c.kelas} • tidak dapat dibatalkan dari aplikasi',
        confirmLabel: 'Ya, Validasi',
        run: () async {
          try {
            await _nilai.validateCourse(
              courseId: c.id,
              validatedBy: AuthController.instance.userName,
            );
          } on StateError catch (err) {
            return GyroReply(err.message);
          }
          store.validated = true;
          return GyroReply(
            'Nilai ${c.name} sudah tervalidasi dan bisa dilihat praktikan.',
            happy: true,
            navigate: () async => goTab(tabValidasi),
            navigateLabel: 'Lihat Validasi',
            autoNavigate: true,
            trace: GyroTrace(
              kind: 'ubah',
              title: 'Gyro memvalidasi nilai ${c.name}',
              subtitle: c.kelas,
              changes: const [
                GyroChange(
                  'Status validasi',
                  'Tervalidasi',
                  before: 'Menunggu',
                ),
                GyroChange('Nilai', 'Terkunci', before: 'Bisa diubah asisten'),
              ],
            ),
          );
        },
      ),
    );
  }
}
