// Jawaban umum yang dipakai beberapa peran (jadwal, pengumuman, waktu).
import 'package:flutter/widgets.dart' show StringCharacters;
import '../../../core/services/jadwal_sync_service.dart';
import '../brain/gyro_entities.dart';
import 'gyro_types.dart';

class GyroCommon {
  GyroCommon._();

  static const List<String> dayNames = [
    'Senin',
    'Selasa',
    'Rabu',
    'Kamis',
    'Jumat',
    'Sabtu',
    'Minggu',
  ];
  static const List<String> monthNames = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];

  static int todayIndex([DateTime? now]) => (now ?? DateTime.now()).weekday - 1;

  static String dateLabel(DateTime d) =>
      '${dayNames[d.weekday - 1]}, ${d.day} ${monthNames[d.month - 1]} ${d.year}';

  static String clock(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}.${d.minute.toString().padLeft(2, '0')}';

  static String greetingByTime([DateTime? now]) {
    final h = (now ?? DateTime.now()).hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  /// Jadwal praktikum (semua kelas, atau disaring per mata praktikum).
  static GyroReply schedule(
    GyroEntities e, {
    String? onlyCourseId,
    String who = 'kamu',
    bool forStudent = true,
  }) {
    final sync = JadwalSyncService.instance;
    final courseId = e.courseId ?? onlyCourseId;
    if (e.weekScope || (e.dayIndex == null && e.courseId != null)) {
      final rows = <GyroInfoRow>[];
      for (var d = 0; d < 6; d++) {
        for (final s in sync.schedulesForDay(d)) {
          if (courseId != null && s.courseId != courseId) continue;
          rows.add(
            GyroInfoRow(
              icon: 'calendar',
              title: s.courseName,
              subtitle: '${dayNames[d]} • ${s.startTime}–${s.endTime} WIB',
              trailing: s.room,
            ),
          );
        }
      }
      if (rows.isEmpty) {
        return GyroReply(
          courseId != null
              ? 'Aku belum menemukan jadwal untuk ${e.courseName ?? 'praktikum itu'}.'
              : 'Belum ada jadwal praktikum minggu ini.',
        );
      }
      final first = rows.first;
      // Satu praktikum bisa punya dua sesi (C1 & C2): hitung praktikumnya.
      final courseNames = <String>[];
      for (final r in rows) {
        if (!courseNames.contains(r.title)) courseNames.add(r.title);
      }
      return GyroReply(
        e.courseName != null
            ? '${e.courseName} dijadwalkan ${first.subtitle} di ${first.trailing}.'
            : '${_cap(who)} punya ${courseNames.length} praktikum minggu ini: '
                  '${courseNames.join(', ')}. Jadwal per sesinya ada di kartu ini.',
        cards: [GyroCard(title: 'Jadwal Praktikum', rows: rows)],
      );
    }
    final day = e.dayIndex ?? todayIndex();
    final label = e.dayLabel ?? dayNames[day];
    if (day > 5) {
      return GyroReply(
        'Hari Minggu tidak ada praktikum, $who bisa istirahat dulu. 😄',
        speech: 'Hari Minggu tidak ada praktikum, $who bisa istirahat dulu.',
        suggestions: const ['Jadwal besok', 'Jadwal minggu ini'],
      );
    }
    final list = sync
        .schedulesForDay(day)
        .where((s) => courseId == null || s.courseId == courseId)
        .toList();
    if (list.isEmpty) {
      return GyroReply(
        '${_cap(label)} tidak ada jadwal praktikum.',
        suggestions: const ['Jadwal minggu ini'],
      );
    }
    final rows = [
      for (final s in list)
        GyroInfoRow(
          icon: 'clock',
          title: s.courseName,
          subtitle: '${s.startTime}–${s.endTime} WIB • ${s.kelas}',
          trailing: s.room,
        ),
    ];
    final s0 = list.first;
    final names = <String>{for (final s in list) s.courseName};
    final more = list.length <= 1
        ? ''
        : (names.length == 1
              ? ' ${s0.courseName} ada ${list.length} sesi${forStudent ? ', pilih sesi kelasmu di kartu ini' : ', lengkapnya di kartu ini'}.'
              : ' Ada ${names.length} praktikum, lengkapnya di kartu ini.');
    return GyroReply(
      '${_cap(label)} ada ${s0.courseName} pukul ${s0.startTime}–${s0.endTime} WIB di ${s0.room}.$more',
      cards: [GyroCard(title: 'Jadwal ${_cap(label)}', rows: rows)],
    );
  }

  static GyroReply announcements({String? courseId}) {
    final list = JadwalSyncService.instance.announcements
        .where(
          (a) =>
              courseId == null || a.courseId == null || a.courseId == courseId,
        )
        .toList();
    if (list.isEmpty) return const GyroReply('Belum ada pengumuman baru.');
    final top = list.take(3).toList();
    return GyroReply(
      'Pengumuman terbaru: ${top.first.title}.',
      cards: [
        GyroCard(
          title: 'Pengumuman',
          rows: [
            for (final a in top)
              GyroInfoRow(
                icon: 'bullhorn_outline',
                title: a.title,
                subtitle: a.body.length > 90
                    ? '${a.body.characters.take(90)}…'
                    : a.body,
                trailing: a.relativeTime,
              ),
          ],
        ),
      ],
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}
