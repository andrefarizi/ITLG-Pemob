import 'package:flutter/material.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/notification_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../shared/profil_data.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../dosen_shell.dart';

/// Halaman Beranda Dosen.
class DosenBerandaPage extends StatelessWidget {
  final ValueChanged<int> onOpenTab;
  final VoidCallback onOpenNotifikasi;

  const DosenBerandaPage({
    super.key,
    required this.onOpenTab,
    required this.onOpenNotifikasi,
  });

  @override
  Widget build(BuildContext context) {
    void toValidasi() => onOpenTab(DosenShell.tabValidasi);
    void toPeringatan() => onOpenTab(DosenShell.tabPeringatan);
    final praktikumSync = PraktikumSyncService.instance;
    final nilaiSync = NilaiSyncService.instance;
    final presensiSync = PresensiSyncService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([praktikumSync, nilaiSync, presensiSync]),
      builder: (context, _) {
        final courses = praktikumSync.courses;
        // Statistik SELURUH kelas dari data nyata
        final attendPcts = [
          for (final c in courses) presensiSync.attendancePercentForCourse(c.id),
        ].whereType<int>().toList();
        final attendAllPct = attendPcts.isEmpty
            ? null
            : (attendPcts.reduce((a, b) => a + b) / attendPcts.length).round();
        final recordTotal = courses.fold<int>(
            0, (sum, c) => sum + presensiSync.recordCountForCourse(c.id));
        final attendTrend = recordTotal == 0
            ? 'Belum ada catatan presensi'
            : 'Dari $recordTotal catatan presensi';

        final avgs = [
          for (final c in courses) praktikumSync.classAverageScoreForCourse(c.id),
        ].whereType<double>().toList();
        final avgAllNum = avgs.isEmpty
            ? null
            : avgs.reduce((a, b) => a + b) / avgs.length;
        final avgAllText = avgAllNum == null
            ? '-'
            : avgAllNum.toStringAsFixed(1).replaceAll('.', ',');
        final gradedTotal = courses.fold<int>(
            0, (sum, c) => sum + praktikumSync.gradedCountForCourse(c.id));
        final scoreTrend = gradedTotal == 0
            ? 'Belum ada tugas dinilai'
            : 'Dari $gradedTotal tugas dinilai';

        // Susun titik data grafik batang live untuk tiap grup praktikum
        String shortLabel(String courseId, String fallbackName) {
          switch (courseId) {
            case 'pemob':
              return 'Pemob';
            case 'desain':
              return 'Desain';
            case 'adj':
              return 'ADJ';
            case 'ml':
              return 'ML';
            default:
              return fallbackName.split(' ').first;
          }
        }

        final chartPoints = <_ChartPoint>[
          for (final c in courses)
            _ChartPoint(
              shortName: shortLabel(c.id, c.name),
              fullName: c.name,
              kehadiranPct:
                  (presensiSync.attendancePercentForCourse(c.id) ?? 0).toDouble(),
              nilaiAvg: (praktikumSync.classAverageScoreForCourse(c.id) ?? 0)
                  .clamp(0.0, 100.0)
                  .toDouble(),
            ),
        ];

        final activeWeek = presensiSync.activeSession.meetingNumber;
        final pendingVal = nilaiSync.pendingValidationCount;

        return LabTabBody(
          children: [
            _Greeting(onBell: onOpenNotifikasi),
            _EqualRow(
              children: [
                _MetricCard(
                  icon: 'people_group',
                  label: 'Tingkat Kehadiran',
                  value: attendAllPct == null ? '-' : '$attendAllPct%',
                  valueColor: ItlgColors.primary,
                  trend: attendTrend,
                  onTap: toPeringatan,
                ),
                _MetricCard(
                  icon: 'trophy',
                  label: 'Rata-rata Nilai',
                  value: avgAllText,
                  valueColor: ItlgColors.secondary,
                  trend: scoreTrend,
                  onTap: toPeringatan,
                ),
              ],
            ),
            _PerformaCard(
              points: chartPoints,
              weekLabel: 'Pertemuan $activeWeek',
            ),
            LabColumn(
              gap: 12,
              children: [
                Row(
                  children: [
                    const LabHeading(text: 'Grup Praktikum Diampu'),
                    const Spacer(),
                    Text('${courses.length} Grup',
                        style: labText(12, c: ItlgColors.primary)),
                  ],
                ),
                for (final c in courses)
                  Builder(
                    builder: (_) {
                      final pctVal =
                          presensiSync.attendancePercentForCourse(c.id);
                      final avgVal =
                          praktikumSync.classAverageScoreForCourse(c.id);
                      final pct = pctVal == null ? '-' : '$pctVal';
                      final avg =
                          avgVal == null ? '-' : avgVal.round().toString();
                      final ratingCount =
                          praktikumSync.ratingCountForCourse(c.id);
                      final ratingLabel =
                          praktikumSync.averageRatingLabelForCourse(c.id);
                      return _GroupItem(
                        title: '${c.name} • Kom C (C1 & C2)',
                        assistant: ratingCount > 0
                            ? '${c.asisten} • ★ $ratingLabel'
                            : c.asisten,
                        attendance: pct == '-' ? '-' : '$pct%',
                        score: avg,
                        onTap: () {
                          nilaiSync.selectCourse(c.id);
                          toValidasi();
                        },
                      );
                    },
                  ),
              ],
            ),
            LabColumn(
              gap: 12,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: LabHeading(text: 'Menu Dosen'),
                ),
                _EqualRow(
                  children: [
                    _MenuCard(
                      icon: 'clipboard',
                      badge: pendingVal > 0 ? '$pendingVal' : null,
                      title: 'Validasi Nilai Akhir',
                      subtitle: pendingVal > 0
                          ? '$pendingVal kelas menunggu'
                          : 'Semua kelas tervalidasi',
                      onTap: toValidasi,
                    ),
                    _MenuCard(
                      icon: 'download',
                      title: 'Generate Laporan',
                      subtitle: 'Spreadsheet atau PDF',
                      onTap: () => onOpenTab(DosenShell.tabLaporan),
                    ),
                  ],
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// Dua kartu sejajar dengan tinggi yang sama.
class _EqualRow extends StatelessWidget {
  final List<Widget> children;
  const _EqualRow({required this.children});

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: children[0]),
          const SizedBox(width: 14),
          Expanded(child: children[1]),
        ],
      ),
    );
  }
}

class _Greeting extends StatelessWidget {
  final VoidCallback onBell;
  const _Greeting({required this.onBell});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 89,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: ItlgColors.surfaceDark,
        borderRadius: BorderRadius.circular(24),
        boxShadow: ItlgShadows.outline,
      ),
      child: Row(
        children: [
          ListenableBuilder(
            listenable: ProfilData.dosen,
            builder: (_, __) => LabInitialAvatar(
              initials: ProfilData.dosen.initials,
              size: 64,
              hasPhotoBadge: ProfilData.dosen.photoSource != null,
              photoSource: ProfilData.dosen.photoSource,
            ),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Selamat Datang', style: labText(14, c: Colors.black)),
                const SizedBox(height: 2),
                ListenableBuilder(
                  listenable: ProfilData.dosen,
                  builder: (_, __) => Text(
                      ProfilData.dosen.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: labText(16, w: kBold, c: Colors.black)),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    const LabIcon('shield_check_outline',
                        size: 12, color: ItlgColors.textSubtle),
                    const SizedBox(width: 4),
                    Flexible(
                      child: Text('Dosen Pengampu • Ganjil 2026',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: labText(12, c: ItlgColors.textSubtle)),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ListenableBuilder(
            listenable: NotificationSyncService.instance,
            builder: (_, __) => LabBellButton(
              unreadCount:
                  NotificationSyncService.instance.unreadCountForRole('dosen'),
              onTap: onBell,
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu metrik: ikon, label, angka, tren hijau.
class _MetricCard extends StatelessWidget {
  final String icon;
  final String label;
  final String value;
  final Color valueColor;
  final String trend;
  final VoidCallback onTap;

  const _MetricCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.valueColor,
    required this.trend,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 148),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ItlgColors.surfaceDark,
          borderRadius: BorderRadius.circular(24),
          boxShadow: ItlgShadows.outline,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LabIconTile(icon),
            const SizedBox(height: 10),
            Text(label,
                style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
            const SizedBox(height: 2),
            Text(value, style: labText(27, w: kBold, c: valueColor)),
            const SizedBox(height: 10),
            LabMeta(icon: 'statistic_up', text: trend, color: LabColors.green),
          ],
        ),
      ),
    );
  }
}

class _ChartPoint {
  final String shortName;
  final String fullName;
  final double kehadiranPct;
  final double nilaiAvg;

  const _ChartPoint({
    required this.shortName,
    required this.fullName,
    required this.kehadiranPct,
    required this.nilaiAvg,
  });
}

class _PerformaCard extends StatelessWidget {
  final List<_ChartPoint> points;
  final String weekLabel;

  const _PerformaCard({
    required this.points,
    required this.weekLabel,
  });

  // Skala tinggi batang maksimum (100%) dan ruang label angka di atas batang.
  static const double _maxBarHeight = 104.0;
  static const double _plotHeight = 126.0;

  @override
  Widget build(BuildContext context) {
    return LabCard(
      children: [
        Row(
          children: [
            const LabSectionTitle(text: 'Performa per Grup'),
            const Spacer(),
            LabPill(icon: 'calendar', text: weekLabel),
          ],
        ),
        LabInsetBox(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
          child: Column(
            children: [
              SizedBox(
                height: _plotHeight,
                child: Stack(
                  children: [
                    for (final step in const [0.0, 0.25, 0.5, 0.75, 1.0])
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: step * _maxBarHeight,
                        child: Container(
                          height: 1,
                          color: const Color(0xFFE5E7EB),
                        ),
                      ),
                    Positioned.fill(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          for (var i = 0; i < points.length; i++) ...[
                            if (i > 0) const SizedBox(width: 8),
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: () {
                                  final p = points[i];
                                  final avgStr = p.nilaiAvg
                                      .toStringAsFixed(1)
                                      .replaceAll('.', ',');
                                  labToast(
                                    context,
                                    '${p.fullName} • Hadir ${p.kehadiranPct.round()}% • Nilai $avgStr',
                                  );
                                },
                                child: _BarGroup(
                                  kehadiranPct: points[i].kehadiranPct,
                                  nilaiAvg: points[i].nilaiAvg,
                                  maxBarHeight: _maxBarHeight,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (var i = 0; i < points.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        points[i].shortName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: labText(11, w: kSemiBold, c: ItlgColors.textMuted),
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: const [
                  _Legend(color: ItlgColors.primary, text: 'Kehadiran (%)'),
                  SizedBox(width: 16),
                  _Legend(color: ItlgColors.secondary, text: 'Rata-rata Nilai'),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _BarGroup extends StatelessWidget {
  final double kehadiranPct;
  final double nilaiAvg;
  final double maxBarHeight;

  const _BarGroup({
    required this.kehadiranPct,
    required this.nilaiAvg,
    required this.maxBarHeight,
  });

  @override
  Widget build(BuildContext context) {
    final hadirText = kehadiranPct > 0 ? '${kehadiranPct.round()}%' : '-';
    final nilaiText = nilaiAvg > 0 ? '${nilaiAvg.round()}' : '-';
    final hadirHeight =
        kehadiranPct > 0 ? (kehadiranPct / 100.0) * maxBarHeight : 2.0;
    final nilaiHeight =
        nilaiAvg > 0 ? (nilaiAvg / 100.0) * maxBarHeight : 2.0;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Flexible(
          child: _BarWithValue(
            valueText: hadirText,
            height: hadirHeight,
            active: kehadiranPct > 0,
            color: ItlgColors.primary,
          ),
        ),
        const SizedBox(width: 5),
        Flexible(
          child: _BarWithValue(
            valueText: nilaiText,
            height: nilaiHeight,
            active: nilaiAvg > 0,
            color: ItlgColors.secondary,
          ),
        ),
      ],
    );
  }
}

class _BarWithValue extends StatelessWidget {
  final String valueText;
  final double height;
  final bool active;
  final Color color;

  const _BarWithValue({
    required this.valueText,
    required this.height,
    required this.active,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            valueText,
            maxLines: 1,
            style: labText(
              10,
              w: kBold,
              c: active ? color : ItlgColors.textSubtle,
            ),
          ),
        ),
        const SizedBox(height: 4),
        _Bar(
          height: height,
          color: active ? color : const Color(0xFFD1D5DB),
        ),
      ],
    );
  }
}

/// Batang grafik analitik dengan sudut atas membulat halus (radius 6).
class _Bar extends StatelessWidget {
  final double height;
  final Color color;
  const _Bar({required this.height, required this.color});

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: height),
      duration: const Duration(milliseconds: 700),
      curve: const Interval(1 / 7, 1, curve: Curves.easeOut),
      builder: (context, h, _) => Container(
        width: 18,
        height: h,
        decoration: BoxDecoration(
          color: color,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(6)),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String text;
  const _Legend({required this.color, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(3),
          ),
        ),
        const SizedBox(width: 6),
        Text(text, style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
      ],
    );
  }
}

class _GroupItem extends StatelessWidget {
  final String title;
  final String assistant;
  final String attendance;
  final String score;
  final VoidCallback onTap;

  const _GroupItem({
    required this.title,
    required this.assistant,
    required this.attendance,
    required this.score,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LabListItem(
      leading: const LabIconTile('people_group'),
      title: title,
      subtitle: 'Asisten: $assistant',
      titleSize: 12,
      onTap: onTap,
      trailing: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(attendance,
              style: labText(12, w: kBold, c: ItlgColors.primary)),
          const SizedBox(height: 2),
          Text(score, style: labText(12, w: kBold, c: ItlgColors.secondary)),
        ],
      ),
    );
  }
}

class _MenuCard extends StatelessWidget {
  final String icon;
  final String? badge;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _MenuCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.badge,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 152),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: ItlgColors.surfaceDark,
          borderRadius: BorderRadius.circular(24),
          boxShadow: ItlgShadows.outline,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                LabIconTile(icon),
                const Spacer(),
                if (badge != null) LabTag.red(badge!),
              ],
            ),
            const SizedBox(height: 10),
            Text(title, style: labText(16, w: kBold, c: Colors.black)),
            const SizedBox(height: 4),
            Text(subtitle,
                style: labText(11, w: kMedium, c: ItlgColors.textSubtle)),
          ],
        ),
      ),
    );
  }
}
