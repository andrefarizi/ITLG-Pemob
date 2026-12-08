import '../../core/services/jadwal_sync_service.dart';
import '../../core/services/presensi_sync_service.dart';

/// Jendela waktu sesi presensi berdasarkan jadwal praktikum (jam WIB).
///
/// Sesi yang lupa ditutup asisten tetap berstatus `active` di database.
/// Tanpa pengecekan ini Beranda menampilkan sesi itu di hari apa pun
/// (mis. Praktikum Kamis tetap muncul hari Selasa).
class PrakSessionWindow {
  /// Lama satu sesi praktikum bila jadwalnya tidak ditemukan (1 jam 40 menit).
  static const Duration defaultLength = Duration(minutes: 100);

  /// Sesi boleh dibuka asisten sedikit lebih awal dari jam jadwal.
  static const Duration earlyOpen = Duration(minutes: 60);

  /// Jam mulai & selesai sebagai jam dinding WIB.
  final DateTime start;
  final DateTime end;

  /// Jadwal yang cocok dengan sesi ini, bila ada.
  final PraktikumScheduleRecord? schedule;

  const PrakSessionWindow._(this.start, this.end, this.schedule);

  /// Jam dinding WIB (UTC+7), tidak bergantung zona waktu perangkat.
  static DateTime wib(DateTime t) => t.toUtc().add(const Duration(hours: 7));

  static DateTime _at(DateTime day, String hhmm) {
    final p = hhmm.split(':');
    final h = int.tryParse(p.first.trim()) ?? 0;
    final m = p.length > 1 ? int.tryParse(p[1].trim()) ?? 0 : 0;
    return DateTime.utc(day.year, day.month, day.day, h, m);
  }

  factory PrakSessionWindow.of(
    AttendanceSessionRecord session,
    Iterable<PraktikumScheduleRecord> schedules,
  ) {
    final opened = wib(session.startedAt);
    final day = DateTime.utc(opened.year, opened.month, opened.day);
    PraktikumScheduleRecord? best;
    DateTime? bestStart;
    DateTime? bestEnd;
    for (final s in schedules) {
      if (s.courseId != session.courseId) continue;
      if (s.dayIndex != opened.weekday - 1) continue;
      final st = _at(day, s.startTime);
      final en = _at(day, s.endTime);
      if (opened.isBefore(st.subtract(earlyOpen)) || !opened.isBefore(en)) {
        continue;
      }
      if (bestStart == null ||
          (st.difference(opened).abs() < bestStart.difference(opened).abs())) {
        best = s;
        bestStart = st;
        bestEnd = en;
      }
    }
    if (best != null) return PrakSessionWindow._(bestStart!, bestEnd!, best);
    return PrakSessionWindow._(opened, opened.add(defaultLength), null);
  }

  /// Sesi dibuka hari ini (WIB).
  bool isToday(DateTime now) {
    final n = wib(now);
    return start.year == n.year && start.month == n.month && start.day == n.day;
  }

  /// Sudah lewat jam selesai praktikum.
  bool isOver(DateTime now) => !wib(now).isBefore(end);

  /// Presensi masih bisa dipakai: status aktif, hari ini, belum lewat jam.
  bool isOpen(AttendanceSessionRecord session, DateTime now) =>
      session.isActive && isToday(now) && !isOver(now);

  /// Kartu presensi di Beranda hanya untuk sesi hari ini.
  bool showOnBeranda(DateTime now) => isToday(now);

  /// "09:40"
  String get endLabel =>
      '${end.hour.toString().padLeft(2, '0')}:${end.minute.toString().padLeft(2, '0')}';

  /// "Kom C • Sesi C1" dari kelas jadwal ("TIF 3001 - Kom C (Sesi C1)").
  String? get sessionLabel {
    final s = schedule;
    if (s == null) return null;
    final kom = RegExp(r'Kom\s+\w+').firstMatch(s.kelas)?.group(0);
    return kom == null ? s.sessionShort : '$kom • ${s.sessionShort}';
  }
}
