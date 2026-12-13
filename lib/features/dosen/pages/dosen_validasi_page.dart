import 'package:flutter/material.dart';

import '../../../core/services/exam_sync_service.dart';
import '../../../core/services/nilai_sync_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../../core/widgets/itlg_ui.dart';
import '../../aslab/pages/aslab_sanggahan_nilai_page.dart';
import '../../auth/auth_controller.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../dosen_store.dart';
import '../widgets/dosen_ui.dart';
import 'dosen_minta_revisi_page.dart';
import 'dosen_rekap_nilai_page.dart';

/// Halaman Validasi Nilai Akhir Dosen.
class DosenValidasiPage extends StatefulWidget {
  final DosenStore store;

  /// Logo ITLG di halaman detail: kembali ke Beranda.
  final VoidCallback onHome;

  const DosenValidasiPage({
    super.key,
    required this.store,
    required this.onHome,
  });

  @override
  State<DosenValidasiPage> createState() => _DosenValidasiPageState();
}

class _DosenValidasiPageState extends State<DosenValidasiPage> {
  @override
  void initState() {
    super.initState();
    NilaiSyncService.instance.refreshFromBackend();
    PraktikumSyncService.instance.refreshFromBackend();
  }

  Future<void> _pickCourse() async {
    final courses = PraktikumSyncService.instance.courses;
    final currentId = NilaiSyncService.instance.selectedCourseId;
    final currentIdx = courses.indexWhere((c) => c.id == currentId);
    final picked = await dosenShowPicker(
      context,
      title: 'Pilih Praktikum',
      options: [for (final c in courses) '${c.name} (${c.kelas})'],
      selected: currentIdx < 0 ? 0 : currentIdx,
    );
    if (picked != null && picked < courses.length) {
      NilaiSyncService.instance.selectCourse(courses[picked].id);
    }
  }

  Future<void> _validate(String courseId, String kelasLabel) async {
    final nilai = NilaiSyncService.instance;
    if (nilai.pendingDosenAppealCount > 0) {
      labToast(context,
          'Putuskan dulu sanggahan nilai yang menunggu sebelum validasi',
          error: true);
      return;
    }
    final problem = nilai.validationProblem(courseId);
    if (problem != null) {
      labToast(context, problem, error: true);
      return;
    }
    final ungraded = nilai.ungradedCount(courseId);
    // Validasi mengunci nilai & tidak bisa dibatalkan dari aplikasi.
    final ok = await labShowConfirmDialog(
      context,
      icon: 'circle_check',
      title: 'Validasi Nilai Akhir?',
      message: 'Nilai $kelasLabel akan dikunci untuk asisten.'
          '${ungraded > 0 ? ' Masih ada $ungraded pengumpulan belum dinilai.' : ''}',
      confirmLabel: 'Validasi',
    );
    if (!ok || !mounted) return;
    try {
      await nilai.validateCourse(
        courseId: courseId,
        validatedBy: AuthController.instance.userName,
      );
    } on StateError catch (e) {
      if (mounted) labToast(context, e.message);
      return;
    }
    widget.store.validated = true;
    if (!mounted) return;
    dosenShowResult(
      context,
      icon: 'circle_check',
      title: 'Nilai Tervalidasi',
      message: 'Nilai akhir $kelasLabel sudah dikunci dan bisa dilihat '
          'praktikan.',
      button: 'Selesai',
    );
  }

  @override
  Widget build(BuildContext context) {
    final store = widget.store;
    final nilaiSync = NilaiSyncService.instance;
    final praktikumSync = PraktikumSyncService.instance;
    final presensiSync = PresensiSyncService.instance;

    return ListenableBuilder(
      listenable: Listenable.merge([
        nilaiSync,
        praktikumSync,
        presensiSync,
        ExamSyncService.instance,
      ]),
      builder: (context, _) {
        final courseId = nilaiSync.selectedCourseId;
        final course = praktikumSync.courseById(courseId);
        final valRec = nilaiSync.validationFor(courseId);
        final done = valRec.isValidated;
        final liveAll =
            nilaiSync.liveDosenGrades(courseId);
        final livePreview = liveAll.take(5).toList();
        final summary = nilaiSync.summarizeGrades(liveAll);
        final othersCount = (liveAll.length - livePreview.length).clamp(0, 999);
        final pendingAppeals = nilaiSync.pendingDosenAppealCount;

        return LabTabBody(
          children: [
            NeuCard(
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 250),
                    child: done
                        ? const LabChip.live('Tervalidasi',
                            key: ValueKey('ok'))
                        : (valRec.isRevisionRequested
                            ? const LabChip.danger('Revisi Diminta',
                                key: ValueKey('rev'))
                            : const LabChip.warn('Menunggu Validasi',
                                key: ValueKey('wait'))),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: _pickCourse,
                    child: Container(
                      height: 36,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: PrakNeu.button(radius: 12),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('Ganti Praktikum',
                              style: labText(12, w: kBold, c: Colors.black)),
                          const SizedBox(width: 8),
                          const LabIcon('chevron_down',
                              size: 12, color: ItlgColors.textSubtle),
                        ],
                      ),
                    ),
                  ),
                ),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickCourse,
                  child: DosenClassTitle(
                    code: course.kelas,
                    courseName: course.name,
                  ),
                ),
                NeuStatRow(
                  stats: [
                    NeuStat(
                      icon: 'people_group',
                      label: 'Praktikan',
                      value: '${summary.totalCount}',
                    ),
                    NeuStat(
                      icon: 'trophy',
                      label: 'Rata-rata',
                      value: summary.avgScore,
                    ),
                    NeuStat(
                      icon: 'check',
                      label: 'Lulus',
                      value: '${summary.passCount}',
                    ),
                  ],
                ),
                LabMeta(
                  icon: 'people_group',
                  text: 'Dinilai oleh ${course.asisten} & Tim Asisten',
                ),
              ],
            ),
            // Kartu Pintasan "Sanggahan Nilai"
            NeuListItem(
              leading: const NeuIconTile('triangle_alert'),
              title: 'Sanggahan Nilai',
              subtitle: pendingAppeals > 0
                  ? '$pendingAppeals koreksi nilai menunggu keputusan anda'
                  : 'Semua sanggahan nilai sudah diputuskan',
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (pendingAppeals > 0) ...[
                    LabTag.red('$pendingAppeals Baru'),
                    const SizedBox(width: 6),
                  ],
                  const LabIcon('chevron_right',
                      size: 16, color: ItlgColors.primary),
                ],
              ),
              onTap: () => labPush(
                context,
                SanggahanNilaiReviewPage(
                  isDosen: true,
                  onLogoTap: widget.onHome,
                ),
              ),
            ),
            NeuCard(
              children: [
                Row(
                  children: [
                    const LabSectionTitle(
                        icon: 'clipboard', text: 'Rekap Nilai Akhir'),
                    const Spacer(),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _pickCourse,
                      child: Text('${course.meetings.length} / 12 Modul',
                          style: labText(12, c: ItlgColors.primary)),
                    ),
                  ],
                ),
                LabMeta(
                  icon: 'chart_bar',
                  text: 'Bobot: ${nilaiSync.weightsFor(courseId).summaryLabel}',
                  maxLines: 2,
                ),
                DosenGradeTable(
                  grades: livePreview,
                  onTapGrade: (g) => dosenShowGradeDetail(
                    context,
                    grade: g,
                    courseId: courseId,
                    kelas: course.kelas,
                  ),
                ),
                NeuOutlineButton(
                  icon: 'chevron_down',
                  label: othersCount > 0
                      ? 'Lihat $othersCount Praktikan Lainnya'
                      : 'Lihat Rekap Lengkap',
                  onTap: () => labPush(
                    context,
                    DosenRekapNilaiPage(
                      store: store,
                      courseId: courseId,
                      onLogoTap: widget.onHome,
                    ),
                  ),
                ),
              ],
            ),
            done
                ? const DosenInfoBox(
                    icon: 'circle_check',
                    text: 'Nilai akhir sudah disahkan dan tidak dapat diubah lagi '
                        'oleh asisten.',
                  )
                : DosenInfoBox(
                    icon: 'info',
                    text: nilaiSync.validationProblem(courseId) ??
                        'Setelah divalidasi, nilai tampil ke praktikan dan '
                            'asisten tidak bisa mengubahnya lagi.',
                  ),
            if (done)
              const DosenDisabledButton(
                  icon: 'check', label: 'Sudah Divalidasi')
            else
              LabColumn(
                gap: 12,
                children: [
                  LabPrimaryButton(
                    icon: 'check',
                    label: 'Validasi Nilai',
                    large: true,
                    onTap: () => _validate(courseId, course.kelas),
                  ),
                  NeuOutlineButton(
                    icon: 'pencil',
                    label: 'Minta Revisi ke Asisten',
                    large: true,
                    onTap: () => labPush(
                      context,
                      DosenMintaRevisiPage(
                        courseId: courseId,
                        onLogoTap: widget.onHome,
                      ),
                    ),
                  ),
                ],
              ),
          ],
        );
      },
    );
  }
}
