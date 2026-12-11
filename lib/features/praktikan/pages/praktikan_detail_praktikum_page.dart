import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../praktikan_nav.dart';
import '../praktikan_store.dart';
import '../widgets/praktikan_ui.dart';

/// Halaman Detail Praktikum Praktikan.
class PraktikanDetailPraktikumPage extends StatefulWidget {
  final PraktikanNav nav;
  final PrakCourse course;

  const PraktikanDetailPraktikumPage({
    super.key,
    required this.nav,
    required this.course,
  });

  @override
  State<PraktikanDetailPraktikumPage> createState() =>
      _PraktikanDetailPraktikumPageState();
}

class _PraktikanDetailPraktikumPageState
    extends State<PraktikanDetailPraktikumPage> {
  final PraktikumSyncService _sync = PraktikumSyncService.instance;
  final ExamSyncService _examSync = ExamSyncService.instance;

  /// 0 Semua Pertemuan, 1 Materi, 2 Tugas.
  int _tab = 0;

  static const List<String> _labels = ['Semua Pertemuan', 'Materi', 'Tugas'];
  static const List<double> _widths = [144, 86, 86];

  @override
  void initState() {
    super.initState();
    _sync.addListener(_onSyncChanged);
    _examSync.addListener(_onSyncChanged);
    _sync.refreshFromBackend();
    _examSync.refreshFromBackend();
  }

  @override
  void dispose() {
    _sync.removeListener(_onSyncChanged);
    _examSync.removeListener(_onSyncChanged);
    super.dispose();
  }

  void _onSyncChanged() {
    if (mounted) setState(() {});
  }

  PrakCourse get _course => widget.course.id.isNotEmpty
      ? _sync.courseById(widget.course.id)
      : widget.course;

  /// Pertemuan yang sudah berjalan atau telah memiliki konten materi/tugas/kuis.
  List<PrakMeeting> get _meetings => _course.meetings
      .where(
        (m) =>
            m.number <= 4 ||
            m.materiTitle.isNotEmpty ||
            m.tugasTitle.isNotEmpty ||
            m.kuisTitle.isNotEmpty ||
            m.description.isNotEmpty,
      )
      .toList();

  @override
  Widget build(BuildContext context) {
    final c = _course;
    final nav = widget.nav;
    final doneCount = _meetings.length;
    final exams = _examSync.examsForCourse(c.id);
    return NeuSubPage(
      onLogoTap: nav.home,
      children: [
        _header(c, doneCount),

        // ── Section Ujian (UTS & UAS) tepat di bawah kartu nama praktikum ──
        _buildExamSection(c, exams),

        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          child: Row(
            children: [
              for (var i = 0; i < _labels.length; i++) ...[
                if (i > 0) const SizedBox(width: 16),
                _FixedTab(
                  label: _labels[i],
                  width: _widths[i],
                  selected: i == _tab,
                  onTap: () => setState(() => _tab = i),
                ),
              ],
            ],
          ),
        ),
        LabColumn(
          gap: 12,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    _tab == 1
                        ? 'Daftar Materi'
                        : (_tab == 2 ? 'Daftar Tugas' : 'Daftar Pertemuan'),
                    style: labText(16, w: kBold),
                  ),
                ),
                Text(
                  '$doneCount dari 12',
                  style: labText(12, w: kMedium, c: LabColors.textGrey),
                ),
              ],
            ),
            _ListCard(children: [for (final m in _meetings) _row(m)]),
          ],
        ),
        Builder(
          builder: (_) {
            final myRating = _sync.ratingFor(
              c.id,
              AuthController.instance.userIdentifier,
            );
            final count = _sync.ratingCountForCourse(c.id);
            final avgLabel = _sync.averageRatingLabelForCourse(c.id);
            return NeuCard(
              children: [
                PrakSpaceRow(
                  left: const LabSectionTitle(
                    icon: 'star',
                    text: 'Rating Asisten',
                  ),
                  right: myRating != null
                      ? LabChip.live('Dinilai • ${myRating.averageLabel} ★')
                      : (count > 0
                            ? LabTag.blue('$avgLabel ★ ($count ulasan)')
                            : LabTag.blue('Evaluasi Aktif')),
                ),
                Text(
                  myRating != null
                      ? 'Anda telah memberi penilaian (${myRating.averageLabel}/5) '
                            'untuk ${c.asisten}. Anda masih dapat memperbaruinya.'
                      : 'Beri penilaian kinerja untuk ${c.asisten} secara anonim '
                            'dan tersinkron langsung ke sistem.',
                  style: labText(12, c: ItlgColors.textMuted),
                ),
                NeuOutlineButton(
                  icon: 'star',
                  label: myRating != null
                      ? 'Ubah Rating Asisten'
                      : 'Beri Rating Asisten',
                  large: true,
                  onTap: () => nav.penilaianAsisten(context, c, open: true),
                ),
              ],
            );
          },
        ),
      ],
    );
  }

  /// "Modul 4 • Management" → "Modul 4: Management".
  static String _title(PrakMeeting m) => m.module.replaceFirst(' • ', ' : ');

  /// "Sen, 28 Sep 2026 • 13:00–14:40 WIB" → "Sen, 28 Sep 2026".
  static String _date(PrakMeeting m) => m.date.split(' • ').first;

  /// Section Ujian (UTS & UAS) tepat di bawah kartu nama praktikum.
  Widget _buildExamSection(PrakCourse c, List<PraktikumExamRecord> exams) {
    final userId = AuthController.instance.userIdentifier;
    return LabColumn(
      gap: 12,
      children: [
        Row(
          children: [
            Expanded(
              child: Text('Ujian (UTS & UAS)', style: labText(16, w: kBold)),
            ),
            Text(
              '${exams.length} dari 2',
              style: labText(12, w: kMedium, c: LabColors.textGrey),
            ),
          ],
        ),
        if (exams.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            decoration: PrakNeu.card(radius: 24),
            child: Row(
              children: [
                const NeuIconTile('trophy'),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Ujian Pertengahan atau Akhir belum dibuat oleh asisten',
                    style: labText(13, w: kMedium, c: LabColors.textGrey),
                  ),
                ),
              ],
            ),
          )
        else
          _ListCard(
            children: [
              for (final exam in exams)
                () {
                  final sub = _examSync.submissionForStudent(exam.id, userId);
                  final Widget chip;
                  if (sub != null && sub.isGraded) {
                    chip = PrakSoftChip.done('Nilai ${sub.score}');
                  } else if (sub != null) {
                    chip = const PrakSoftChip.done('Terkumpul');
                  } else if (exam.isOpenNow) {
                    chip = const PrakSoftChip(
                      'Berlangsung',
                      bg: LabColors.tagBlueBg,
                      fg: LabColors.blueDark,
                    );
                  } else if (exam.isUpcoming) {
                    chip = const PrakSoftChip.warn('Belum Dibuka');
                  } else {
                    chip = const PrakSoftChip(
                      'Ditutup',
                      bg: LabColors.tile,
                      fg: LabColors.textGrey,
                    );
                  }
                  return _ExamRow(
                    badge: exam.kind.shortLabel,
                    badgeColor: exam.kind == ExamKind.uts
                        ? ItlgColors.primary
                        : ItlgColors.secondary,
                    title: exam.title,
                    subtitle:
                        '${exam.type.label} • Tutup ${ExamDateFormat.dateTime(exam.closeAt)}',
                    trailing: chip,
                    onTap: () =>
                        widget.nav.bukaUjian(context, course: c, exam: exam),
                  );
                }(),
            ],
          ),
      ],
    );
  }

  Widget _row(PrakMeeting m) {
    final nav = widget.nav;
    final c = _course;
    final userId = AuthController.instance.userIdentifier;
    final current = m.number >= 4;
    final sub = _sync.submissionFor(c.id, m.number, userId);
    final taskDone = !current || (sub != null && sub.isSubmitted);
    final pending = _sync.pendingItemsCount(c.id, m.number, userId);

    switch (_tab) {
      case 1:
        final materiLabel = m.materiTitle.isNotEmpty
            ? m.materiTitle
            : (m.number == 4 ? c.materiTitle : 'Materi ${_title(m)}');
        return _MeetingRow(
          number: m.number,
          title: materiLabel,
          subtitle: m.materiFile.isNotEmpty
              ? m.materiFile
              : (m.number == 4 ? c.materiFile : 'Belum ada berkas materi'),
          trailing: Text(
            'Lihat',
            style: labText(13, w: kSemiBold, c: ItlgColors.primary),
          ),
          onTap: () => nav.detailMateri(context, course: c, meeting: m),
        );
      case 2:
        final tugasLabel = m.tugasTitle.isNotEmpty
            ? m.tugasTitle
            : (m.number == 4
                  ? c.tugasTitle
                  : 'Tugas ${m.number} • ${_title(m)}');
        final deadlineLabel = m.tugasDeadline.isNotEmpty
            ? m.tugasDeadline
            : (current ? c.tugasDeadline : _date(m));
        return _MeetingRow(
          number: m.number,
          title: tugasLabel,
          subtitle: deadlineLabel,
          trailing: taskDone
              ? const PrakSoftChip.done('Selesai')
              : const PrakSoftChip.warn('Belum dikumpulkan'),
          onTap: () => nav.editTugas(context, course: c, meeting: m),
        );
      default:
        final session = PresensiSyncService.instance.activeSession;
        final live =
            session.isActive &&
            session.courseId == c.id &&
            session.meetingNumber == m.number;
        return _MeetingRow(
          number: m.number,
          title: _title(m),
          subtitle: _date(m),
          trailing: live
              ? const PrakSoftChip(
                  'Berlangsung',
                  bg: LabColors.tagBlueBg,
                  fg: LabColors.blueDark,
                )
              : (pending > 0
                    ? PrakSoftChip.warn('$pending belum selesai')
                    : const PrakSoftChip.done('Selesai')),
          onTap: () => nav.detailPertemuan(context, c, m),
        );
    }
  }

  // Kartu judul.
  Widget _header(PrakCourse c, int doneCount) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 23, 13, 28),
      decoration: PrakNeu.card(radius: 24),
      child: LabColumn(
        gap: 16,
        children: [
          LabColumn(
            gap: 6,
            children: [
              Text(
                c.kelas,
                style: labText(16, w: kBold, c: ItlgColors.primaryDark),
              ),
              Text(
                'Praktikum \n${c.name}',
                style: labText(22, w: kBold, c: Colors.black),
              ),
            ],
          ),
          Row(
            children: [
              Expanded(
                child: _InfoBox(
                  icon: 'm_person_small',
                  iconSize: 11,
                  iconColor: PrakColors.mutedRed,
                  label: 'Koordinator',
                  value: c.asisten,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: _InfoBox(
                  icon: 'm_clock',
                  iconSize: 12,
                  iconColor: ItlgColors.secondary,
                  label: 'Waktu',
                  value: c.jadwalDetail,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: LabColumn(
              gap: 4,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Pertemuan',
                        style: labText(16, w: kBold, c: ItlgColors.textSubtle),
                      ),
                    ),
                    Text(
                      '$doneCount / 12',
                      style: labText(16, w: kBold, c: PrakColors.ink),
                    ),
                  ],
                ),
                const PrakTrack(
                  fraction: 227.1 / 341,
                  color: ItlgColors.primary,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Kartu daftar pertemuan praktikum.
class _ListCard extends StatelessWidget {
  final List<Widget> children;
  const _ListCard({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: PrakNeu.card(radius: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < children.length; i++)
            DecoratedBox(
              decoration: BoxDecoration(
                border: i < children.length - 1
                    ? const Border(bottom: BorderSide(color: PrakNeu.divider))
                    : null,
              ),
              child: children[i],
            ),
        ],
      ),
    );
  }
}

/// Widget baris item ujian (UTS / UAS) dengan desain konsisten seperti [_MeetingRow].
class _ExamRow extends StatelessWidget {
  final String badge;
  final Color badgeColor;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  const _ExamRow({
    required this.badge,
    required this.badgeColor,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeColor,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                badge,
                style: labText(12, w: kBold, c: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabColumn(
                gap: 4,
                children: [
                  Text(title, style: labText(14, w: kBold)),
                  Text(subtitle, style: labText(12, c: LabColors.textGrey)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            trailing,
            const SizedBox(width: 10),
            const LabIcon('chevron_right', size: 16, color: LabColors.divider),
          ],
        ),
      ),
    );
  }
}

/// Widget baris item pertemuan praktikum.
class _MeetingRow extends StatelessWidget {
  final int number;
  final String title;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  const _MeetingRow({
    required this.number,
    required this.title,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 14),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: ItlgColors.primary,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                '$number',
                style: labText(15, w: kBold, c: Colors.white),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: LabColumn(
                gap: 4,
                children: [
                  Text(title, style: labText(14, w: kBold)),
                  Text(subtitle, style: labText(12, c: LabColors.textGrey)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            trailing,
            const SizedBox(width: 12),
            const LabIcon('chevron_right', size: 16, color: LabColors.divider),
          ],
        ),
      ),
    );
  }
}

/// Kotak cekung: label kecil + nilai (sculpted light well).
class _InfoBox extends StatelessWidget {
  final String icon;
  final double iconSize;
  final Color iconColor;
  final String label;
  final String value;

  const _InfoBox({
    required this.icon,
    required this.iconSize,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    return NeuSubWell(
      height: 64,
      radius: 12,
      padding: const EdgeInsets.fromLTRB(15, 12, 10, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              LabIcon(icon, size: iconSize, color: iconColor),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: labText(12, w: kMedium, c: PrakColors.ink2),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: labText(14, w: kBold),
          ),
        ],
      ),
    );
  }
}

/// Tab lebar tetap (144 / 86 / 86).
class _FixedTab extends StatelessWidget {
  final String label;
  final double width;
  final bool selected;
  final VoidCallback onTap;

  const _FixedTab({
    required this.label,
    required this.width,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        constraints: BoxConstraints(minWidth: width),
        height: 39,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: selected
            ? BoxDecoration(
                color: ItlgColors.primary,
                borderRadius: BorderRadius.circular(12),
              )
            : PrakNeu.button(radius: 12),
        child: Text(
          label,
          maxLines: 1,
          style: labText(
            12,
            w: kBold,
            c: selected ? ItlgColors.surfaceWhite : ItlgColors.text,
          ),
        ),
      ),
    );
  }
}
