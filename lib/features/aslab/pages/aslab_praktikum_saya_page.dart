import 'package:flutter/material.dart';

import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/praktikan_session_window.dart';
import '../../praktikan/widgets/course_filter.dart';
import '../../praktikan/widgets/list_filter.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';

/// Halaman Praktikum Saya Asisten Lab.
class AslabPraktikumSayaPage extends StatefulWidget {
  final AslabNav nav;
  const AslabPraktikumSayaPage({super.key, required this.nav});

  @override
  State<AslabPraktikumSayaPage> createState() => _AslabPraktikumSayaPageState();
}

class _AslabPraktikumSayaPageState extends State<AslabPraktikumSayaPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  static const List<CourseFilterOption> _sorts = [
    CourseFilterOption(CourseSort.standard, 'Urutan Default'),
    CourseFilterOption(CourseSort.next, 'Jadwal Mengajar Terdekat'),
    CourseFilterOption(CourseSort.mostMeetings, 'Pertemuan Terbanyak'),
    CourseFilterOption(CourseSort.fewestMeetings, 'Pertemuan Tersedikit'),
    CourseFilterOption(CourseSort.az, 'Nama A–Z'),
    CourseFilterOption(CourseSort.za, 'Nama Z–A'),
  ];
  CourseFilter _filter = const CourseFilter();

  @override
  void initState() {
    super.initState();
    PraktikumSyncService.instance.addListener(_onSync);
    JadwalSyncService.instance.addListener(_onSync);
    PraktikumSyncService.instance.refreshFromBackend();
  }

  void _onSync() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    PraktikumSyncService.instance.removeListener(_onSync);
    JadwalSyncService.instance.removeListener(_onSync);
    _search.dispose();
    super.dispose();
  }

  /// Label kelas persis seperti di kartu ("Kom C (C1 & C2)").
  static String _kelasLabel(String kelas) =>
      kelas.contains(' - ') ? kelas.split(' - ').last : kelas;

  /// Fakta filter diambil dari isi kartu: jadwal, ruangan, kelas, dan
  /// jumlah pertemuan.
  Map<String, CourseFacts> _facts(List<AslabCourse> courses) {
    final now = PrakSessionWindow.wib(DateTime.now());
    final slots = JadwalSyncService.instance.schedules;
    return {
      for (final c in courses)
        c.id: () {
          final sch = CourseFacts.schedule(
            slots.where((s) => s.courseId == c.id),
            now,
            fallbackText: c.jadwal,
          );
          return CourseFacts(
            name: c.name,
            days: sch.days,
            minutesUntilNext: sch.minutes,
            room: c.room.trim().isEmpty ? null : c.room,
            group: c.kelas.trim().isEmpty ? null : _kelasLabel(c.kelas),
            meetings: c.meetings.length,
          );
        }(),
    };
  }

  Future<void> _openFilter(Map<String, CourseFacts> facts) async {
    final f = await showCourseFilterSheet(
      context,
      current: _filter,
      sorts: _sorts,
      days: {for (final x in facts.values) ...x.days},
      rooms: {
        for (final x in facts.values)
          if (x.room != null) x.room!,
      },
      groups: {
        for (final x in facts.values)
          if (x.group != null) x.group!,
      },
    );
    if (f != null && mounted) setState(() => _filter = f);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final all = PraktikumSyncService.instance.aslabCourses;
    final facts = _facts(all);
    final searched = all
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();
    final courses = applyCourseFilter(searched, (c) => facts[c.id]!, _filter);
    return LabTabBody(
      children: [
        const LabTitle(
          title: 'Praktikum Saya',
          subtitle: 'Praktikum yang anda ampu Semester Ganjil 2026/2027',
        ),
        PrakSearchField(
          hint: 'Cari praktikum...',
          controller: _search,
          onChanged: (v) => setState(() => _query = v),
          onFilter: () => _openFilter(facts),
          filterActive: !_filter.isDefault,
        ),
        if (_filter.narrows)
          FilterSummaryRow(
            noun: 'praktikum',
            shown: courses.length,
            total: searched.length,
            onClear: () =>
                setState(() => _filter = CourseFilter(sort: _filter.sort)),
          ),
        if (courses.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
                _filter.narrows && searched.isNotEmpty
                    ? 'Tidak ada praktikum yang cocok dengan filter.'
                    : 'Praktikum tidak ditemukan.',
                textAlign: TextAlign.center,
                style: labText(12, c: ItlgColors.textSubtle)),
          )
        else
          AslabCourseGrid(
            courses: courses,
            thirdMeta: (c) => ('door', c.room),
            onTap: (c) => widget.nav.detailPraktikum(context, c),
          ),
      ],
    );
  }
}

/// Dua kartu praktikum berdampingan (dipakai juga di Absensi).
class AslabCourseGrid extends StatelessWidget {
  final List<AslabCourse> courses;
  final (String, String) Function(AslabCourse) thirdMeta;
  final ValueChanged<AslabCourse> onTap;

  const AslabCourseGrid({
    super.key,
    required this.courses,
    required this.thirdMeta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return LabColumn(
      gap: 14,
      children: [
        for (var row = 0; row < courses.length; row += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var col = 0; col < 2; col++) ...[
                  if (col > 0) const SizedBox(width: 14),
                  Expanded(
                    child: (row + col) < courses.length
                        ? _CourseCard(
                            course: courses[row + col],
                            third: thirdMeta(courses[row + col]),
                            onTap: () => onTap(courses[row + col]),
                          )
                        : const SizedBox.shrink(),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _CourseCard extends StatelessWidget {
  final AslabCourse course;
  final (String, String) third;
  final VoidCallback onTap;

  const _CourseCard({
    required this.course,
    required this.third,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 270),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: PrakNeu.card(radius: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const NeuIconTile('book_open'),
                LabTag.blue(
                  course.kelas.contains(' - ')
                      ? course.kelas.split(' - ').last
                      : course.kelas,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Praktikum\n${course.name}',
                style: labText(16, w: kBold, c: Colors.black)),
            const SizedBox(height: 10),
            const PrakDivider(),
            const SizedBox(height: 10),
            LabColumn(
              gap: 6,
              children: [
                LabMeta(icon: 'clock', text: course.jadwal),
                LabMeta(icon: third.$1, text: third.$2),
              ],
            ),
            const SizedBox(height: 10),
            NeuProgress(
              label: 'Pertemuan',
              value: '${course.meetings.length} / 12',
              fraction: (course.meetings.length / 12).clamp(0.0, 1.0),
            ),
          ],
        ),
      ),
    );
  }
}
