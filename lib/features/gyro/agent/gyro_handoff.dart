// Titipan isian form dari Gyro ke halaman tujuan.
//
// Adapter menitipkan nilai (mis. jenis izin, nomor meja, isi pengumuman)
// sebelum membuka halaman; halaman mengambilnya di initState lalu menyorot
// kolom yang diisi Gyro. Titipan hanya bisa diambil sekali.
class GyroHandoff {
  GyroHandoff._();
  static final GyroHandoff instance = GyroHandoff._();

  static const String praktikanIzin = 'praktikan.izin';
  static const String praktikanKerusakan = 'praktikan.kerusakan';
  static const String aslabPengumuman = 'aslab.pengumuman';
  static const String aslabKendala = 'aslab.kendala';

  final Map<String, (Map<String, Object?>, DateTime)> _data = {};

  void put(String key, Map<String, Object?> values) =>
      _data[key] = (values, DateTime.now());

  /// Ambil titipan (berlaku 2 menit) lalu hapus.
  Map<String, Object?>? take(String key) {
    final v = _data.remove(key);
    if (v == null) return null;
    if (DateTime.now().difference(v.$2) > const Duration(minutes: 2))
      return null;
    return v.$1;
  }
}
