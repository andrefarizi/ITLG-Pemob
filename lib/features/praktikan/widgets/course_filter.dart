import 'package:flutter/material.dart';

import '../../../core/services/jadwal_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import 'list_filter.dart';

/// Filter daftar praktikum (dipakai Daftar Praktikum praktikan dan Praktikum
/// Saya asisten). Semua pilihan memakai isi kartu praktikum: hari & jam,
/// ruangan lab, progres pertemuan, dan kelas/asisten, supaya hasil saringan
/// bisa langsung dicek di kartunya.

/// Nama hari pendek; indeks sama dengan [PraktikumScheduleRecord.dayIndex]
/// (0 = Senin).
const List<String> kCourseDays = [
  'Sen',
  'Sel',
  'Rab',
  'Kam',
  'Jum',
  'Sab',
  'Min',
];

/// Pilihan urutan.
class CourseSort {
  static const String standard = 'default';
  static const String next = 'next';
  static const String mostMeetings = 'meetings_desc';
  static const String fewestMeetings = 'meetings_asc';
  static const String az = 'az';
  static const String za = 'za';
}

/// Satu pilihan (urutan atau status) di lembar filter.
@immutable
class CourseFilterOption {
  final String id;
  final String label;

  const CourseFilterOption(this.id, this.label);
}

/// Pilihan filter yang sedang aktif.
@immutable
class CourseFilter {
  final String sort;
  final Set<int> days;
  final Set<String> rooms;

  /// Kelas (asisten) atau nama asisten (praktikan).
  final Set<String> groups;

  const CourseFilter({
    this.sort = CourseSort.standard,
    this.days = const {},
    this.rooms = const {},
    this.groups = const {},
  });

  bool get isDefault => sort == CourseSort.standard && !narrows;

  /// Saringan (bukan urutan) yang aktif; urutan tidak pernah menyembunyikan.
  bool get narrows => days.isNotEmpty || rooms.isNotEmpty || groups.isNotEmpty;

  CourseFilter copyWith({
    String? sort,
    Set<int>? days,
    Set<String>? rooms,
    Set<String>? groups,
  }) => CourseFilter(
    sort: sort ?? this.sort,
    days: days ?? this.days,
    rooms: rooms ?? this.rooms,
    groups: groups ?? this.groups,
  );
}

/// Fakta satu praktikum yang dibaca filter (dihitung oleh halaman).
@immutable
class CourseFacts {
  final String name;

  /// Hari praktikum (indeks [kCourseDays]).
  final Set<int> days;

  /// Menit sampai praktikum berikutnya dimulai (0 bila sedang berlangsung).
  final int? minutesUntilNext;

  /// Ruangan lab di kartu ("Lab Jaringan 1").
  final String? room;

  /// Kelas ("Kom C") atau nama asisten, sesuai yang tampil di kartu.
  final String? group;

  /// Pertemuan yang sudah berjalan (angka "x / 12" di kartu).
  final int meetings;

  const CourseFacts({
    required this.name,
    this.days = const {},
    this.minutesUntilNext,
    this.room,
    this.group,
    this.meetings = 0,
  });

  /// Fakta jadwal dari slot jadwal praktikum; bila belum ada slot, hari
  /// dibaca dari teks jadwal kartu ("Sen • C1 08:00 | C2 10:00").
  static ({Set<int> days, int? minutes}) schedule(
    Iterable<PraktikumScheduleRecord> slots,
    DateTime nowWib, {
    String fallbackText = '',
  }) {
    final days = <int>{};
    int? best;
    for (final s in slots) {
      if (s.dayIndex < 0 || s.dayIndex > 6) continue;
      days.add(s.dayIndex);
      final m = minutesUntil(s.dayIndex, s.startTime, s.endTime, nowWib);
      if (m != null && (best == null || m < best)) best = m;
    }
    if (days.isEmpty) {
      final d = dayOfText(fallbackText);
      if (d != null) days.add(d);
    }
    return (days: days, minutes: best);
  }

  /// Menit dari [nowWib] sampai slot (hari [day], jam "HH:MM") berikutnya.
  /// Slot yang sedang berlangsung dihitung 0.
  static int? minutesUntil(int day, String start, String end, DateTime nowWib) {
    final st = _minuteOf(start);
    if (st == null) return null;
    final en = _minuteOf(end) ?? st;
    final today = nowWib.weekday - 1;
    final now = nowWib.hour * 60 + nowWib.minute;
    if (day == today && now >= st && now < en) return 0;
    var diff = (day - today) * 1440 + st - now;
    if (diff < 0) diff += 7 * 1440;
    return diff;
  }

  static int? _minuteOf(String hhmm) {
    final m = RegExp(r'(\d{1,2})[:.](\d{2})').firstMatch(hhmm);
    if (m == null) return null;
    return int.parse(m.group(1)!) * 60 + int.parse(m.group(2)!);
  }

  /// Hari dari awal teks jadwal ("Sen, 08:00", "Rab • C1 10:00").
  static int? dayOfText(String text) {
    final t = text.trim().toLowerCase();
    for (var i = 0; i < kCourseDays.length; i++) {
      if (t.startsWith(kCourseDays[i].toLowerCase())) return i;
    }
    return null;
  }
}

/// Saring lalu urutkan [items] menurut [filter]. Urutan stabil: praktikum
/// yang tidak punya data urutan tetap di belakang dengan urutan asalnya.
List<T> applyCourseFilter<T>(
  List<T> items,
  CourseFacts Function(T) factsOf,
  CourseFilter filter,
) {
  final rows = <(int, T, CourseFacts)>[];
  for (var i = 0; i < items.length; i++) {
    final f = factsOf(items[i]);
    if (filter.days.isNotEmpty && !f.days.any(filter.days.contains)) continue;
    if (filter.rooms.isNotEmpty && !filter.rooms.contains(f.room)) continue;
    if (filter.groups.isNotEmpty && !filter.groups.contains(f.group)) continue;
    rows.add((i, items[i], f));
  }
  int nullsLast<V extends Comparable<V>>(V? a, V? b) {
    if (a == null && b == null) return 0;
    if (a == null) return 1;
    if (b == null) return -1;
    return a.compareTo(b);
  }

  int compare((int, T, CourseFacts) a, (int, T, CourseFacts) b) {
    final c = switch (filter.sort) {
      CourseSort.next => nullsLast<num>(
        a.$3.minutesUntilNext,
        b.$3.minutesUntilNext,
      ),
      CourseSort.mostMeetings => b.$3.meetings.compareTo(a.$3.meetings),
      CourseSort.fewestMeetings => a.$3.meetings.compareTo(b.$3.meetings),
      CourseSort.az => a.$3.name.toLowerCase().compareTo(
        b.$3.name.toLowerCase(),
      ),
      CourseSort.za => b.$3.name.toLowerCase().compareTo(
        a.$3.name.toLowerCase(),
      ),
      _ => 0,
    };
    return c != 0 ? c : a.$1.compareTo(b.$1);
  }

  rows.sort(compare);
  return [for (final r in rows) r.$2];
}

/// Lembar filter praktikum. Mengembalikan filter baru, atau null bila
/// ditutup tanpa menekan Terapkan.
Future<CourseFilter?> showCourseFilterSheet(
  BuildContext context, {
  required CourseFilter current,
  required List<CourseFilterOption> sorts,
  Set<int> days = const {},
  Set<String> rooms = const {},
  Set<String> groups = const {},
  String groupTitle = 'Kelas',
}) {
  return showGeneralDialog<CourseFilter>(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'Filter Praktikum',
    barrierColor: const Color(0x660A0B0C),
    transitionDuration: kItlgSheetDuration,
    pageBuilder: (_, __, ___) => const SizedBox.shrink(),
    transitionBuilder: (sheetContext, anim, _, __) => itlgSheetTransition(
      anim,
      Align(
        alignment: Alignment.bottomCenter,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(sheetContext).size.height * 0.85,
          ),
          child: Material(
            color: ItlgColors.surfaceWhite,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
            child: CourseFilterPanel(
              initial: current,
              sorts: sorts,
              days: days,
              rooms: rooms,
              groups: groups,
              groupTitle: groupTitle,
              onApply: (f) => Navigator.of(sheetContext).pop(f),
            ),
          ),
        ),
      ),
    ),
  );
}

/// Isi lembar filter (terpisah supaya bisa diuji tanpa dialog).
class CourseFilterPanel extends StatefulWidget {
  final CourseFilter initial;
  final List<CourseFilterOption> sorts;
  final Set<int> days;
  final Set<String> rooms;
  final Set<String> groups;
  final String groupTitle;
  final ValueChanged<CourseFilter> onApply;

  const CourseFilterPanel({
    super.key,
    required this.initial,
    required this.sorts,
    required this.days,
    this.rooms = const {},
    this.groups = const {},
    this.groupTitle = 'Kelas',
    required this.onApply,
  });

  @override
  State<CourseFilterPanel> createState() => _CourseFilterPanelState();
}

class _CourseFilterPanelState extends State<CourseFilterPanel> {
  late CourseFilter _f = widget.initial;

  Set<E> _toggle<E>(Set<E> s, E v) =>
      s.contains(v) ? ({...s}..remove(v)) : {...s, v};

  @override
  Widget build(BuildContext context) {
    final days = widget.days.toList()..sort();
    final rooms = widget.rooms.toList()..sort();
    final groups = widget.groups.toList()..sort();
    return FilterSheetFrame(
      title: 'Filter Praktikum',
      onReset: () => setState(() => _f = const CourseFilter()),
      onApply: () => widget.onApply(_f),
      children: [
        const FilterHeading('Urutkan'),
        FilterChipWrap(
          children: [
            for (final s in widget.sorts)
              FilterChipPill(
                label: s.label,
                selected: _f.sort == s.id,
                onTap: () => setState(() => _f = _f.copyWith(sort: s.id)),
              ),
          ],
        ),
        // Saringan yang hanya punya satu pilihan tidak berguna.
        if (days.length > 1) ...[
          const FilterHeading('Hari'),
          FilterChipWrap(
            children: [
              for (final d in days)
                FilterChipPill(
                  label: kCourseDays[d],
                  selected: _f.days.contains(d),
                  onTap: () => setState(
                    () => _f = _f.copyWith(days: _toggle(_f.days, d)),
                  ),
                ),
            ],
          ),
        ],
        if (rooms.length > 1) ...[
          const FilterHeading('Ruangan'),
          FilterChipWrap(
            children: [
              for (final r in rooms)
                FilterChipPill(
                  label: r,
                  selected: _f.rooms.contains(r),
                  onTap: () => setState(
                    () => _f = _f.copyWith(rooms: _toggle(_f.rooms, r)),
                  ),
                ),
            ],
          ),
        ],
        if (groups.length > 1) ...[
          FilterHeading(widget.groupTitle),
          FilterChipWrap(
            children: [
              for (final g in groups)
                FilterChipPill(
                  label: g,
                  selected: _f.groups.contains(g),
                  onTap: () => setState(
                    () => _f = _f.copyWith(groups: _toggle(_f.groups, g)),
                  ),
                ),
            ],
          ),
        ],
      ],
    );
  }
}
