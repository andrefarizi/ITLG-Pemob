# -*- coding: utf-8 -*-
"""Set uji kalimat PANJANG & berantakan untuk otak Gyro.

Ditulis tangan, TIDAK dipakai untuk pelatihan (hanya untuk mengukur).
Format: (peran, kalimat, intent yang diharapkan)
"""
P, A, L, D = 'praktikan', 'aslab', 'laboran', 'dosen'

LONG = [
    # ---------------- praktikan
    (P, 'jadi gini gyro tadi aku baru bangun terus aku lupa banget hari ini ada praktikum apa aja dan jam berapa ya', 'p_jadwal'),
    (P, 'eh gyro aku mau nanya dong besok tuh aku ada kelas praktikum nggak soalnya aku mau izin pulang kampung tapi takut bentrok', 'p_jadwal'),
    (P, 'hmm gyro kira kira praktikum pemrograman mobile minggu ini dimulai jam berapa dan di lab mana soalnya aku belum pernah ke sana', 'p_jadwal'),
    (P, 'permisi gyro maaf ganggu aku cuma mau memastikan apakah ada tugas yang belum aku kumpulkan soalnya aku takut kelewatan deadline nya', 'p_deadline'),
    (P, 'gyro tolong cekin dong tugas tugas aku yang masih numpuk dan kapan batas terakhir pengumpulannya biar aku bisa atur waktu', 'p_deadline'),
    (P, 'aku tuh sebenarnya sudah selesai ngerjain laporan praktikum flutter tapi bingung mau upload dimana tolong bukain halaman pengumpulannya ya', 'p_kumpul_tugas'),
    (P, 'gyro aku mau kirim file tugas pertemuan lima pemob nih udah aku zip semua tinggal diunggah aja', 'p_kumpul_tugas'),
    (P, 'oke jadi asisten bilang hari ini ada post test setelah materi selesai tolong bukain kuisnya ya gyro biar aku langsung kerjakan', 'p_kuis'),
    (P, 'aku penasaran banget nilai kuis yang kemarin aku kerjain itu dapat berapa ya gyro bisa tolong lihatkan hasilnya', 'p_kuis'),
    (P, 'sebelum praktikum dimulai aku pengen baca baca dulu materi modul empat tentang state management biar nggak bengong pas di lab', 'p_materi'),
    (P, 'gyro aku mau download file modul praktikum basis data yang terbaru soalnya punyaku hilang waktu ganti hp', 'p_materi'),
    (P, 'aku sudah duduk di lab jaringan satu nih dan asisten sudah buka presensi jadi tolong bantu aku absen sekarang ya gyro', 'p_presensi'),
    (P, 'gyro aku telat lima menit nih masih bisa absen nggak ya kalau bisa tolong bukain halaman presensinya cepetan', 'p_presensi'),
    (P, 'asisten nampilin kode qr di proyektor tolong buka kamera buat scan barcode absennya dong gyro', 'p_scan_qr'),
    (P, 'gyro aku pengen tahu sejauh ini aku sudah hadir berapa kali dan sudah berapa kali izin di praktikum pemrograman mobile', 'p_rekap_hadir'),
    (P, 'kayaknya aku pernah nggak masuk sekali deh tolong cek riwayat absensiku apakah tercatat alpa atau izin', 'p_rekap_hadir'),
    (P, 'gyro besok aku harus ke rumah sakit buat kontrol jadi aku nggak bisa ikut praktikum tolong bantu aku bikin surat izin sakit ya', 'p_izin'),
    (P, 'nenek aku meninggal jadi aku harus pulang kampung minggu ini aku mau mengajukan izin untuk pertemuan enam basis data', 'p_izin'),
    (P, 'aku dapat kabar nilai praktikum sudah keluar nih gyro rata rata nilai aku berapa ya sekarang', 'p_nilai'),
    (P, 'tolong lihatkan dong nilai modul tiga aku di pemob soalnya katanya sudah dinilai sama asisten tadi malam', 'p_nilai'),
    (P, 'gyro nilai modul dua aku kok cuma enam puluh padahal aku sudah kumpul tepat waktu dan lengkap aku mau protes nilainya', 'p_sanggah'),
    (P, 'aku merasa penilaian tugas aku kurang adil karena semua fitur sudah jalan jadi aku mau mengajukan banding ke asisten', 'p_sanggah'),
    (P, 'aku baru masuk lab dan bingung mau duduk dimana tolong carikan komputer yang masih kosong terus aku mau pakai itu', 'p_pilih_meja'),
    (P, 'gyro aku mau pindah tempat duduk soalnya pc yang aku pakai sekarang lemot banget', 'p_pilih_meja'),
    (P, 'tadi aku sempat keluar sebentar dan lupa aku duduk di meja nomor berapa tolong ingatkan aku ya gyro', 'p_meja_saya'),
    (P, 'praktikum sudah selesai jadi aku mau mengakhiri pemakaian komputer yang aku pakai biar bisa dipakai orang lain', 'p_meja_saya'),
    (P, 'temanku mau ikut praktikum susulan masih ada berapa komputer yang kosong di lab sekarang gyro', 'p_meja_kosong'),
    (P, 'gyro komputer di meja nomor tujuh ini layarnya kedip kedip terus dan mouse nya juga nggak bisa diklik tolong laporkan ya', 'p_lapor_rusak'),
    (P, 'internet di lab jaringan dua mati dari tadi pagi aku nggak bisa download library flutter tolong buatkan laporan kerusakan', 'p_lapor_rusak'),
    (P, 'minggu lalu aku sudah melaporkan keyboard yang rusak tapi sampai sekarang belum diganti status laporannya sudah sampai mana ya', 'p_status_laporan'),
    (P, 'aku dengar ada perubahan jadwal praktikum dari asisten apakah ada pengumuman baru yang belum aku baca', 'p_pengumuman'),
    (P, 'gyro aku mau kasih penilaian buat asisten praktikum yang ngajar kami soalnya dia sabar banget jelasinnya', 'p_nilai_asisten'),
    (P, 'kapan ya ujian tengah semester praktikum pemrograman mobile dimulai dan formatnya pilihan ganda atau project', 'p_ujian'),
    (P, 'aku mau lihat semua mata praktikum yang aku ambil semester ini beserta asisten dan ruangannya', 'p_daftar_praktikum'),
    (P, 'tolong bukakan halaman detail praktikum basis data aku mau lihat daftar pertemuannya dari awal', 'p_buka_praktikum'),
    # ---------------- aslab
    (A, 'gyro aku lupa hari kamis ini aku kebagian ngajar kelas apa dan jam berapa tolong cek jadwal mengajarku', 'a_jadwal_mengajar'),
    (A, 'minggu ini aku ada ujian di kampus jadi aku mau tukar jadwal mengajar hari rabu dengan asisten lain bisa bantu ajukan', 'a_tukar_jadwal'),
    (A, 'tadi ada yang chat aku minta tukar jadwal ngajar katanya sudah diajukan lewat aplikasi tolong cek permintaannya', 'a_riwayat_tukar'),
    (A, 'aku sudah sampai di lab dan laboran sudah tampilin qr nya tolong bukain pemindai buat presensi mengajar aku', 'a_presensi_mengajar'),
    (A, 'dari kemarin banyak praktikan yang kirim surat izin sakit tolong cek berapa yang belum aku proses ya gyro', 'a_persetujuan_izin'),
    (A, 'kelas pemrograman mobile pertemuan enam sudah mau mulai tolong buatkan sesi presensi supaya praktikan bisa absen', 'a_buat_sesi'),
    (A, 'praktikumnya sudah selesai dan semua sudah pulang tolong tutup sesi absensinya sekarang ya gyro', 'a_akhiri_sesi'),
    (A, 'aku mau lihat sudah berapa praktikan yang hadir di sesi presensi yang sedang berjalan sekarang', 'a_sesi_aktif'),
    (A, 'tugas praktikan minggu lalu numpuk banget dan belum aku koreksi sama sekali tolong tunjukkan mana yang belum dinilai', 'a_evaluasi_tugas'),
    (A, 'aku penasaran rata rata nilai post test kelas basis data pertemuan empat tolong bukakan hasil kuisnya', 'a_hasil_kuis'),
    (A, 'laboran bilang lab dua dipakai acara jadi praktikum diundur tolong buatkan pengumuman ke semua praktikan', 'a_buat_pengumuman'),
    (A, 'proyektor di lab jaringan tiga tidak mau menyala dari tadi tolong bantu aku lapor ke laboran', 'a_lapor_kendala'),
    (A, 'aku mau upload modul pertemuan tujuh beserta tugasnya buat kelas pemrograman mobile', 'a_tambah_materi'),
    (A, 'ada beberapa praktikan yang protes nilai tugas mereka tolong cek sanggahan yang masuk', 'a_sanggahan'),
    (A, 'ujian tengah semester praktikum tinggal dua minggu lagi aku mau mulai bikin soal uts nya sekarang', 'a_ujian'),
    (A, 'tolong buka kelas basis data yang aku pegang aku mau cek daftar pertemuannya', 'a_praktikum_saya'),
    # ---------------- laboran
    (L, 'pagi ini aku belum sempat cek aplikasi ada berapa laporan kerusakan baru yang masuk dari praktikan dan asisten', 'l_laporan_kerusakan'),
    (L, 'tolong bukakan laporan nomor LK nol nol dua belas aku mau ubah statusnya karena mousenya sudah aku ganti', 'l_buka_laporan'),
    (L, 'ada dosen yang bilang mau pinjam lab buat seminar apakah permintaan peminjaman ruangannya sudah masuk', 'l_ruangan'),
    (L, 'aku mau cek kesiapan software dan jumlah komputer di lab jaringan dua sebelum praktikum besok', 'l_inventaris'),
    (L, 'tolong tampilkan denah meja lab jaringan satu aku mau lihat siapa saja yang lagi pakai komputer', 'l_denah'),
    (L, 'sebelum semester baru aku mau tahu ada berapa komputer yang rusak di semua lab', 'l_meja_rusak'),
    (L, 'asisten sudah mulai datang tolong buatkan kode presensi untuk mereka dan tampilkan qr nya', 'l_presensi_asisten'),
    (L, 'kemarin datang lima komputer baru dari kampus aku mau mendaftarkannya ke inventaris lab jaringan empat', 'l_tambah_perangkat'),
    # ---------------- dosen
    (D, 'saya mau tahu rekap nilai praktikum mana saja yang sudah dikirim asisten tapi belum saya validasi', 'd_validasi'),
    (D, 'tolong tampilkan rekap nilai akhir kelas pemrograman mobile saya ingin melihat berapa mahasiswa yang lulus', 'd_rekap_nilai'),
    (D, 'untuk rapat jurusan besok saya butuh laporan kehadiran praktikum dalam bentuk pdf tolong siapkan', 'd_laporan'),
    (D, 'laporan yang saya unduh minggu lalu tersimpan dimana ya saya mau lihat riwayatnya', 'd_riwayat_unduhan'),
    (D, 'siapa saja mahasiswa yang kehadirannya di bawah tujuh puluh lima persen atau nilainya di bawah batas', 'd_peringatan'),
    (D, 'apakah ada sanggahan nilai yang sudah direkomendasikan asisten dan menunggu keputusan saya', 'd_sanggahan'),
    (D, 'saya ingin mengirim arahan ke asisten agar menindaklanjuti mahasiswa yang sering tidak hadir', 'd_hubungi'),
    # ---------------- umum
    (P, 'halo gyro selamat pagi semoga harimu menyenangkan ya', 'sapa'),
    (A, 'oke makasih banyak ya gyro kamu sangat membantu hari ini', 'terima_kasih'),
    (L, 'aku masih baru pakai aplikasi ini sebenarnya kamu bisa bantu apa saja sih', 'bantuan'),
    (D, 'apakah anda bisa mengenali siapa yang sedang berbicara dengan anda sekarang', 'siapa_aku'),
    (P, 'gyro sekarang tuh sebenarnya sudah jam berapa ya hp ku lagi nggak lihat jam', 'waktu'),
    (A, 'ada notifikasi atau kabar penting yang belum aku baca dari tadi pagi nggak', 'cek_notifikasi'),
    (P, 'semua notifikasi itu sudah aku baca kok tolong tandai semuanya sudah dibaca biar nggak muncul angka merah', 'tandai_dibaca'),
    (L, 'aku curiga akun aku pernah dibuka orang lain jadi aku mau ganti kata sandi sekarang juga', 'ubah_sandi'),
    (D, 'saya sudah selesai menggunakan aplikasi tolong keluarkan saya dari akun ini', 'keluar_akun'),
    (P, 'kayaknya kamu masih suka salah kenal suaraku deh aku mau latihan suara biar kamu lebih hafal', 'latih_suara'),
    (P, 'ya sudah lanjutkan saja aku setuju', 'ya'),
    (A, 'nggak usah deh jangan dulu nanti aja', 'tidak'),
    (P, 'aduh aku capek banget hari ini praktikumnya susah semangatin aku dong', 'obrolan'),
]

# Salah dengar STT (kata terpecah / tergabung / mirip bunyi)
STT = [
    (P, 'gyro jadwal pe mob hari ini', 'p_jadwal'),
    (P, 'dead lain tugas basdat kapan', 'p_deadline'),
    (P, 'buka kuis pemrograman mo bile', 'p_kuis'),
    (P, 'saya mau ab sen sekarang', 'p_presensi'),
    (P, 'nilai saya di basis data berapa', 'p_nilai'),
    (A, 'jadwal ngajar kamis', 'a_jadwal_mengajar'),
    (A, 'tutup sesi pre sensi', 'a_akhiri_sesi'),
    (L, 'buka laporan el ka dua belas', 'l_buka_laporan'),
    (L, 'denah meja lap jaringan dua', 'l_denah'),
    (D, 'mahasiswa beresiko', 'd_peringatan'),
]

# Dua perintah dalam satu kalimat → harus terdeteksi DUA intent
MULTI = [
    (P, 'gyro cek jadwal besok terus habis itu bukain nilai aku ya', ['p_jadwal', 'p_nilai']),
    (P, 'tolong lihat deadline tugas pemob lalu bukakan halaman pengumpulan tugasnya', ['p_deadline', 'p_kumpul_tugas']),
    (A, 'cek izin praktikan yang menunggu terus buatkan sesi presensi pemob pertemuan enam', ['a_persetujuan_izin', 'a_buat_sesi']),
    (L, 'berapa laporan kerusakan baru dan habis itu tampilkan denah lab jaringan dua', ['l_laporan_kerusakan', 'l_denah']),
    (D, 'tampilkan mahasiswa berisiko lalu unduh laporan kehadiran pdf', ['d_peringatan', 'd_laporan']),
]
