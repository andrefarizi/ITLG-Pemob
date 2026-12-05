import 'package:flutter/material.dart';

import '../../core/services/exam_sync_service.dart';
import '../../core/services/praktikum_sync_service.dart';

import '../laboran/widgets/laboran_ui.dart';
import '../shared/ubah_kata_sandi_page.dart';
import 'pages/praktikan_ajukan_izin_page.dart';
import 'pages/praktikan_detail_absensi_page.dart';
import 'pages/praktikan_detail_materi_page.dart';
import 'pages/praktikan_detail_nilai_page.dart';
import 'pages/praktikan_detail_pertemuan_page.dart';
import 'pages/praktikan_detail_praktikum_page.dart';
import 'pages/praktikan_edit_tugas_page.dart';
import 'pages/praktikan_hasil_kuis_page.dart';
import 'pages/praktikan_kuis_page.dart';
import 'pages/praktikan_laporkan_kerusakan_page.dart';
import 'pages/praktikan_meja_kamu_page.dart';
import 'pages/praktikan_notifikasi_page.dart';
import 'pages/praktikan_penilaian_asisten_page.dart';
import 'pages/praktikan_pengumuman_page.dart';
import 'pages/praktikan_pilih_meja_page.dart';
import 'pages/praktikan_pilih_metode_page.dart';
import 'pages/praktikan_sanggah_nilai_page.dart';
import 'pages/praktikan_scan_qr_page.dart';
import 'pages/praktikan_tanda_tangan_page.dart';
import 'pages/praktikan_tombol_hadir_page.dart';
import 'pages/praktikan_ujian_pilgan_page.dart';
import 'pages/praktikan_ujian_project_page.dart';
import 'praktikan_store.dart';

/// Indeks tab navbar Praktikan.
class PrakTab {
  PrakTab._();
  static const int beranda = 0;
  static const int praktikum = 1;
  static const int absensi = 2;
  static const int nilai = 3;
  static const int profil = 4;
}

/// Semua perpindahan halaman Praktikan.
class PraktikanNav {
  final PraktikanStore store;

  /// Tutup semua halaman detail lalu buka tab tertentu.
  final void Function(int tab) goTab;

  /// Context milik PraktikanShell (tetap ada setelah halaman detail ditutup).
  final BuildContext Function() rootContext;

  PraktikanNav({
    required this.store,
    required this.goTab,
    required this.rootContext,
  });

  void home() => goTab(PrakTab.beranda);

  Future<void> _open(BuildContext context, Widget page, bool replace) {
    if (!replace) return labPush(context, page);
    return Navigator.of(context).pushReplacement(
      PageRouteBuilder<void>(
        transitionDuration: const Duration(milliseconds: 300),
        reverseTransitionDuration: const Duration(milliseconds: 300),
        pageBuilder: (_, __, ___) => page,
        transitionsBuilder: (_, anim, __, child) => SlideTransition(
          position: Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero)
              .animate(CurvedAnimation(parent: anim, curve: Curves.easeOut)),
          child: child,
        ),
      ),
    );
  }

  // Beranda

  Future<void> notifikasi(BuildContext c) =>
      _open(c, PraktikanNotifikasiPage(nav: this), false);

  Future<void> pengumuman(BuildContext c) =>
      _open(c, PraktikanPengumumanPage(nav: this), false);

  // Praktikum

  Future<void> detailPraktikum(BuildContext c, PrakCourse course) =>
      _open(c, PraktikanDetailPraktikumPage(nav: this, course: course), false);

  /// Buka halaman UTS / UAS sesuai tipe ujian (Pilihan Ganda atau Project).
  Future<void> bukaUjian(
    BuildContext c, {
    required PrakCourse course,
    required PraktikumExamRecord exam,
  }) =>
      _open(
        c,
        exam.type == ExamType.pilgan
            ? PraktikanUjianPilganPage(nav: this, course: course, exam: exam)
            : PraktikanUjianProjectPage(nav: this, course: course, exam: exam),
        false,
      );

  Future<void> detailPertemuan(
    BuildContext c,
    PrakCourse course,
    PrakMeeting meeting,
  ) =>
      _open(
        c,
        PraktikanDetailPertemuanPage(nav: this, course: course, meeting: meeting),
        false,
      );

  Future<void> detailMateri(
    BuildContext c, {
    PrakCourse? course,
    PrakMeeting? meeting,
    bool replace = false,
  }) =>
      _open(
        c,
        PraktikanDetailMateriPage(nav: this, course: course, meeting: meeting),
        replace,
      );

  Future<void> editTugas(
    BuildContext c, {
    PrakCourse? course,
    PrakMeeting? meeting,
  }) =>
      _open(
        c,
        PraktikanEditTugasPage(nav: this, course: course, meeting: meeting),
        false,
      );

  Future<void> kuis(
    BuildContext c, {
    PrakCourse? course,
    PrakMeeting? meeting,
  }) =>
      _open(
        c,
        PraktikanKuisPage(nav: this, course: course, meeting: meeting),
        false,
      );

  Future<void> hasilKuis(
    BuildContext c, {
    PrakCourse? course,
    PrakMeeting? meeting,
    bool replace = false,
  }) =>
      _open(
        c,
        PraktikanHasilKuisPage(nav: this, course: course, meeting: meeting),
        replace,
      );

  Future<void> penilaianAsisten(
    BuildContext c,
    PrakCourse course, {
    bool open = true,
    bool replace = false,
  }) =>
      _open(
        c,
        PraktikanPenilaianAsistenPage(nav: this, course: course, open: open),
        replace,
      );

  // Presensi

  Future<void> presensi(BuildContext c) =>
      _open(c, PraktikanPilihMetodePage(nav: this), false);

  Future<void> scanQr(BuildContext c, {bool replace = false}) =>
      _open(c, PraktikanScanQrPage(nav: this), replace);

  Future<void> tombolHadir(BuildContext c, {bool replace = false}) =>
      _open(c, PraktikanTombolHadirPage(nav: this), replace);

  Future<void> tandaTangan(
    BuildContext c, {
    String method = 'location',
    String? courseId,
    int? meetingNumber,
    double? lat,
    double? lng,
    double? distanceMeters,
  }) =>
      _open(
        c,
        PraktikanTandaTanganPage(
          nav: this,
          method: method,
          courseId: courseId,
          meetingNumber: meetingNumber,
          lat: lat,
          lng: lng,
          distanceMeters: distanceMeters,
        ),
        false,
      );

  /// Navigasi ke halaman pilih meja setelah presensi berhasil.
  void pilihMejaFromPresensi() {
    home();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = rootContext();
      if (c.mounted) labPush(c, PraktikanPilihMejaPage(nav: this));
    });
  }

  /// Setelah booking: Pilih Meja diganti Meja Kamu (Kembali → Beranda).
  /// Pilih/ubah meja dari halaman mana pun (mis. Detail Pertemuan);
  /// tombol Kembali kembali ke halaman asal.
  Future<void> pilihMeja(BuildContext c) =>
      _open(c, PraktikanPilihMejaPage(nav: this), false);

  Future<void> mejaKamu(BuildContext c, {bool replace = false}) =>
      _open(c, PraktikanMejaKamuPage(nav: this), replace);

  Future<void> laporkanKerusakan(BuildContext c) =>
      _open(c, PraktikanLaporkanKerusakanPage(nav: this), false);

  // Absensi

  Future<void> detailAbsensi(BuildContext c, PrakCourse course) =>
      _open(c, PraktikanDetailAbsensiPage(nav: this, course: course), false);

  Future<void> ajukanIzin(
    BuildContext c,
    PrakCourse course,
    PrakMeeting meeting, {
    bool replace = false,
  }) =>
      _open(
        c,
        PraktikanAjukanIzinPage(nav: this, course: course, meeting: meeting),
        replace,
      );

  // Nilai

  Future<void> detailNilai(BuildContext c, PrakCourse course) =>
      _open(c, PraktikanDetailNilaiPage(nav: this, course: course), false);

  Future<void> sanggah(BuildContext c, PrakCourse course, PrakGrade grade) =>
      _open(c,
          PraktikanSanggahNilaiPage(nav: this, course: course, grade: grade),
          false);

  // Profil

  Future<void> ubahKataSandi(BuildContext c) =>
      _open(c, UbahKataSandiPage(onLogoTap: home), false);

  // Notifikasi

  /// Navigasi ke halaman terkait saat item notifikasi diketuk.
  void openNotif(
    BuildContext c,
    PrakNotifTarget target, {
    String? courseId,
    int? meetingNumber,
  }) {
    final sync = PraktikumSyncService.instance;
    final course = courseId != null ? sync.courseById(courseId) : null;
    final meeting = (courseId != null && meetingNumber != null)
        ? sync.meetingFor(courseId, meetingNumber)
        : null;
    switch (target) {
      case PrakNotifTarget.editTugas:
        editTugas(c, course: course, meeting: meeting);
        break;
      case PrakNotifTarget.presensi:
        presensi(c);
        break;
      case PrakNotifTarget.pengumuman:
        pengumuman(c);
        break;
      case PrakNotifTarget.detailAbsensi:
        detailAbsensi(c, course ?? store.mobile);
        break;
      case PrakNotifTarget.kuis:
        kuis(c, course: course, meeting: meeting);
        break;
      case PrakNotifTarget.detailNilai:
        detailNilai(c, course ?? store.mobile);
        break;
      case PrakNotifTarget.laporkanKerusakan:
        laporkanKerusakan(c);
        break;
      case PrakNotifTarget.detailPraktikum:
        detailPraktikum(c, course ?? store.mobile);
        break;
    }
  }
}
