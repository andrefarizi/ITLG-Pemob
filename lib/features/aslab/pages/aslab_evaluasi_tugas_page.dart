import 'package:flutter/material.dart';

import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/list_filter.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../../shared/lab_actions.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';
import '../widgets/aslab_ui.dart';

/// Halaman Evaluasi Tugas Asisten Lab.
class AslabEvaluasiTugasPage extends StatefulWidget {
  final AslabNav nav;
  final String courseId;
  final int meetingNumber;
  const AslabEvaluasiTugasPage({
    super.key,
    required this.nav,
    this.courseId = 'pemob',
    this.meetingNumber = 4,
  });

  @override
  State<AslabEvaluasiTugasPage> createState() => _AslabEvaluasiTugasPageState();
}

class _Submission {
  final AslabStudent student;
  final bool graded;
  final List<(String, String)> files;

  /// Ukuran berkas per nama (mis. "352 KB"), diambil dari metadata unggahan.
  final Map<String, String> sizes;

  /// Lokasi Storage berkas pertama milik praktikan ini.
  final String? firstFilePath;
  const _Submission(this.student, this.graded, this.files,
      {this.sizes = const {}, this.firstFilePath});

  /// Item pertama yang benar-benar berkas (bukan tautan / penanda sanggahan).
  (String, String)? get firstFile {
    for (final f in files) {
      if (f.$1 == 'file' || f.$1 == 'attach') return f;
    }
    return null;
  }
}

class _AslabEvaluasiTugasPageState extends State<AslabEvaluasiTugasPage> {
  final TextEditingController _search = TextEditingController();
  String _query = '';

  /// Status sesuai chip kartu: 0 Belum Dinilai, 1 Sudah Dinilai, 2 Semua.
  int _tab = 0;

  /// Jenis kiriman sesuai pil di kartu (kosong = semua).
  static const List<(String, Set<String>)> _kinds = [
    ('Berkas', {'file', 'attach'}),
    ('Tautan', {'link_chain'}),
    ('Sanggahan', {'chat_bubble'}),
  ];
  Set<int> _kindSel = {};

  /// 0 Urutan Default, 1 Nama A–Z, 2 NIM.
  int _sort = 0;

  bool get _filterActive => _tab != 0 || _kindSel.isNotEmpty || _sort != 0;

  Future<void> _openFilter(List<String> statusLabels) async {
    final sections = [
      FilterSection('Status', statusLabels),
      FilterSection('Jenis Kiriman', [for (final k in _kinds) k.$1], multi: true),
      const FilterSection('Urutkan', ['Urutan Default', 'Nama A–Z', 'NIM']),
    ];
    final v = await showListFilterSheet(
      context,
      title: 'Filter Pengumpulan',
      sections: sections,
      current: [
        {_tab},
        _kindSel,
        {_sort},
      ],
    );
    if (v == null || !mounted) return;
    setState(() {
      _tab = v[0].first;
      _kindSel = v[1];
      _sort = v[2].first;
    });
  }

  List<_Submission> _sorted(List<_Submission> list) {
    if (_sort == 1) {
      list.sort(
        (a, b) => a.student.name.toLowerCase().compareTo(
          b.student.name.toLowerCase(),
        ),
      );
    } else if (_sort == 2) {
      list.sort((a, b) => a.student.nim.compareTo(b.student.nim));
    }
    return list;
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _match(_Submission s) {
    if (_tab == 0 && s.graded) return false;
    if (_tab == 1 && !s.graded) return false;
    if (_kindSel.isNotEmpty &&
        !_kindSel.any((k) => s.files.any((f) => _kinds[k].$2.contains(f.$1)))) {
      return false;
    }
    final q = _query.trim().toLowerCase();
    return q.isEmpty ||
        s.student.name.toLowerCase().contains(q) ||
        s.student.nim.contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final sync = PraktikumSyncService.instance;
    final nilaiSync = NilaiSyncService.instance;
    return ListenableBuilder(
      listenable: Listenable.merge([sync, nilaiSync]),
      builder: (context, _) {
        final course = sync.courseById(widget.courseId);
        final dynamicSubs = <_Submission>[];

        String initialsOf(String name) {
          final parts = name.trim().split(RegExp(r'\s+'));
          if (parts.length >= 2 && parts[0].isNotEmpty && parts[1].isNotEmpty) {
            return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
          }
          return name.isNotEmpty ? name.substring(0, 1).toUpperCase() : 'PR';
        }

        // Sanggahan hanya yang terkait modul/pertemuan ini.
        final appealsByNim = {
          for (final ap in nilaiSync.pendingAppealsForCourse(course.id))
            if (ap.modul == widget.meetingNumber) ap.userIdentifier: ap,
        };

        for (final rec
            in sync.submissionsForCourse(course.id, widget.meetingNumber)) {
          final ap = appealsByNim.remove(rec.userIdentifier);
          dynamicSubs.add(
            _Submission(
              AslabStudent(
                  initialsOf(rec.userName), rec.userName, rec.userIdentifier),
              rec.status == 'graded',
              [
                for (final f in rec.files) ('file', f.name),
                if (rec.repoUrl.isNotEmpty) ('link_chain', rec.repoUrl),
                if (ap != null) ('chat_bubble', 'Sanggahan Modul ${ap.modul}'),
              ],
              sizes: {
                for (final f in rec.files)
                  if (f.meta.split(' • ').length >= 2)
                    f.name: f.meta.split(' • ')[1],
              },
              firstFilePath: rec.files.isEmpty ? null : rec.files.first.path,
            ),
          );
        }
        // Sanggahan modul ini dari praktikan yang belum tercatat mengumpulkan.
        for (final ap in appealsByNim.values) {
          dynamicSubs.add(
            _Submission(
              AslabStudent(
                  initialsOf(ap.userName), ap.userName, ap.userIdentifier),
              false,
              [
                ('chat_bubble', 'Sanggahan Modul ${ap.modul}'),
                if (ap.attachmentName != null && ap.attachmentName!.isNotEmpty)
                  ('attach', ap.attachmentName!),
              ],
            ),
          );
        }
        final items = _sorted(dynamicSubs.where(_match).toList());
        final waitingCount = dynamicSubs.where((s) => !s.graded).length;
        final gradedCount = dynamicSubs.where((s) => s.graded).length;
        final statusLabels = [
          'Belum Dinilai ($waitingCount)',
          'Sudah Dinilai ($gradedCount)',
          'Semua (${dynamicSubs.length})',
        ];
        // Kartu sanggahan tanpa pengumpulan tidak dihitung "Terkumpul".
        final totalCount =
            sync.submissionsForCourse(course.id, widget.meetingNumber).length;
        final meeting = sync.meetingFor(course.id, widget.meetingNumber);
        final tugasTitle = (meeting != null && meeting.tugasTitle.isNotEmpty)
            ? meeting.tugasTitle
            : course.tugasTitle;
        final tugasDeadline =
            (meeting != null && meeting.tugasDeadline.isNotEmpty)
                ? meeting.tugasDeadline
                : course.tugasDeadline;
        return NeuSubPage(
          onLogoTap: widget.nav.home,
          children: [
            LabTitle(
              title: 'Evaluasi Tugas',
              subtitle: 'Praktikum ${course.name} • ${course.kelas}',
            ),
            PrakSearchField(
              hint: 'Cari nama atau NIM praktikan...',
              controller: _search,
              onChanged: (v) => setState(() => _query = v),
              filterActive: _filterActive,
              onFilter: () => _openFilter(statusLabels),
            ),
            NeuCard(
              children: [
                PrakSpaceRow(
                  left: LabTag.red('Tugas ${widget.meetingNumber}'),
                  right: LabMeta(icon: 'clock', text: tugasDeadline),
                ),
                Text(
                  tugasTitle.replaceFirst(
                      'Tugas ${widget.meetingNumber} : ', ''),
                  style: labText(16, w: kBold, c: Colors.black),
                ),
                NeuStatRow(
                  stats: [
                    NeuStat(
                      icon: 'file',
                      label: 'Terkumpul',
                      value: '$totalCount',
                    ),
                    NeuStat(
                      icon: 'check',
                      label: 'Dinilai',
                      value: '$gradedCount',
                    ),
                    NeuStat(
                      icon: 'clock',
                      label: 'Menunggu',
                      value: '$waitingCount',
                    ),
                  ],
                ),
              ],
            ),
            NeuTabs(
              labels: statusLabels,
              index: _tab,
              onChanged: (i) => setState(() => _tab = i),
            ),
            for (final s in items)
              _SubmissionCard(
                item: s,
                onDownload: () {
                  final f = s.firstFile;
                  if (f != null) {
                    labShowFilePreview(
                      context,
                      name: f.$2,
                      size: s.sizes[f.$2] ?? 'Berkas',
                      source:
                          'Tugas ${widget.meetingNumber} • ${s.student.name}',
                      remotePath: f.$1 == 'file' ? s.firstFilePath ?? '' : null,
                      searchFolders: f.$1 == 'attach'
                          ? [
                              'sanggah/${course.id}/m${widget.meetingNumber}/${s.student.nim}',
                              'sanggah/${course.id}/m${widget.meetingNumber}',
                            ]
                          : const [],
                    );
                  } else {
                    labToast(context,
                        '${s.student.name} hanya mengirim tautan, tidak ada berkas');
                  }
                },
                onGrade: () => widget.nav.penilaianTugas(
                  context,
                  student: s.student,
                  courseId: course.id,
                  meetingNumber: widget.meetingNumber,
                ),
              ),
            if (items.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Text('Tidak ada pengumpulan.',
                    textAlign: TextAlign.center,
                    style: labText(12, c: ItlgColors.textSubtle)),
              ),
          ],
        );
      },
    );
  }
}

class _SubmissionCard extends StatelessWidget {
  final _Submission item;
  final VoidCallback onDownload;
  final VoidCallback onGrade;

  const _SubmissionCard({
    required this.item,
    required this.onDownload,
    required this.onGrade,
  });

  @override
  Widget build(BuildContext context) {
    final s = item.student;
    return NeuCard(
      children: [
        Row(
          children: [
            LabAvatar(s.initials),
            const SizedBox(width: 10),
            Expanded(
              child: LabColumn(
                gap: 2,
                children: [
                  Text(s.name, style: labText(14, w: kBold)),
                  Text(s.nim,
                      style:
                          labText(11, w: kMedium, c: ItlgColors.textSubtle)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            item.graded
                ? const LabChip.live('Sudah Dinilai')
                : const LabChip.warn('Belum Dinilai'),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final f in item.files)
              AslabFilePill(icon: f.$1, text: f.$2),
          ],
        ),
        LabButtonPair(
          left: NeuOutlineButton(
              icon: 'download', label: 'Unduh Tugas', onTap: onDownload),
          right: LabPrimaryButton(
            icon: 'pencil',
            label: item.graded ? 'Ubah Nilai' : 'Beri Nilai',
            onTap: onGrade,
          ),
        ),
      ],
    );
  }
}
