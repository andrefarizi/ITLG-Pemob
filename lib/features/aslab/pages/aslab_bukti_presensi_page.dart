import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' show LatLng;

import '../../../core/services/location_service.dart';
import '../../../core/services/praktikum_sync_service.dart';
import '../../../core/services/presensi_sync_service.dart';
import '../../laboran/widgets/laboran_ui.dart';
import '../../praktikan/praktikan_store.dart';
import '../../praktikan/widgets/praktikan_ui.dart';
import '../../praktikan/widgets/prak_google_map.dart';
import '../aslab_nav.dart';
import '../aslab_store.dart';

/// Halaman Bukti Presensi Asisten Lab.
class AslabBuktiPresensiPage extends StatelessWidget {
  final AslabNav nav;
  final AslabPresence? presence;
  final String courseId;
  final int meetingNumber;
  const AslabBuktiPresensiPage({
    super.key,
    required this.nav,
    this.presence,
    this.courseId = 'pemob',
    this.meetingNumber = 4,
  });

  @override
  Widget build(BuildContext context) {
    final presensi = PresensiSyncService.instance;
    final course = PraktikumSyncService.instance.courseById(courseId);
    final classShort = course.kelas.contains(' - ')
        ? course.kelas.split(' - ').last
        : course.kelas;
    final meetingObj = course.meetings.firstWhere(
      (m) => m.number == meetingNumber,
      orElse: () => course.meetings.first,
    );
    final dateShort = meetingObj.date.split(' • ').first;
    final st = presence?.student ?? kRina;
    // Hanya catatan pertemuan ini (tanpa cadangan dari pertemuan lain).
    final rec = presensi.recordFor(courseId, meetingNumber, st.nim);
    final status = rec?.status;
    final present = status == PrakAttend.hadir;
    final statusChip = switch (status) {
      PrakAttend.hadir => const LabChip.live('Hadir'),
      PrakAttend.izin => const LabChip.info('Izin'),
      PrakAttend.alpa => const LabChip.danger('Alpa'),
      PrakAttend.pending => const LabChip.warn('Menunggu Keputusan'),
      _ => const LabChip.idle('Belum Presensi'),
    };
    // Lokasi hanya ada bila praktikan presensi lewat tombol + GPS.
    final lat = rec?.lat;
    final lng = rec?.lng;
    final distance = rec?.distanceMeters;
    final session = presensi.openSessionFor(courseId, meetingNumber);
    final radius = session?.radiusMeters ?? 50;
    final inside = distance != null && distance <= radius;
    final hasLocation =
        present && rec?.method == 'location' && lat != null && lng != null;
    final clock = rec != null
        ? '${rec.recordedAt.toLocal().hour.toString().padLeft(2, '0')}:${rec.recordedAt.toLocal().minute.toString().padLeft(2, '0')} WIB'
        : '-';
    final signatureUrl = (rec != null && present && rec.hasSignature)
        ? presensi.signatureUrl(courseId, meetingNumber, st.nim,
            version: rec.recordedAt)
        : null;
    final methodText = rec == null
        ? 'Belum ada catatan presensi'
        : switch (rec.method) {
            'qr' => 'Diverifikasi dengan Pindai QR Presensi',
            'location' => 'Diverifikasi dengan Tombol Hadir + Lokasi',
            'izin' => rec.note.isEmpty ? 'Melalui pengajuan izin' : rec.note,
            _ => rec.note.isEmpty ? 'Dicatat manual oleh asisten' : rec.note,
          };

    return NeuSubPage(
      onLogoTap: nav.home,
      children: [
        NeuCard(
          children: [
            PrakSpaceRow(
              left: statusChip,
              right: LabTag.blue('Pertemuan $meetingNumber'),
            ),
            LabPerson(
              initials: st.initials,
              name: st.name,
              caption: '${st.nim} • ${course.kelas}',
            ),
            LabColumn(
              gap: 8,
              cross: CrossAxisAlignment.start,
              children: [
                LabMeta(
                  icon: 'book_open',
                  text: 'Praktikum ${course.name} • $classShort',
                ),
                LabMeta(icon: 'clock', text: '$dateShort • $clock'),
                LabMeta(
                  icon: 'gesture_tap_button',
                  text: methodText,
                ),
              ],
            ),
          ],
        ),
        if (!hasLocation)
          PrakNotice.info(
            icon: 'info',
            text: present && rec?.method == 'qr'
                ? 'Presensi lewat QR di layar lab, jadi tidak ada titik lokasi.'
                : 'Tidak ada lokasi presensi untuk status ini.',
          )
        else
        NeuCard(
          children: [
            PrakSpaceRow(
              left: const LabSectionTitle(
                  icon: 'location', text: 'Lokasi Presensi'),
              right: distance == null
                  ? const LabChip.idle('Jarak Tidak Tercatat')
                  : inside
                  ? const LabChip.live('Di Dalam Area')
                  : const LabChip.danger('Di Luar Area'),
            ),
            PrakGoogleMap(
              inside: inside,
              userPos: LatLng(lat, lng),
              labName: session?.labName ?? course.room,
              labLat: session?.lat ?? kLabLat,
              labLng: session?.lng ?? kLabLng,
              radius: radius,
            ),
            NeuInsetBox(
              child: LabColumn(
                gap: 10,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const LabIcon('location',
                          size: 16, color: Color(0xFF850909)),
                      const SizedBox(width: 10),
                      Expanded(
                        child: LabColumn(
                          gap: 2,
                          children: [
                            Text('Lokasi Saat Presensi',
                                style: labText(11,
                                    w: kMedium, c: const Color(0xFF6B7280))),
                            Text(presensi.labPlaceLabel(course.room),
                                style: labText(12, w: kBold)),
                            Text(
                                'Fasilkom-TI USU, Jl. Alumni, Padang Bulan, '
                                'Medan',
                                style: labText(12,
                                    c: const Color(0xFF5B636B))),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const PrakDivider(),
                  PrakSpaceRow(
                    left: LabMeta(
                        icon: 'crosshairs_gps',
                        text:
                            '${lat.toStringAsFixed(4)}, ${lng.toStringAsFixed(4)}'),
                    right: LabMeta(icon: 'clock', text: 'Tercatat $clock'),
                  ),
                ],
              ),
            ),
            NeuStatRow(
              gap: 13,
              stats: [
                NeuStat(
                  icon: 'map_marker_radius_outline',
                  label: 'Jarak dari Lab',
                  value: distance == null ? '-' : '${distance.round()} meter',
                ),
                NeuStat(
                  icon: 'crosshairs_gps',
                  label: 'Radius Presensi',
                  value: '${radius.round()} meter',
                ),
              ],
            ),
          ],
        ),
        NeuCard(
          children: [
            PrakSpaceRow(
              left: const LabSectionTitle(
                  icon: 'signature_freehand', text: 'Tanda Tangan'),
              right: LabMeta(icon: 'clock', text: clock),
            ),
            SizedBox(
              height: 170,
              child: LayoutBuilder(
                builder: (context, box) => Stack(
                  children: [
                    const Positioned.fill(child: NeuInsetBox(child: SizedBox())),
                    // Goresan asli praktikan dari Storage (ukuran kanvas sama).
                    Positioned.fill(
                      child: signatureUrl == null
                          ? Center(
                              child: Text(
                                rec == null
                                    ? 'Belum ada presensi'
                                    : 'Tanpa tanda tangan',
                                style: labText(12,
                                    c: const Color(0xFF6B7280)),
                              ),
                            )
                          : Image.network(
                              signatureUrl,
                              fit: BoxFit.contain,
                              errorBuilder: (_, __, ___) => Center(
                                child: Text(
                                  'Gambar tanda tangan tidak ditemukan',
                                  style: labText(12,
                                      c: const Color(0xFF6B7280)),
                                ),
                              ),
                            ),
                    ),
                    Positioned(
                      left: 25,
                      right: 25,
                      top: 131.25,
                      child: Container(
                          height: 1.5, color: LabColors.divider),
                    ),
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 144,
                      child: Text(
                        signatureUrl == null
                            ? ''
                            : 'Ditandatangani oleh ${st.name}',
                        textAlign: TextAlign.center,
                        style: labText(11,
                            w: kMedium, c: const Color(0xFF6B7280)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        NeuOutlineButton(
          icon: 'pencil',
          label: 'Ubah Status Kehadiran',
          large: true,
          onTap: () => Navigator.of(context).maybePop(),
        ),
      ],
    );
  }
}
