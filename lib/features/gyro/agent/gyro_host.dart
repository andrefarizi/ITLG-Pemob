// Penghubung Gyro dengan shell peran yang sedang aktif.
//
// Setiap shell (Praktikan/Aslab/Laboran/Dosen) mendaftarkan adapter-nya di
// initState lewat GyroHost.instance.attach(...) dan melepasnya di dispose.
// Dengan begitu Gyro bisa membuka halaman memakai navigator peran yang benar
// dan membaca data milik peran itu saja.
import '../brain/gyro_entities.dart';
import 'gyro_types.dart';

abstract class GyroRoleAdapter {
  /// 'praktikan' | 'aslab' | 'laboran' | 'dosen' (sama dengan label model).
  String get role;

  /// Mata praktikum yang relevan untuk dicocokkan dari ucapan.
  List<GyroCourseRef> get courses;

  /// Saran perintah awal untuk peran ini.
  List<String> get starterSuggestions;

  /// Ringkasan kemampuan (untuk intent "bantuan").
  String get capabilitySummary;

  /// Buka tab utama (0 = Beranda, 4 = Profil, dst. sesuai shell).
  void openTab(int tab);

  /// Buka halaman notifikasi peran ini.
  Future<void> openNotifications();

  /// Buka halaman Ubah Kata Sandi.
  Future<void> openChangePassword();

  /// Jalankan intent khusus peran. Kembalikan null bila intent tidak dikenal
  /// adapter ini (agent akan menjawab dengan pesan umum).
  Future<GyroReply?> handle(GyroRequest request);
}

class GyroHost {
  GyroHost._();
  static final GyroHost instance = GyroHost._();

  GyroRoleAdapter? _adapter;
  GyroRoleAdapter? get adapter => _adapter;

  void attach(GyroRoleAdapter adapter) => _adapter = adapter;

  void detach(GyroRoleAdapter adapter) {
    if (identical(_adapter, adapter)) _adapter = null;
  }
}
