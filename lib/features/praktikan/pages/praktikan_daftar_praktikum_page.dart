import 'package:flutter/material.dart';

import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_nav.dart';
import '../praktikan_session_window.dart';
import '../praktikan_store.dart';
import '../widgets/course_filter.dart';
import '../widgets/list_filter.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Daftar Praktikum Praktikan.
class PraktikanDaftarPraktikumPage extends StatefulWidget {
  final PraktikanNav nav;
  const PraktikanDaftarPraktikumPage({super.key, required this.nav});

  @override
  State<PraktikanDaftarPraktikumPage> createState() =>
      _PraktikanDaftarPraktikumPageState();
}

class _PraktikanDaftarPraktikumPageState
    extends State<PraktikanDaftarPraktikumPage> {
  final PraktikumSyncService _sync = PraktikumSyncService.instance;
  final TextEditingController _search = TextEditingController();
  String _query = '';

  static const List<CourseFilterOption> _sorts = [
    CourseFilterOption(CourseSort.standard, 'Urutan Default'),
    CourseFilterOption(CourseSort.next, 'Jadwal Terdekat'),
    CourseFilterOption(CourseSort.mostMeetings, 'Pertemuan Terbanyak'),
    CourseFilterOption(CourseSort.fewestMeetings, 'Pertemuan Tersedikit'),
    CourseFilterOption(CourseSort.az, 'Nama A–Z'),
    CourseFilterOption(CourseSort.za, 'Nama Z–A'),
  ];
  CourseFilter _filter = const CourseFilter();

  @override
  void initState() {
    super.initState();
    _sync.addListener(_onSyncChanged);
    JadwalSyncService.instance.addListener(_onSyncChanged);
    _sync.refreshFromBackend();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    JadwalSyncService.instance.removeListener(_onSyncChanged);
    _search.dispose();
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  /// Fakta filter diambil dari isi kartu: jadwal, ruangan, asisten, dan
  /// jumlah pertemuan.
  Map<String, CourseFacts> _facts(List<PrakCourse> courses) {
    final now = PrakSessionWindow.wib(DateTime.now());
    final slots = JadwalSyncService.instance.schedules;
    return {
      for (final c in courses)
        c.id: () {
          final sch = CourseFacts.schedule(
            slots.where((s) => s.courseId == c.id),
            now,
            fallbackText: c.jadwalDaftar,
          );
          return CourseFacts(
            name: c.name,
            days: sch.days,
            minutesUntilNext: sch.minutes,
            room: c.room.trim().isEmpty ? null : c.room,
            group: c.asisten.trim().isEmpty ? null : c.asisten,
            meetings: c.meetings.length.clamp(0, 12),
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
      groupTitle: 'Asisten',
    );
    if (f != null && mounted) setState(() => _filter = f);
  }

  @override
  Widget build(BuildContext context) {
    final q = _query.trim().toLowerCase();
    final all = _sync.courses;
    final facts = _facts(all);
    final searched = all
        .where((c) => q.isEmpty || c.name.toLowerCase().contains(q))
        .toList();
    final courses = applyCourseFilter(searched, (c) => facts[c.id]!, _filter);

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(16, labTopBarHeight(context) + 16, 16, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Daftar Praktikum',
            style: labText(22, w: kBold, c: Colors.black),
          ),
          const SizedBox(height: 6),
          Text(
            'Daftar Praktikum Semester Ganjil 2026/2027',
            style: labText(14, c: Colors.black),
          ),
          const SizedBox(height: 21),
          PrakSearchField(
            hint: 'Cari mata kuliah praktikum...',
            controller: _search,
            compact: true,
            onChanged: (v) => setState(() => _query = v),
            onFilter: () => _openFilter(facts),
            filterActive: !_filter.isDefault,
          ),
          const SizedBox(height: 16),
          if (_filter.narrows) ...[
            FilterSummaryRow(
              noun: 'praktikum',
              shown: courses.length,
              total: searched.length,
              onClear: () =>
                  setState(() => _filter = CourseFilter(sort: _filter.sort)),
            ),
            const SizedBox(height: 12),
          ],
          if (courses.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                _filter.narrows && searched.isNotEmpty
                    ? 'Tidak ada praktikum yang cocok dengan filter.'
                    : 'Praktikum tidak ditemukan.',
                textAlign: TextAlign.center,
                style: labText(12, c: ItlgColors.textSubtle),
              ),
            )
          else
            for (var row = 0; row < courses.length; row += 2) ...[
              if (row > 0) const SizedBox(height: 14),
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
                                onTap: () => widget.nav.detailPraktikum(
                                  context,
                                  courses[row + col],
                                ),
                              )
                            : const SizedBox.shrink(),
                      ),
                    ],
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

/// Kartu praktikum.
class _CourseCard extends StatelessWidget {
  final PrakCourse course;
  final VoidCallback onTap;
  const _CourseCard({required this.course, required this.onTap});

  Widget _meta(String icon, double size, String text, Color color) {
    return SizedBox(
      height: 14,
      child: Row(
        children: [
          SizedBox(
            width: 12,
            child: Align(
              alignment: Alignment.centerLeft,
              child: LabIcon(icon, size: size, color: ItlgColors.textSubtle),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: labText(11, w: kMedium, c: color),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Hitung jumlah pertemuan dari data praktikum aktif
    final meetingCount = course.meetings.length.clamp(0, 12);
    final lastModul = course.meetings.isEmpty
        ? 0
        : course.meetings.map((m) => m.number).reduce((a, b) => a > b ? a : b);
    // Susunan informasi kartu praktikum
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        constraints: const BoxConstraints(minHeight: 258),
        padding: const EdgeInsets.only(top: 18, bottom: 20),
        decoration: PrakNeu.card(radius: 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const PrakBookTile(),
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: PrakTag17('Modul $lastModul'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.only(left: 12, right: 6),
              child: Text(
                'Praktikum \n${course.name}',
                style: labText(16, w: kBold, c: Colors.black),
              ),
            ),
            const SizedBox(height: 16),
            const Spacer(),
            Container(
              margin: const EdgeInsets.only(left: 15, right: 17),
              padding: const EdgeInsets.only(top: 8),
              decoration: const BoxDecoration(
                border: Border(
                  top: BorderSide(color: PrakNeu.divider, width: 1),
                ),
              ),
              child: LabColumn(
                gap: 6,
                children: [
                  _meta('m_person_small', 9.3, course.asisten, PrakColors.ink),
                  _meta(
                    'm_clock',
                    11.7,
                    course.jadwalDaftar,
                    ItlgColors.textSubtle,
                  ),
                  _meta('m_door', 10.5, course.room, ItlgColors.textSubtle),
                ],
              ),
            ),
            const SizedBox(height: 17),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LabColumn(
                gap: 4,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Pertemuan',
                          style: labText(10, c: ItlgColors.textSubtle),
                        ),
                      ),
                      Text(
                        '$meetingCount / 12',
                        style: labText(10, w: kSemiBold, c: PrakColors.ink),
                      ),
                    ],
                  ),
                  PrakTrack(
                    fraction: meetingCount / 12,
                    color: LabColors.green,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
