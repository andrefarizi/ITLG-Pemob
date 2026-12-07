# -*- coding: utf-8 -*-
"""Katalog intent Gyro + template kalimat bahasa Indonesia untuk pelatihan.

Setiap intent: (peran, daftar template). Template memakai slot:
  {kursus} {hari} {n} {lab} {kode} {fmt} {jenis_izin}
Generator (train_brain.py) mengisi slot, menambah kata pengisi ("tolong",
"dong", "gyro", ...), variasi ejaan/singkatan, dan salah ketik ringan.
"""

ALL = 'all'
P, A, L, D = 'praktikan', 'aslab', 'laboran', 'dosen'

INTENTS = {
    # ------------------------------------------------------------------ umum
    'sapa': (ALL, [
        'halo', 'hai', 'hai gyro', 'halo gyro', 'hei', 'hey gyro', 'pagi', 'selamat pagi', 'selamat siang',
        'selamat sore', 'selamat malam', 'assalamualaikum', 'permisi', 'yo gyro', 'p', 'halo bro', 'hai apa kabar',
        'halo halo', 'oi gyro', 'gyro kamu di sana', 'tes tes', 'tes suara', 'gyro bangun', 'oke gyro',
    ]),
    'terima_kasih': (ALL, [
        'makasih', 'terima kasih', 'makasih ya', 'thanks', 'thank you', 'tengkyu', 'makasih gyro', 'mantap makasih',
        'oke makasih', 'sip makasih banyak', 'terima kasih banyak', 'thx', 'makasi', 'kamu hebat makasih', 'nuhun',
    ]),
    'bantuan': (ALL, [
        'kamu bisa apa saja', 'apa yang bisa kamu lakukan', 'bantuan', 'tolong bantu aku', 'fitur apa saja',
        'aku harus ngomong apa', 'contoh perintah', 'cara pakai gyro', 'kamu bisa bantu apa', 'menu apa saja',
        'help', 'aku bingung', 'perintah apa yang tersedia', 'apa kemampuanmu', 'tunjukkan fitur',
    ]),
    'siapa_aku': (ALL, [
        'siapa aku', 'kamu kenal aku', 'aku siapa', 'kenali suaraku', 'tebak siapa aku', 'suara siapa ini',
        'kamu tahu aku siapa', 'cek suaraku', 'siapa yang sedang bicara', 'apakah kamu mengenal suaraku',
        'akun siapa ini', 'aku login sebagai siapa', 'peranku apa', 'aku ini role apa',
    ]),
    'tentang_gyro': (ALL, [
        'kamu siapa', 'siapa kamu', 'kamu itu apa', 'gyro itu apa', 'perkenalkan dirimu', 'kamu robot',
        'siapa yang membuatmu', 'kamu ai ya', 'nama kamu siapa', 'kenalan dong',
    ]),
    'waktu': (ALL, [
        'jam berapa sekarang', 'sekarang jam berapa', 'hari ini hari apa', 'tanggal berapa sekarang',
        'tanggal hari ini', 'sekarang tanggal berapa', 'hari apa ini', 'pukul berapa',
    ]),
    'buka_beranda': (ALL, [
        'buka beranda', 'ke beranda', 'kembali ke beranda', 'halaman utama', 'ke halaman awal', 'pulang ke home',
        'buka home', 'balik ke menu utama', 'tampilkan beranda', 'ke dashboard',
    ]),
    'buka_profil': (ALL, [
        'buka profil', 'profil saya', 'lihat profilku', 'ke halaman profil', 'ubah profil', 'edit profil',
        'ganti foto profil', 'data diri saya', 'akun saya', 'pengaturan akun',
    ]),
    'buka_notifikasi': (ALL, [
        'buka notifikasi', 'lihat notifikasi', 'tampilkan notifikasi', 'ke halaman notifikasi', 'buka pemberitahuan',
        'lihat pemberitahuan', 'notifikasi saya', 'buka lonceng',
    ]),
    'cek_notifikasi': (ALL, [
        'ada notifikasi baru', 'ada pemberitahuan baru', 'berapa notifikasi belum dibaca', 'ada pesan baru',
        'ada kabar baru', 'ada info baru', 'ada yang baru hari ini', 'ada update apa', 'cek notifikasi',
        'notifikasi yang belum dibaca berapa',
    ]),
    'tandai_dibaca': (ALL, [
        'tandai semua notifikasi dibaca', 'tandai semua sudah dibaca', 'bersihkan notifikasi', 'baca semua notifikasi',
        'tandai notifikasi sudah dibaca', 'hapus tanda belum dibaca', 'semua notifikasi sudah aku baca',
    ]),
    'ubah_sandi': (ALL, [
        'ubah kata sandi', 'ganti password', 'ganti kata sandi', 'ubah password', 'reset kata sandi saya',
        'aku mau ganti sandi', 'perbarui kata sandi',
    ]),
    'keluar_akun': (ALL, [
        'keluar dari akun', 'logout', 'log out', 'keluar aplikasi', 'keluar akun saya', 'sign out', 'aku mau keluar',
        'keluarkan aku dari akun',
    ]),
    'latih_suara': (ALL, [
        'latih suaraku', 'daftarkan suaraku', 'rekam suaraku', 'kenali suaraku lebih baik', 'pelajari suaraku',
        'aku mau daftar suara', 'setel ulang suaraku', 'latihan suara', 'kalibrasi suara', 'simpan suaraku',
    ]),
    'batal': (ALL, [
        'batal', 'batalkan', 'tidak jadi', 'gak jadi', 'stop', 'berhenti', 'diam', 'cukup', 'sudah', 'nanti saja',
        'lupakan', 'gajadi deh', 'cancel',
    ]),
    'ya': (ALL, [
        'ya', 'iya', 'yes', 'oke', 'ok', 'boleh', 'lanjut', 'lanjutkan', 'setuju', 'betul', 'benar', 'gas',
        'iya lanjutkan', 'ya kerjakan', 'siap', 'yap', 'oke lanjut', 'ya benar', 'silakan',
    ]),
    'tidak': (ALL, [
        'tidak', 'nggak', 'gak', 'enggak', 'jangan', 'no', 'bukan', 'tidak usah', 'jangan dulu', 'nggak usah',
        'ga usah', 'tidak mau',
    ]),
    'obrolan': (ALL, [
        'apa kabar', 'kamu lagi apa', 'kamu lucu', 'aku capek', 'aku bosan', 'ceritain lelucon', 'nyanyi dong',
        'kamu suka apa', 'kamu sudah makan', 'aku sedih', 'semangatin aku', 'motivasi dong', 'gyro keren',
        'kamu pintar', 'joget dong', 'lompat dong', 'kamu lagi senang', 'hibur aku',
    ]),
    'di_luar': (ALL, [
        'siapa presiden amerika', 'ibukota jepang apa', 'berapa hasil dua puluh lima kali empat',
        'pesan ojek ke kampus', 'beli pulsa sepuluh ribu', 'prediksi hujan besok', 'resep nasi goreng',
        'skor bola tadi malam', 'harga bitcoin sekarang', 'terjemahkan kalimat ini ke bahasa inggris',
        'buatkan puisi cinta', 'tulis program python kalkulator', 'jelaskan teori relativitas',
        'rekomendasi film bagus', 'cara masak rendang', 'berita politik terbaru', 'pesan tiket pesawat ke bali',
        'putar lagu kesukaanku', 'transfer uang ke temanku', 'cek ipk kumulatif', 'isi krs semester depan',
        'bayar ukt', 'cara daftar beasiswa', 'siapa penemu lampu', 'berapa jarak bumi ke bulan',
        'kenapa langit berwarna biru', 'carikan kos murah', 'order makanan', 'cuaca di jakarta',
        'suhu udara hari ini', 'jelaskan konsep oop', 'bikinkan skripsi', 'kerjakan soal matematika ini',
        'apa itu blockchain', 'siapa juara piala dunia', 'harga emas hari ini', 'nomor telepon rektor',
        'kirim pesan whatsapp ke dosen', 'buka youtube', 'main game yuk', 'ramalan zodiak hari ini',
        'cara install linux', 'debug kode javascript aku', 'jelaskan algoritma sorting', 'kapan lebaran',
        'apa arti kata serendipity', 'siapa artis paling terkenal', 'pinjam uang dong', 'cari jodoh',
    ]),
    'tips_belajar': (ALL, [
        'tips belajar', 'cara belajar efektif', 'saran belajar', 'tips praktikum', 'gimana biar nilai bagus',
        'tips mengerjakan tugas', 'cara fokus belajar', 'tips ujian', 'cara belajar flutter',
    ]),

    # ------------------------------------------------------------- praktikan
    'p_jadwal': (P, [
        'jadwal {hari}', 'jadwal praktikum {hari}', 'ada praktikum apa {hari}', '{hari} praktikum apa',
        'praktikum {hari} jam berapa', 'jadwalku {hari}', 'cek jadwal {hari}', 'jadwal minggu ini',
        'kapan praktikum {kursus}', 'jadwal {kursus}', 'jam berapa praktikum {kursus}', 'di lab mana praktikum {hari}',
        'aku ada kelas apa {hari}', 'tampilkan jadwal', 'jadwal saya', 'praktikum selanjutnya kapan',
        'praktikum berikutnya', 'ruangan praktikum {kursus} dimana',
    ]),
    'p_daftar_praktikum': (P, [
        'daftar praktikum', 'praktikum saya apa saja', 'buka menu praktikum', 'lihat semua praktikum',
        'aku ambil praktikum apa saja', 'mata praktikum yang aku ikuti', 'tab praktikum', 'list praktikum',
    ]),
    'p_buka_praktikum': (P, [
        'buka praktikum {kursus}', 'detail praktikum {kursus}', 'lihat praktikum {kursus}', 'masuk ke {kursus}',
        'buka kelas {kursus}', 'buka mata kuliah {kursus}', 'info praktikum {kursus}', 'pertemuan {kursus}',
        'buka pertemuan {n} {kursus}', 'detail pertemuan {n}',
    ]),
    'p_deadline': (P, [
        'deadline tugas', 'kapan deadline tugas {kursus}', 'tugas apa yang belum dikumpul', 'ada tugas apa',
        'tenggat tugas', 'batas pengumpulan tugas', 'tugasku apa saja', 'ada tugas yang belum selesai',
        'deadline terdekat', 'tugas {kursus} dikumpul kapan', 'pr apa saja', 'cek tugas',
    ]),
    'p_kumpul_tugas': (P, [
        'kumpulkan tugas', 'kumpul tugas {kursus}', 'upload tugas', 'unggah tugas pertemuan {n}',
        'aku mau kumpulkan tugas {kursus}', 'submit tugas', 'kirim tugas', 'edit tugas yang sudah dikumpul',
        'buka pengumpulan tugas', 'unggah laporan praktikum', 'kumpulkan tugas modul {n}',
    ]),
    'p_kuis': (P, [
        'kerjakan kuis', 'buka kuis {kursus}', 'mulai kuis pertemuan {n}', 'post test', 'pre test {kursus}',
        'aku mau kuis', 'kuis hari ini', 'ikut kuis', 'hasil kuis saya', 'nilai kuis aku berapa', 'buka post test',
    ]),
    'p_materi': (P, [
        'buka materi', 'materi {kursus}', 'materi modul {n}', 'unduh modul {n}', 'download materi {kursus}',
        'lihat modul pertemuan {n}', 'materi hari ini apa', 'baca modul', 'file materi {kursus}', 'modul praktikum',
    ]),
    'p_presensi': (P, [
        'absen', 'presensi', 'aku mau absen', 'presensi sekarang', 'absen praktikum', 'tandai kehadiran',
        'aku sudah di lab mau absen', 'isi presensi', 'hadir', 'absen dong', 'catat kehadiranku', 'mulai presensi',
        'absen pakai lokasi', 'absen tombol hadir', 'presensi {kursus}',
    ]),
    'p_scan_qr': (P, [
        'scan qr', 'pindai qr', 'buka kamera qr', 'scan kode qr presensi', 'absen pakai qr', 'scan barcode absen',
        'pindai kode presensi',
    ]),
    'p_rekap_hadir': (P, [
        'rekap kehadiran', 'berapa kali aku hadir', 'kehadiranku', 'riwayat absensi', 'berapa kali alpa',
        'jumlah izin saya', 'persentase kehadiran {kursus}', 'buka absensi', 'kehadiran {kursus}',
        'status presensi pertemuan {n}', 'apakah aku sudah absen', 'aku sudah tercatat hadir belum',
    ]),
    'p_izin': (P, [
        'ajukan izin', 'izin tidak hadir', 'aku sakit mau izin', 'izin pertemuan {n}', 'buat surat izin',
        'minta izin {jenis_izin}', 'izin praktikum {kursus}', 'aku tidak bisa datang', 'izin {hari}',
        'ajukan izin {jenis_izin} pertemuan {n} {kursus}',
    ]),
    'p_nilai': (P, [
        'nilai saya', 'berapa nilaiku', 'rata rata nilai', 'nilai {kursus}', 'lihat nilai', 'nilai praktikum',
        'skor saya', 'nilai modul {n}', 'buka nilai', 'nilai akhir {kursus}', 'nilai tertinggi saya', 'transkrip',
    ]),
    'p_sanggah': (P, [
        'sanggah nilai', 'ajukan sanggahan', 'nilaiku salah', 'protes nilai', 'banding nilai modul {n}',
        'nilai {kursus} tidak sesuai', 'komplain nilai', 'sanggahan nilai {kursus}',
    ]),
    'p_pilih_meja': (P, [
        'pilih meja', 'pilih komputer', 'cari meja kosong', 'aku mau duduk di meja {n}', 'pakai pc {n}',
        'ambil meja {n}', 'pindah meja', 'pilih pc', 'buka denah meja', 'aku duduk dimana', 'pilih tempat duduk',
    ]),
    'p_meja_saya': (P, [
        'meja saya', 'aku di meja berapa', 'meja yang aku pakai', 'pc ku nomor berapa', 'meja aktif',
        'akhiri pemakaian meja', 'lepas meja', 'selesai pakai komputer', 'detail mejaku',
    ]),
    'p_meja_kosong': (P, [
        'berapa meja kosong', 'masih ada meja kosong', 'meja yang tersedia', 'berapa pc yang kosong',
        'lab penuh tidak', 'sisa meja berapa', 'ada komputer kosong',
    ]),
    'p_lapor_rusak': (P, [
        'laporkan kerusakan', 'pc {n} rusak', 'komputer rusak', 'mouse rusak', 'keyboard tidak berfungsi',
        'lapor kerusakan meja {n}', 'monitor mati', 'internet mati', 'ac rusak', 'lapor pc error',
        'proyektor tidak menyala', 'buat laporan kerusakan',
    ]),
    'p_status_laporan': (P, [
        'status laporan saya', 'laporan kerusakanku sudah ditangani', 'riwayat laporan', 'laporanku bagaimana',
        'cek laporan kerusakan', 'perbaikan pc sudah selesai belum', 'laporan {kode}',
    ]),
    'p_pengumuman': (P, [
        'pengumuman', 'pengumuman terbaru', 'ada pengumuman apa', 'info dari asisten', 'buka pengumuman',
        'kabar terbaru dari aslab', 'pengumuman {kursus}', 'perubahan jadwal',
    ]),
    'p_nilai_asisten': (P, [
        'nilai asisten', 'beri penilaian asisten', 'rating asisten', 'evaluasi asisten {kursus}',
        'kasih bintang asisten', 'penilaian aslab',
    ]),
    'p_ujian': (P, [
        'ujian', 'jadwal ujian', 'kapan uts', 'kapan uas', 'buka ujian {kursus}', 'kerjakan uts', 'uas {kursus}',
        'ujian praktikum', 'ujian project', 'ujian pilihan ganda',
    ]),

    # ----------------------------------------------------------------- aslab
    'a_jadwal_mengajar': (A, [
        'jadwal mengajar', 'jadwal ngajar {hari}', 'aku mengajar kapan', 'jadwal mengajarku {hari}',
        'kapan aku ngajar', 'jadwal asisten', 'aku ngajar di lab mana {hari}', 'buka jadwal mengajar',
        'jadwal shift', 'shift aku {hari}',
    ]),
    'a_tukar_jadwal': (A, [
        'tukar jadwal', 'ajukan tukar jadwal', 'aku mau tukar jadwal mengajar', 'minta tukar shift',
        'ganti jadwal mengajar {hari}', 'tukar jadwal dengan asisten lain', 'minta digantikan mengajar',
    ]),
    'a_riwayat_tukar': (A, [
        'riwayat tukar jadwal', 'status tukar jadwal', 'permintaan tukar jadwal', 'ada yang minta tukar jadwal',
        'tukar jadwal yang menunggu', 'cek permintaan tukar shift',
    ]),
    'a_presensi_mengajar': (A, [
        'presensi mengajar', 'scan qr laboran', 'pindai qr laboran', 'absen asisten', 'check in mengajar',
        'aku sudah di lab mau absen mengajar', 'masukkan kode laboran', 'absen ngajar',
    ]),
    'a_persetujuan_izin': (A, [
        'persetujuan izin', 'izin praktikan', 'ada izin yang menunggu', 'setujui izin', 'cek izin praktikan',
        'berapa izin yang belum diproses', 'tolak izin', 'surat izin praktikan',
    ]),
    'a_buat_sesi': (A, [
        'buat sesi presensi', 'buka sesi absen {kursus}', 'mulai presensi pertemuan {n}', 'buka absensi kelas',
        'mulai sesi {kursus}', 'buat qr presensi', 'aktifkan presensi', 'buka presensi praktikan',
    ]),
    'a_sesi_aktif': (A, [
        'sesi aktif', 'lihat sesi presensi', 'siapa saja yang sudah hadir', 'berapa praktikan yang hadir',
        'monitor presensi', 'tampilkan qr presensi', 'kehadiran sesi ini',
    ]),
    'a_akhiri_sesi': (A, [
        'akhiri sesi', 'tutup presensi', 'selesaikan sesi presensi', 'tutup sesi absen', 'stop presensi',
        'akhiri absensi', 'presensi sudah selesai tutup',
    ]),
    'a_evaluasi_tugas': (A, [
        'nilai tugas', 'tugas yang belum dinilai', 'evaluasi tugas {kursus}', 'periksa tugas pertemuan {n}',
        'koreksi tugas praktikan', 'berapa tugas belum dinilai', 'buka penilaian tugas', 'pengumpulan tugas {kursus}',
        'beri nilai tugas modul {n}',
    ]),
    'a_hasil_kuis': (A, [
        'hasil kuis', 'nilai kuis praktikan', 'hasil post test {kursus}', 'rekap kuis pertemuan {n}',
        'lihat hasil pre test', 'skor kuis kelas',
    ]),
    'a_buat_pengumuman': (A, [
        'buat pengumuman', 'umumkan ke praktikan', 'kirim pengumuman', 'tulis pengumuman {kursus}',
        'umumkan perubahan jadwal', 'pengumuman baru', 'beri tahu praktikan',
    ]),
    'a_lapor_kendala': (A, [
        'lapor kendala', 'laporkan kerusakan lab', 'ada pc rusak di lab', 'lapor proyektor rusak',
        'laporkan masalah lab', 'kendala di lab {n}', 'lapor ke laboran',
    ]),
    'a_praktikum_saya': (A, [
        'praktikum saya', 'kelas yang aku ajar', 'buka praktikum {kursus}', 'detail praktikum {kursus}',
        'daftar kelas', 'buka kelas {kursus}', 'pertemuan {kursus}',
    ]),
    'a_tambah_materi': (A, [
        'tambah materi', 'upload modul {n}', 'tambah tugas {kursus}', 'buat tugas baru', 'unggah materi pertemuan {n}',
        'edit modul', 'tambah kuis', 'buat soal kuis', 'tambah pertemuan',
    ]),
    'a_sanggahan': (A, [
        'sanggahan nilai', 'ada sanggahan', 'cek sanggahan praktikan', 'banding nilai praktikan',
        'protes nilai dari praktikan', 'rekomendasi sanggahan',
    ]),
    'a_ujian': (A, [
        'buat ujian', 'buat uts {kursus}', 'buat uas', 'hasil ujian', 'nilai ujian project', 'ujian praktikum',
        'atur jadwal ujian', 'koreksi ujian',
    ]),

    # --------------------------------------------------------------- laboran
    'l_laporan_kerusakan': (L, [
        'laporan kerusakan', 'berapa laporan baru', 'ada laporan kerusakan', 'perbaikan apa saja', 'buka perbaikan',
        'laporan yang belum ditangani', 'daftar kerusakan', 'cek laporan masuk', 'tiket perbaikan',
    ]),
    'l_buka_laporan': (L, [
        'buka laporan {kode}', 'detail laporan {kode}', 'tangani laporan {kode}', 'laporan nomor {kode}',
        'update status laporan {kode}', 'selesaikan laporan {kode}',
    ]),
    'l_ruangan': (L, [
        'permintaan ruangan', 'peminjaman lab', 'ada yang mau pinjam lab', 'persetujuan ruangan',
        'jadwal pemakaian lab', 'booking ruangan', 'setujui peminjaman', 'buka menu ruangan',
    ]),
    'l_inventaris': (L, [
        'inventaris', 'buka inventaris {lab}', 'daftar perangkat', 'software terpasang di {lab}',
        'kesiapan software', 'stok perangkat', 'cek inventaris lab', 'jumlah perangkat',
    ]),
    'l_denah': (L, [
        'denah meja {lab}', 'buka denah {lab}', 'lihat meja di {lab}', 'peta meja', 'denah lab', 'monitor meja {lab}',
        'siapa yang pakai meja {n}',
    ]),
    'l_meja_rusak': (L, [
        'berapa meja rusak', 'pc yang rusak di {lab}', 'meja yang tidak siap', 'komputer rusak ada berapa',
        'kesiapan meja {lab}', 'status meja {lab}',
    ]),
    'l_presensi_asisten': (L, [
        'presensi asisten', 'buat kode presensi asisten', 'tampilkan qr asisten', 'kode akses asisten',
        'siapa asisten yang sudah hadir', 'kehadiran asisten hari ini', 'generate kode baru', 'rekap kedisiplinan',
    ]),
    'l_tambah_perangkat': (L, [
        'tambah perangkat', 'tambah pc baru', 'daftarkan komputer baru di {lab}', 'input perangkat',
        'tambah proyektor', 'tambah software', 'catat perangkat baru',
    ]),

    # ----------------------------------------------------------------- dosen
    'd_validasi': (D, [
        'validasi nilai', 'rekap yang perlu divalidasi', 'ada nilai yang menunggu validasi', 'buka validasi',
        'validasi {kursus}', 'setujui rekap nilai', 'minta revisi nilai', 'periksa rekap asisten',
    ]),
    'd_rekap_nilai': (D, [
        'rekap nilai', 'rekap nilai {kursus}', 'nilai akhir praktikan', 'lihat nilai mahasiswa', 'daftar nilai kelas',
        'rata rata kelas {kursus}', 'berapa yang lulus',
    ]),
    'd_laporan': (D, [
        'laporan', 'unduh laporan kehadiran {fmt}', 'download rekap nilai {fmt}', 'buat laporan {kursus}',
        'ekspor laporan', 'laporan kedisiplinan asisten', 'unduh {fmt}', 'buka menu laporan',
    ]),
    'd_riwayat_unduhan': (D, [
        'riwayat unduhan', 'laporan yang pernah diunduh', 'unduhan terakhir', 'download sebelumnya',
    ]),
    'd_peringatan': (D, [
        'peringatan', 'mahasiswa berisiko', 'siapa yang kehadirannya rendah', 'praktikan bermasalah',
        'nilai di bawah batas', 'daftar peringatan', 'mahasiswa yang perlu perhatian', 'buka peringatan',
    ]),
    'd_sanggahan': (D, [
        'sanggahan yang menunggu', 'ada sanggahan nilai', 'putuskan sanggahan', 'banding nilai mahasiswa',
        'sanggahan dari asisten',
    ]),
    'd_hubungi': (D, [
        'hubungi asisten', 'kirim arahan ke asisten', 'beri arahan', 'hubungi aslab tentang mahasiswa',
        'kirim pesan ke asisten', 'minta asisten menindaklanjuti',
    ]),
}

SLOTS = {
    'kursus': ['pemrograman mobile', 'pemob', 'mobile', 'basis data', 'basdat', 'desain interaksi', 'jaringan komputer',
               'jarkom', 'algoritma', 'pemrograman web', 'web', 'struktur data', 'kecerdasan buatan', 'sistem operasi',
               'flutter', 'kom c', 'kelas c'],
    'hari': ['hari ini', 'besok', 'lusa', 'senin', 'selasa', 'rabu', 'kamis', 'jumat', 'sabtu', 'minggu ini',
             'nanti', 'sekarang', 'minggu depan'],
    'n': ['1', '2', '3', '4', '5', '6', '7', '8', '10', '12', '14', '20', '25', '30', 'satu', 'dua', 'tiga', 'empat',
          'lima', 'enam', 'tujuh', 'delapan', 'sembilan', 'sepuluh'],
    'lab': ['lab jaringan 1', 'lab jaringan 2', 'lab jaringan 3', 'lab jaringan 4', 'lab 1', 'lab 2', 'lab satu',
            'jaringan 3', 'lab empat'],
    'kode': ['lk 0012', 'lk-0007', 'lk 3', 'nomor 15', 'lk 21', 'lk dua belas'],
    'fmt': ['pdf', 'excel', 'xlsx', 'format pdf', 'dalam excel'],
    'jenis_izin': ['sakit', 'keluarga', 'acara kampus', 'kepentingan keluarga', 'lomba'],
    'nama': ['budi', 'sari', 'rina', 'andi', 'dewi', 'budi santoso', 'nabila', 'rizky', 'fajar', 'putri'],
}

PREFIX = ['', '', '', 'gyro ', 'tolong ', 'gyro tolong ', 'coba ', 'aku mau ', 'saya mau ', 'bisa ', 'bantu ',
          'hei gyro ', 'tolong dong ', 'gyro bisa ', 'mohon ', 'boleh ']
SUFFIX = ['', '', '', ' dong', ' ya', ' gyro', ' sekarang', ' please', ' deh', ' nih', ' sih', ' ya gyro']

# ---------------------------------------------------------------------------
# Bahan kalimat PANJANG (dipakai generator untuk semua intent).
# Sengaja TIDAK memuat kata kunci fitur (izin, nilai, tugas, jadwal, absen,
# meja, laporan, ...) supaya model belajar bahwa kata-kata ini netral.
# ---------------------------------------------------------------------------
OPENERS = [
    'jadi gini gyro', 'eh gyro', 'hmm', 'anu', 'oke jadi', 'permisi gyro', 'maaf ganggu gyro', 'gyro aku mau nanya',
    'begini gyro', 'sebentar ya gyro', 'dengar ya gyro', 'oh iya gyro', 'ngomong ngomong', 'btw', 'gyro sayang',
    'halo gyro', 'pagi gyro', 'gyro gyro', 'eh iya', 'aduh gyro', 'gyro bisa bantu nggak', 'jadi tuh',
    'aku mau minta tolong', 'kebetulan kamu ada', 'nah gyro', 'yuk gyro', 'oke gyro dengerin', 'aku bingung nih gyro',
]
CONTEXT = [
    'tadi aku baru bangun', 'aku lagi di kampus nih', 'hp ku tadi sempat mati', 'aku lupa banget', 'temanku bilang begitu',
    'dari tadi aku cari nggak ketemu', 'aku agak bingung', 'maaf kalau ribet', 'aku lagi buru buru', 'aku lagi di jalan',
    'mumpung aku ingat', 'aku penasaran banget', 'aku belum sempat cek', 'sudah dari kemarin kepikiran', 'aku baru pulang',
    'kebetulan aku lagi santai', 'aku takut kelewatan', 'biar aku tenang', 'aku nggak mau salah', 'aku mau memastikan saja',
    'aku agak panik nih', 'aku lagi di kos', 'aku lagi makan siang', 'aku baru selesai rapat', 'sinyal di sini jelek',
    'aku lupa caranya', 'aku masih baru di aplikasi ini', 'barusan ada yang tanya', 'aku sudah coba sendiri tapi bingung',
]
FRAMES = [
    '{x}', '{x}', '{x}', 'aku pengen tahu {x}', 'bisa tolong {x}', 'kamu bisa {x} nggak', 'kira kira {x}',
    'tolong cekin {x}', 'boleh minta tolong {x}', 'aku butuh {x}', 'tolong bantu {x}', 'bantu aku {x} dong',
    'gimana caranya {x}', 'aku mau {x}', 'coba {x}', 'please {x}', 'kalau bisa {x}', 'aku perlu {x} sekarang',
]
TAILS = [
    '', '', '', 'soalnya aku lupa', 'biar aku bisa atur waktu', 'makasih ya', 'cepetan ya', 'kalau bisa sekarang',
    'sebelum aku lupa', 'ya gyro', 'tolong ya', 'aku tunggu', 'biar nggak bingung', 'terima kasih sebelumnya',
    'soalnya penting', 'karena aku buru buru', 'biar aku tenang', 'secepatnya ya',
]
# Intent "pengisi" yang biasanya pendek; dalam kalimat panjang tidak boleh
# mengalahkan perintah utama.
FILLER_INTENTS = {'sapa', 'terima_kasih', 'obrolan', 'ya', 'tidak', 'batal', 'di_luar'}

# Penghubung untuk memecah kalimat panjang (dipakai juga di Dart).
SEQ_CONNECTORS = ['habis itu', 'abis itu', 'setelah itu', 'sesudah itu', 'terus', 'trus', 'lalu', 'kemudian',
                  'sekalian', 'dan juga', 'lanjut']
# Hanya anak kalimat ALASAN yang dibuang; "tapi/padahal" sering justru berisi maksud utama.
SUB_CONNECTORS = ['soalnya', 'karena', 'karna', 'sebab', 'biar', 'supaya', 'agar', 'takutnya']

# Label manusiawi + contoh untuk klarifikasi ("Maksudmu A atau B?")
DISPLAY = {
    'sapa': ('Menyapa', 'Halo Gyro'), 'terima_kasih': ('Terima kasih', 'Makasih'),
    'bantuan': ('Bantuan', 'Kamu bisa apa saja?'), 'siapa_aku': ('Siapa aku', 'Siapa aku?'),
    'tentang_gyro': ('Tentang Gyro', 'Kamu siapa?'), 'di_luar': ('Di luar kemampuan', 'Siapa presiden Amerika?'), 'waktu': ('Waktu', 'Jam berapa sekarang?'),
    'buka_beranda': ('Buka Beranda', 'Buka beranda'), 'buka_profil': ('Buka Profil', 'Buka profil'),
    'buka_notifikasi': ('Buka Notifikasi', 'Buka notifikasi'), 'cek_notifikasi': ('Cek notifikasi', 'Ada notifikasi baru?'),
    'tandai_dibaca': ('Tandai notifikasi dibaca', 'Tandai semua dibaca'), 'ubah_sandi': ('Ubah kata sandi', 'Ganti kata sandi'),
    'keluar_akun': ('Keluar akun', 'Keluar dari akun'), 'latih_suara': ('Latih suara', 'Latih suaraku'),
    'batal': ('Batal', 'Batal'), 'ya': ('Ya', 'Ya'), 'tidak': ('Tidak', 'Tidak'), 'obrolan': ('Ngobrol', 'Apa kabar?'),
    'tips_belajar': ('Tips belajar', 'Tips belajar'),
    'p_jadwal': ('Jadwal praktikum', 'Jadwal hari ini'), 'p_daftar_praktikum': ('Daftar praktikum', 'Praktikum saya'),
    'p_buka_praktikum': ('Buka praktikum', 'Buka praktikum Pemrograman Mobile'), 'p_deadline': ('Deadline tugas', 'Deadline tugas'),
    'p_kumpul_tugas': ('Kumpulkan tugas', 'Kumpulkan tugas'), 'p_kuis': ('Kuis', 'Kerjakan kuis'),
    'p_materi': ('Materi/modul', 'Buka materi'), 'p_presensi': ('Presensi', 'Aku mau absen'),
    'p_scan_qr': ('Pindai QR', 'Scan QR'), 'p_rekap_hadir': ('Rekap kehadiran', 'Rekap kehadiranku'),
    'p_izin': ('Ajukan izin', 'Ajukan izin'), 'p_nilai': ('Nilai', 'Nilai saya'), 'p_sanggah': ('Sanggah nilai', 'Sanggah nilai'),
    'p_pilih_meja': ('Pilih meja', 'Pilih meja'), 'p_meja_saya': ('Meja saya', 'Meja saya'),
    'p_meja_kosong': ('Meja kosong', 'Berapa meja kosong?'), 'p_lapor_rusak': ('Lapor kerusakan', 'Laporkan kerusakan'),
    'p_status_laporan': ('Status laporan', 'Status laporan saya'), 'p_pengumuman': ('Pengumuman', 'Pengumuman terbaru'),
    'p_nilai_asisten': ('Nilai asisten', 'Nilai asisten'), 'p_ujian': ('Ujian', 'Jadwal ujian'),
    'a_jadwal_mengajar': ('Jadwal mengajar', 'Jadwal mengajar hari ini'), 'a_tukar_jadwal': ('Tukar jadwal', 'Tukar jadwal'),
    'a_riwayat_tukar': ('Riwayat tukar jadwal', 'Permintaan tukar jadwal'), 'a_presensi_mengajar': ('Presensi mengajar', 'Presensi mengajar'),
    'a_persetujuan_izin': ('Persetujuan izin', 'Izin yang menunggu'), 'a_buat_sesi': ('Buat sesi presensi', 'Buka sesi presensi'),
    'a_sesi_aktif': ('Sesi aktif', 'Lihat sesi aktif'), 'a_akhiri_sesi': ('Akhiri sesi', 'Tutup sesi presensi'),
    'a_evaluasi_tugas': ('Nilai tugas', 'Tugas yang belum dinilai'), 'a_hasil_kuis': ('Hasil kuis', 'Hasil kuis'),
    'a_buat_pengumuman': ('Buat pengumuman', 'Buat pengumuman'), 'a_lapor_kendala': ('Lapor kendala', 'Lapor kendala lab'),
    'a_praktikum_saya': ('Praktikum saya', 'Praktikum saya'), 'a_tambah_materi': ('Tambah materi', 'Tambah materi'),
    'a_sanggahan': ('Sanggahan nilai', 'Sanggahan nilai'), 'a_ujian': ('Ujian', 'Buat UTS'),
    'l_laporan_kerusakan': ('Laporan kerusakan', 'Laporan kerusakan baru'), 'l_buka_laporan': ('Buka laporan', 'Buka laporan LK 0012'),
    'l_ruangan': ('Permintaan ruangan', 'Permintaan ruangan'), 'l_inventaris': ('Inventaris', 'Inventaris lab'),
    'l_denah': ('Denah meja', 'Denah meja'), 'l_meja_rusak': ('Meja rusak', 'Berapa meja rusak?'),
    'l_presensi_asisten': ('Presensi asisten', 'Presensi asisten'), 'l_tambah_perangkat': ('Tambah perangkat', 'Tambah perangkat'),
    'd_validasi': ('Validasi nilai', 'Rekap yang perlu divalidasi'), 'd_rekap_nilai': ('Rekap nilai', 'Rekap nilai'),
    'd_laporan': ('Laporan', 'Unduh laporan'), 'd_riwayat_unduhan': ('Riwayat unduhan', 'Riwayat unduhan'),
    'd_peringatan': ('Mahasiswa berisiko', 'Mahasiswa berisiko'), 'd_sanggahan': ('Sanggahan menunggu', 'Sanggahan yang menunggu'),
    'd_hubungi': ('Hubungi asisten', 'Kirim arahan ke asisten'),
}

# Tambahan template parafrase umum (BUKAN salinan set uji)
EXTRA = {
    'p_rekap_hadir': ['sudah berapa kali aku masuk praktikum {kursus}', 'jumlah kehadiran aku sejauh ini',
                      'aku pernah bolos berapa kali', 'catatan kehadiranku di {kursus}', 'sejauh ini aku hadir berapa pertemuan',
                      'berapa persen kehadiranku', 'apakah aku pernah tercatat alpa'],
    'p_sanggah': ['nilaiku tidak adil', 'aku keberatan dengan nilai modul {n}', 'aku mau mengajukan keberatan nilai',
                  'tolong tinjau ulang nilai tugasku', 'penilaian {kursus} kurang sesuai menurutku', 'minta koreksi ulang nilai'],
    'p_status_laporan': ['laporan kerusakan yang aku kirim sudah diproses belum', 'perbaikan yang aku laporkan sudah sampai mana',
                         'sudah ditangani belum kerusakan yang aku laporkan', 'progres laporan kerusakan saya',
                         'apakah laporanku sudah selesai diperbaiki'],
    'l_tambah_perangkat': ['daftarkan perangkat baru ke inventaris', 'ada komputer baru mau dimasukkan ke data lab',
                           'catat pc yang baru datang', 'input komputer baru {lab}', 'masukkan perangkat baru ke {lab}'],
    'p_jadwal': ['aku ada praktikum nggak {hari}', 'apakah {hari} ada kelas praktikum', 'praktikum {hari} di ruangan mana',
                 'jam berapa aku harus ke lab {hari}', 'mulai jam berapa praktikum {kursus}'],
    'p_izin': ['aku nggak bisa ikut praktikum {hari} mau minta izin', 'tolong bantu ajukan izin karena {jenis_izin}',
               'aku berhalangan hadir pertemuan {n}', 'buatkan permohonan izin praktikum'],
    'p_deadline': ['tugas yang belum aku kumpulkan apa saja', 'kapan batas terakhir tugas {kursus}', 'masih ada tugas yang tertunda nggak'],
    'p_nilai': ['nilai praktikum aku sudah keluar belum', 'berapa skor tugas modul {n} aku', 'hasil penilaian {kursus} aku'],
    'p_lapor_rusak': ['komputer di meja {n} bermasalah', 'perangkat di lab error', 'pc nya mati total', 'layar monitor berkedip'],
    'a_evaluasi_tugas': ['pengumpulan yang belum aku periksa', 'tugas mana yang belum dikoreksi', 'koreksi pengumpulan pertemuan {n}'],
    'l_inventaris': ['berapa jumlah komputer di {lab}', 'cek kelengkapan software {lab}', 'data perangkat {lab}'],
}

# Parafrase tambahan (putaran 2): variasi cara orang meminta hal yang sama.
EXTRA2 = {
    'p_pilih_meja': ['carikan aku tempat duduk', 'aku mau dapat komputer', 'bantu aku dapat pc', 'aku butuh pc buat praktikum',
                     'pesan meja {n} buat aku', 'aku mau duduk di dekat jendela', 'kasih aku komputer yang bagus'],
    'p_meja_kosong': ['lab penuh nggak', 'masih ada kursi', 'meja yang belum terisi berapa', 'ketersediaan komputer di lab'],
    'p_meja_saya': ['aku pakai pc yang mana', 'meja yang sedang aku tempati', 'selesai pakai meja', 'kosongkan meja aku'],
    'a_riwayat_tukar': ['ada yang mengajukan tukar ke aku', 'siapa yang minta tukar jadwal denganku',
                        'permintaan tukar dari asisten lain', 'tukar shift yang masuk', 'pengajuan tukar jadwal buat aku',
                        'status pengajuan tukar jadwalku'],
    'a_tukar_jadwal': ['aku butuh pengganti mengajar', 'minta asisten lain gantikan aku', 'aku berhalangan mengajar {hari}',
                       'pindahkan jadwal mengajarku'],
    'd_validasi': ['rekap yang menunggu persetujuan saya', 'rekap nilai yang belum saya setujui', 'setujui nilai {kursus}',
                   'periksa dan sahkan rekap nilai', 'nilai yang perlu disahkan', 'persetujuan rekap nilai'],
    'd_rekap_nilai': ['nilai seluruh mahasiswa {kursus}', 'daftar nilai akhir kelas', 'statistik nilai praktikum',
                      'lihat hasil akhir praktikan'],
    'd_laporan': ['ekspor rekap {fmt}', 'cetak laporan kehadiran', 'laporan kedisiplinan asisten {fmt}', 'buatkan dokumen laporan'],
    'd_peringatan': ['mahasiswa yang hampir gagal', 'siapa yang sering absen', 'praktikan dengan nilai rendah',
                     'mahasiswa yang perlu dipantau'],
    'a_persetujuan_izin': ['surat izin yang belum aku proses', 'pengajuan izin praktikan', 'izin sakit yang masuk',
                           'setujui permohonan izin'],
    'a_buat_sesi': ['aktifkan absensi kelas {kursus}', 'mulai absen pertemuan {n}', 'buka presensi buat praktikan',
                    'tampilkan qr presensi kelas'],
    'a_akhiri_sesi': ['sesi presensi sudah cukup', 'hentikan presensi', 'presensi ditutup saja', 'selesai absen tutup sesinya'],
    'a_sesi_aktif': ['yang sudah absen siapa saja', 'pantau kehadiran sesi ini', 'jumlah yang hadir sekarang'],
    'a_evaluasi_tugas': ['tugas praktikan yang belum ada nilainya', 'mulai menilai tugas', 'periksa pengumpulan {kursus}'],
    'a_lapor_kendala': ['ada perangkat rusak di lab', 'laporkan ac bocor', 'internet lab mati lapor ke laboran'],
    'a_presensi_mengajar': ['absen asisten pakai qr', 'catat kehadiranku sebagai asisten', 'scan kode laboran'],
    'l_laporan_kerusakan': ['kerusakan yang masuk hari ini', 'laporan perbaikan terbaru', 'ada keluhan perangkat baru'],
    'l_ruangan': ['pengajuan pinjam lab', 'siapa yang mau pakai ruangan', 'permohonan pemakaian lab'],
    'l_presensi_asisten': ['tampilkan kode absen asisten', 'asisten yang belum absen', 'buat qr untuk asisten'],
    'l_denah': ['posisi meja terisi', 'meja mana yang dipakai', 'peta komputer {lab}'],
    'l_meja_rusak': ['komputer rusak di {lab}', 'jumlah pc bermasalah', 'meja tidak bisa dipakai'],
    'p_kuis': ['ngerjain pretest', 'mulai kuisnya', 'aku siap ujian kecil', 'tes awal praktikum'],
    'p_materi': ['pelajari lagi modul {n}', 'isi materi pertemuan {n}', 'buka file pdf modul'],
    'p_kumpul_tugas': ['submit file tugas', 'setor tugas', 'kirim laporan praktikum ke asisten'],
    'p_presensi': ['catat aku hadir', 'gimana caranya presensi', 'isi daftar hadir'],
    'p_pengumuman': ['info terbaru dari asisten', 'kabar praktikum minggu depan', 'berita dari lab'],
    'p_ujian': ['uts praktikum kapan', 'bentuk ujian akhir', 'ujian dibuka kapan'],
    'sapa': ['halo gyro apa kabar', 'hai gyro gimana kabarmu hari ini', 'selamat pagi gyro apa kabar', 'apa kabar gyro'],
    'siapa_aku': ['ini siapa yang lagi ngomong', 'kamu kenal suara ini', 'tebak suara siapa'],
    'latih_suara': ['ajari kamu mengenali suaraku', 'aku mau kamu hafal suaraku', 'rekam ulang suaraku'],
}

# Kelompok sinonim: saat augmentasi, kata/frasa diganti acak dengan anggotanya
# supaya model mengenal banyak cara mengucapkan hal yang sama.
SYNONYMS = [
    ['umumkan', 'kabari', 'beri tahu', 'informasikan', 'sampaikan ke', 'umumin', 'kasih tahu'],
    ['tampilkan', 'lihatkan', 'tunjukkan', 'perlihatkan', 'kasih lihat', 'munculkan', 'cek'],
    ['buka', 'bukakan', 'bukain', 'masuk ke', 'arahkan ke', 'pergi ke'],
    ['kumpulkan', 'setor', 'submit', 'unggah', 'kirim', 'upload', 'kumpulin'],
    ['praktikan', 'mahasiswa', 'anak anak', 'peserta praktikum', 'siswa'],
    ['rusak', 'error', 'bermasalah', 'mati', 'tidak berfungsi', 'nggak jalan', 'eror'],
    ['diundur', 'diliburkan', 'dibatalkan', 'ditiadakan', 'dipindah'],
    ['berisiko', 'bermasalah', 'terancam tidak lulus', 'berpotensi gagal', 'hampir gagal', 'perlu perhatian'],
    ['komputer', 'pc', 'meja', 'kursi', 'tempat duduk'],
    ['nilai', 'skor', 'hasil penilaian'],
    ['jadwal', 'jam praktikum', 'waktu praktikum'],
    ['tugas', 'pr', 'assignment'],
    ['izin', 'permisi tidak hadir', 'cuti'],
    ['setujui', 'terima', 'acc', 'approve'],
    ['berapa', 'ada berapa', 'jumlah'],
    ['sekarang', 'saat ini', 'hari ini'],
    ['aku', 'saya', 'gue'],
    ['tolong', 'mohon', 'minta tolong', 'please'],
    ['asisten', 'aslab', 'asisten lab', 'kakak asisten'],
    ['laboran', 'petugas lab', 'admin lab'],
    ['presensi', 'absen', 'absensi', 'daftar hadir', 'kehadiran'],
    ['modul', 'materi', 'bahan ajar'],
    ['kuis', 'post test', 'pretest', 'tes'],
    ['ujian', 'uts', 'uas', 'tes akhir'],
]


# ---------------------------------------------------------------------------
# Aksi tulis (Gyro mengubah data) — dilatih supaya perintah eksekusi dikenali.
EXTRA3 = {
    'l_buka_laporan': ['tandai {kode} selesai', 'tandai laporan {kode} sudah selesai', '{kode} sedang dikerjakan',
                       '{kode} sudah beres', 'ubah status {kode} jadi ditangani', 'laporan {kode} lagi diproses',
                       'set status laporan {kode} selesai', '{kode} sudah diperbaiki', 'update laporan {kode} jadi selesai',
                       'status {kode} ganti ke ditangani', 'laporan {kode} tolong tandai sedang ditangani',
                       'kerusakan {kode} sudah aku perbaiki', '{kode} sedang ditangani ya', '{kode} lagi dikerjakan teknisi'],
    'd_validasi': ['sahkan nilai akhir {kursus}', 'kunci nilai {kursus}', 'kunci nilai praktikum {kursus} sekarang',
                   'finalkan nilai {kursus}', 'validasikan nilai {kursus}', 'validasi nilai akhir {kursus}',
                   'nilai {kursus} sudah oke tolong divalidasi', 'sahkan rekap nilai {kursus}',
                   'kirim nilai {kursus} ke portal akademik', 'tolong kunci dan sahkan nilai {kursus}',
                   'sahkan nilai praktikum {kursus}', 'nilai akhir {kursus} dikunci saja'],
    'p_pilih_meja': ['pakai meja {n}', 'booking meja {n}', 'aku duduk di meja {n}', 'ambil meja nomor {n}',
                     'tempati meja {n}', 'aku mau pakai pc {n}', 'pesankan meja {n} di {lab}'],
    'p_meja_saya': ['akhiri pemakaian meja', 'lepas meja saya', 'aku sudah selesai pakai meja', 'sudahi pemakaian pc aku',
                    'kosongkan meja yang aku pakai', 'berhenti pakai meja'],
    'a_persetujuan_izin': ['setujui izin {nama}', 'tolak izin {nama}', 'acc izin {nama}', 'izin {nama} disetujui saja',
                           'terima pengajuan izin {nama}', 'tolak pengajuan izinnya {nama}',
                           'setujui semua izin yang menunggu', 'acc semua izin', 'izinkan {nama} tidak hadir',
                           'izin {nama} tolong ditolak'],
    'l_presensi_asisten': ['buat kode akses baru', 'ganti kode presensi asisten', 'bikin kode akses presensi yang baru',
                           'perbarui kode akses asisten', 'reset kode presensi asisten', 'generate kode akses baru'],
    'a_buat_pengumuman': ['umumkan kalau praktikum {hari} libur', 'kabari praktikan praktikum {hari} diundur',
                          'umumkan praktikum {kursus} pindah ke {lab}', 'bikin pengumuman praktikum {hari} ditiadakan',
                          'informasikan ke praktikan kalau jadwal {kursus} berubah'],
    'a_lapor_kendala': ['proyektor di {lab} mati', 'ac di {lab} bocor', 'internet di {lab} putus tolong laporkan',
                        'laporkan ke laboran pc di {lab} rusak'],
    'p_lapor_rusak': ['layar pc {n} kedip kedip', 'keyboard meja {n} tidak berfungsi', 'komputer di meja {n} mati total',
                      'internet di meja {n} putus'],
}


# ---------------------------------------------------------------------------
# Putaran latih 4 (7 Des 2026): bahasa Inggris campur, pasangan yang sering
# tertukar, dan perintah umum. Ditulis baru — BUKAN salinan set uji.
EXTRA4 = {
    # Bahasa Inggris / campur
    'p_nilai': ['my grade', 'see grades', 'my score {kursus}', 'grade for module {n}', 'what is my grade'],
    'p_rekap_hadir': ['attendance record', 'my attendance {kursus}', 'how many times i was absent',
                      'attendance percentage', 'show attendance'],
    'p_jadwal': ['class schedule', 'schedule {hari}', 'my timetable', 'when is my lab class', 'lab schedule'],
    'p_deadline': ['assignment deadline', 'homework due date', 'when is the assignment due', 'pending assignments'],
    'p_kumpul_tugas': ['submit assignment', 'upload my homework', 'turn in assignment {kursus}'],
    'p_presensi': ['mark my attendance', 'i am present', 'take attendance for me', 'record attendance'],
    'p_scan_qr': ['scan the qr code', 'open qr scanner'],
    'p_materi': ['course material', 'lecture notes {kursus}', 'module file', 'learning material'],
    'p_kuis': ['take the quiz', 'quiz {kursus}', 'start pretest', 'is there a quiz', 'kuis {hari} ada tidak',
               'hari ini ada kuis tidak', 'ada kuis {kursus} {hari}', 'jadwal kuis', 'kuisnya kapan'],
    'p_ujian': ['exam schedule', 'midterm exam', 'final exam {kursus}', 'when is the exam'],
    'p_izin': ['request leave', 'sick leave', 'i cannot attend {hari}', 'ask permission to skip class'],
    'p_sanggah': ['appeal my grade', 'grade appeal module {n}', 'my grade is wrong'],
    'p_pilih_meja': ['choose a seat', 'book a desk', 'pick pc {n}'],
    'p_meja_kosong': ['empty seats', 'any free pc', 'available desks in the lab'],
    'p_meja_saya': ['my seat', 'which desk am i using'],
    'p_lapor_rusak': ['report broken pc', 'my computer is broken', 'monitor not working'],
    'p_pengumuman': ['latest announcement', 'news from assistant', 'any announcements'],
    'p_status_laporan': ['status of my report', 'my damage report status'],
    'a_buat_sesi': ['open attendance', 'begin attendance for {kursus}', 'create attendance session', 'start presensi'],
    'a_akhiri_sesi': ['close attendance', 'end the session', 'stop attendance now'],
    'a_sesi_aktif': ['who is present', 'attendance so far', 'show the qr code'],
    'a_evaluasi_tugas': ['grade assignments', 'ungraded submissions', 'review submissions {kursus}'],
    'a_persetujuan_izin': ['pending leave requests', 'approve leave', 'reject leave request'],
    'a_buat_pengumuman': ['post announcement', 'make an announcement', 'announce to students'],
    'a_jadwal_mengajar': ['my teaching schedule', 'when do i teach'],
    'a_tukar_jadwal': ['swap shift', 'change my teaching shift'],
    'a_hasil_kuis': ['quiz results', 'quiz scores of students'],
    'l_laporan_kerusakan': ['damage reports', 'repair tickets', 'new broken device reports',
                            'laporan rusak yang masuk', 'laporan barang rusak', 'ada lapor rusak baru',
                            'laporan rusak dari praktikan', 'laporan rusak hari ini'],
    'l_meja_rusak': ['broken desks', 'how many broken pc'],
    'l_inventaris': ['device inventory', 'installed software list'],
    'l_ruangan': ['room requests', 'lab booking requests'],
    'l_presensi_asisten': ['assistant attendance', 'generate access code'],
    'd_validasi': ['approve final grades', 'validate grades {kursus}', 'grades waiting for approval'],
    'd_rekap_nilai': ['grade recap', 'class grades {kursus}', 'all student grades'],
    'd_laporan': ['download the report', 'export attendance report {fmt}', 'generate report'],
    'd_peringatan': ['students at risk', 'failing students', 'low attendance students'],
    'd_hubungi': ['message the assistant', 'send instruction to assistant',
                  'suruh asisten menegur {nama}', 'minta aslab tegur praktikan yang telat',
                  'perintahkan asisten memanggil {nama}', 'instruksikan asisten untuk menindak praktikan',
                  'tolong asisten ingatkan {nama} soal kehadiran', 'arahkan asisten supaya membina {nama}',
                  'suruh aslab kasih peringatan ke {nama}'],
    'buka_beranda': ['go home', 'back to home', 'main page'],
    'buka_profil': ['open my profile', 'profile settings'],
    'keluar_akun': ['sign out', 'log out please', 'log me out'],
    'ubah_sandi': ['change my password', 'reset password'],
    'cek_notifikasi': ['any new notifications', 'unread notifications'],
    'waktu': ['what time is it', 'what day is today', 'current date'],
    'sapa': ['hello', 'hi there', 'good morning gyro'],
    'terima_kasih': ['thanks a lot', 'thank you gyro'],
    'bantuan': ['what can you do', 'show me the commands'],
}


# ---------------------------------------------------------------------------
# Putaran latih 5 (7 Des 2026): pasangan yang masih tertukar di uji aplikasi.
# Ditulis baru dengan ungkapan berbeda — BUKAN salinan set uji.
EXTRA5 = {
    # Dosen meminta asisten bertindak terhadap mahasiswa (bukan sanggahan)
    'd_hubungi': ['minta asisten membimbing {nama}', 'tolong asisten dampingi mahasiswa yang tertinggal',
                  'suruh asisten bina praktikan yang nilainya rendah', 'arahkan aslab untuk membantu {nama}',
                  'minta aslab memberi bimbingan tambahan', 'asisten tolong pantau {nama} lebih ketat',
                  'minta asisten kasih tugas tambahan ke {nama}', 'tugaskan asisten untuk menegur yang sering bolos',
                  'kirim instruksi ke aslab soal mahasiswa yang bermasalah',
                  'minta asisten hubungi praktikan yang nilainya kurang'],
    # Batas waktu tugas/laporan (bukan ujian)
    'p_deadline': ['batas waktu laporan modul {n}', 'tenggat laporan praktikum {kursus}',
                   'kapan terakhir kumpul laporan', 'laporan praktikum dikumpul paling lambat kapan',
                   'batas akhir pengumpulan tugas {kursus}', 'tanggal terakhir upload laporan'],
    # Jadwal ujian (bukan jadwal praktikum biasa)
    'p_ujian': ['jadwal uas {kursus}', 'jadwal uts praktikum', 'uts dilaksanakan kapan', 'uas {kursus} hari apa',
                'tanggal ujian akhir praktikum', 'kapan ujian praktikum dimulai', 'ujian tengah semester praktikum kapan'],
    # Status laporan kerusakan yang sudah dikirim (bukan membuat laporan baru)
    'p_status_laporan': ['laporan kerusakan aku sudah sampai mana', 'kabar laporan pc rusak yang aku kirim',
                         'progres perbaikan yang aku laporkan', 'laporan rusak aku sudah diperbaiki belum',
                         'tiket kerusakan aku statusnya apa', 'laporan meja rusak kemarin gimana'],
    'p_lapor_rusak': ['aku mau melaporkan pc rusak', 'tolong laporkan komputer aku error',
                      'laporkan meja {n} rusak sekarang'],
    # Di luar kemampuan: agenda/rapat/janji temu di luar praktikum
    'di_luar': ['jadwalkan pertemuan dengan kaprodi', 'atur meeting tim', 'buat janji temu dengan dekan',
                'ingatkan aku rapat jam tiga', 'pasang alarm jam enam', 'set pengingat besok pagi',
                'booking ruang rapat fakultas', 'undang semua dosen rapat', 'tulis notulen rapat',
                'cari jadwal seminar nasional', 'daftar wisuda', 'urus surat aktif kuliah'],
}

# Penyeimbang regresi kecil putaran 5 (digabung ke EXTRA5, kunci boleh sama)
EXTRA5B = {
    'p_deadline': ['apa saja yang harus aku kumpulkan', 'tugas yang wajib dikumpul pekan ini',
                   'yang belum aku setor apa saja biar nilai aman'],
    'p_meja_saya': ['aku lupa nomor mejaku', 'ingatkan aku pakai meja yang mana', 'tadi aku duduk di pc berapa'],
    'a_ujian': ['susun soal ujian {kursus}', 'buat soal uts pilihan ganda', 'siapkan ujian akhir praktikum',
                'bikin ujian project {kursus}'],
}
for _k, _v in EXTRA5B.items():
    EXTRA5[_k] = EXTRA5.get(_k, []) + _v


# ---------------------------------------------------------------------------
# Putaran latih 6 (7 Des 2026): sisa kelemahan uji buta ketiga. Ungkapan baru,
# BUKAN salinan set uji. Digabung ke daftar template tiap intent.
EXTRA6 = {
    'p_izin': ['aku flu tidak bisa ikut praktikum', 'lagi pusing tidak bisa datang ke lab', 'aku dirawat di rumah sakit',
               'aku opname minggu ini', 'sakit perut tidak bisa hadir {hari}', 'aku tidak bisa masuk lab {hari}',
               'badanku tidak enak mau izin', 'aku kena tipes', 'aku demam tinggi', 'ada urusan keluarga tidak bisa hadir'],
    'p_meja_kosong': ['komputer yang tidak terpakai ada', 'masih ada pc kosong di {lab}', 'pc kosong berapa',
                      'kursi kosong masih ada', 'ada komputer kosong tidak'],
    'p_deadline': ['laporan praktikum yang belum aku kumpulkan', 'laporan modul {n} belum aku kirim',
                   'masih ada tugas yang belum aku setor', 'laporan yang harus segera dikumpulkan'],
    'obrolan': ['aku lagi sedih', 'hari ini aku galau', 'lagi bad mood', 'aku stres banget', 'aku kesepian',
                'hari ini capek sekali', 'aku lagi senang', 'temani aku ngobrol'],
    'di_luar': ['cuaca hari ini bagaimana', 'prakiraan cuaca besok', 'hari ini panas tidak', 'bakal hujan tidak nanti sore',
                'bikin proposal kegiatan', 'susun laporan pertanggungjawaban', 'buatkan surat lamaran kerja',
                'hitung pajak penghasilan', 'buatkan cv aku', 'bikin presentasi powerpoint', 'tulis esai beasiswa',
                'buat desain poster'],
}
# Penyeimbang regresi putaran 6
EXTRA6.setdefault('p_presensi', []).extend([
    'bantu aku presensi', 'tolong absenkan aku', 'presensi sudah dibuka aku mau absen',
    'aku sudah di lab tolong catat kehadiranku', 'asisten buka absen aku mau hadir sekarang',
    'tolong isi presensi aku sekarang'])
EXTRA6.setdefault('p_kumpul_tugas', []).extend([
    'kirim laporan modul {n} sekarang', 'aku mau mengumpulkan laporan pertemuan {n}',
    'setorkan laporan praktikum {kursus}', 'upload laporan yang sudah jadi'])
for _k, _v in EXTRA6.items():
    EXTRA5[_k] = EXTRA5.get(_k, []) + _v


# ---------------------------------------------------------------------------
# Perintah spesifik yang menyebut JUDUL (tugas/materi/kuis/modul/laporan) atau
# nama mahasiswa. Judul sengaja dipakai di banyak intent supaya kata judul
# tidak memengaruhi intent: yang menentukan tetap kata kerjanya. Pencocokan
# judulnya sendiri dikerjakan lib/features/gyro/brain/gyro_match.dart.
SLOTS['judul'] = [
    'implementasi state management', 'state manajemen', 'state management', 'regresi linear',
    'widget dan layout', 'navigasi dan routing', 'decision tree', 'normalisasi database', 'query join',
    'subnetting', 'konfigurasi router', 'crud firebase', 'rest api', 'klasifikasi naive bayes',
    'animasi flutter', 'form validasi', 'machine learning', 'clustering k means', 'provider dan bloc',
    'login dengan firebase auth', 'desain wireframe', 'pengenalan dart',
]
SLOTS['judul_lap'] = [
    'monitor mati', 'keyboard rusak', 'mouse tidak berfungsi', 'pc tidak menyala', 'internet putus',
    'layar bergaris', 'software error', 'kabel lan putus', 'proyektor tidak nyala', 'pc lambat',
]
EXTRA7 = {
    'p_kumpul_tugas': [
        'kumpulkan tugas {judul}', 'kumpulin tugas {judul}', 'aku mau upload tugas {judul}',
        'buka tugas {judul}', 'submit tugas {judul} {kursus}', 'setor tugas {judul}',
        'cari tugas {judul} terus buka pengumpulannya', 'buka pengumpulan tugas {judul}',
        'tugas {judul} mau aku kumpulkan', 'kirim tugas {judul} sekarang',
        'kumpulkan tugas yang sedang berjalan', 'buka tugas yang lagi berjalan sekarang',
    ],
    'p_deadline': [
        'cari tugas {judul} yang belum dikumpulkan', 'tugas {judul} sudah dikumpul belum',
        'deadline tugas {judul} kapan', 'kapan batas tugas {judul}', 'tugas {judul} sampai kapan',
        'cek tugas {judul} udah aku kumpulin belum', 'cari tugas yang belum dikumpulkan',
        'tugas apa yang belum aku kumpulkan', 'tugas {judul} masih bisa dikumpul nggak',
    ],
    'p_materi': [
        'buka materi {judul}', 'materi {judul} {kursus}', 'baca modul {judul}', 'cari materi {judul}',
        'lihat materi tentang {judul}', 'download materi {judul}',
    ],
    'p_kuis': [
        'kerjakan kuis {judul}', 'mulai kuis {judul}', 'kuis {judul} ada nggak', 'buka kuis {judul}',
    ],
    'p_buka_praktikum': [
        'buka pertemuan {judul}', 'buka pertemuan tentang {judul}', 'lihat pertemuan {judul} {kursus}',
    ],
    'p_nilai': [
        'nilai modul {judul} berapa', 'nilai tugas {judul} aku berapa', 'berapa nilaiku di {judul}',
        'nilai {judul} sudah keluar belum',
    ],
    'p_sanggah': [
        'sanggah nilai modul {judul}', 'ajukan sanggahan nilai {judul}', 'nilai {judul} aku kurang tepat mau sanggah',
    ],
    'a_evaluasi_tugas': [
        'nilai tugas {judul}', 'buka penilaian tugas {judul}', 'koreksi tugas {judul} {kursus}',
        'periksa pengumpulan tugas {judul}', 'tugas {judul} yang belum dinilai',
    ],
    'a_hasil_kuis': [
        'hasil kuis {judul}', 'lihat nilai kuis {judul}', 'rekap kuis {judul} {kursus}',
    ],
    'a_tambah_materi': [
        'tambah materi {judul}', 'upload modul {judul} untuk {kursus}', 'tambahkan tugas {judul}',
    ],
    'l_buka_laporan': [
        'buka laporan {judul_lap}', 'buka laporan {judul_lap} meja {n}', 'cari laporan {judul_lap} di {lab}',
        'detail laporan {judul_lap}', 'lihat laporan {judul_lap} meja {n} {lab}', 'buka tiket {judul_lap}',
        'laporan {judul_lap} yang tadi tolong buka', 'tangani laporan {judul_lap} meja {n}',
    ],
    'd_peringatan': [
        'gimana kondisi mahasiswa {nama}', 'kehadiran {nama} berapa', 'nilai mahasiswa {nama} bagaimana',
        'cek {nama} berisiko nggak', 'apakah {nama} termasuk mahasiswa berisiko', 'data peringatan {nama}',
    ],
}
for _k, _v in EXTRA7.items():
    EXTRA5[_k] = EXTRA5.get(_k, []) + _v

# Presensi yang SEDANG DIBUKA (sesi aktif) ≠ rekap absensi. Ucapan lewat suara
# sering berbentuk "lihat absen yang sedang terbuka" / "absen yang lagi buka".
EXTRA8 = {
    'p_presensi': [
        'lihat absen yang sedang terbuka', 'lihat absen yang sedang dibuka', 'absen yang sedang dibuka',
        'absen yang lagi buka', 'absen yang lagi dibuka', 'presensi yang lagi dibuka', 'sesi presensi yang aktif',
        'ada absen yang terbuka', 'ada presensi yang sedang dibuka', 'lihat presensi yang sedang berlangsung',
        'buka absen sekarang', 'buka presensi', 'buka absen', 'absen yang terbuka sekarang mana',
        'cek absen yang sedang dibuka asisten', 'presensi {kursus} sudah dibuka belum', 'absen {kursus} udah dibuka',
        'lihat sesi absen yang sedang berjalan', 'buka absen yang aktif', 'tampilkan presensi yang terbuka',
        'absennya sudah dibuka belum', 'sesi absen hari ini', 'lihat absen hari ini yang dibuka',
        'apakah ada absen di hari ini', 'aku mau lihat apakah ada absen di hari ini', 'ada absen hari ini',
        'adakah absen hari ini', 'hari ini ada absen nggak', 'hari ini ada absen gak', 'ada absen gak hari ini',
        'absen hari ini ada', 'ada presensi hari ini', 'apakah hari ini ada presensi', 'ada absen sekarang',
        'bukan rekap absensi tapi absen hari ini', 'saya bukan mau rekap absensi lebih ke adakah absen hari ini',
        'absen hari ini udah ada belum', 'ada absen {kursus} hari ini', 'apakah ada absen {kursus} sekarang',
        'mau absen hari ini', 'aku mau absen sekarang', 'cek ada absen atau tidak hari ini',
    ],
    'p_pengumuman': [
        'ada pengumuman baru gak', 'gyro ada pengumuman baru gak', 'ada pengumuman baru nggak', 'pengumuman baru apa',
        'ada info baru gak dari asisten', 'cek pengumuman baru', 'ada kabar baru gak', 'pengumuman baru dari aslab ada',
        'masuk ke halaman pengumuman', 'buka halaman pengumuman', 'lihat pengumuman baru',
    ],
    'p_nilai': [
        'masuk ke halaman nilai', 'bawa saya ke halaman nilai', 'buka halaman nilai', 'pindah ke halaman nilai',
        'saya mau masuk ke halaman nilainya', 'bukan saya mau masuk ke halaman nilainya', 'nilai praktikum {kursus} saya berapa',
        'berapa nilai prak {kursus}', 'nilai {kursus} aja', 'cuma mau lihat nilai {kursus}', 'nilai satu praktikum {kursus}',
        'bisakah kamu ambil nilai saya', 'ambilkan nilai saya', 'saya mau tahu nilai saya berapa',
    ],
    'p_jadwal': [
        'masuk ke halaman jadwal', 'buka halaman jadwal', 'pindah ke jadwal', 'bawa saya ke halaman jadwal praktikum',
    ],
    'p_rekap_hadir': [
        'lihat rekap absen', 'rekap absen saya', 'lihat riwayat absen', 'buka rekap absensi',
        'lihat absensi saya', 'berapa kali aku absen', 'rekap absen {kursus}', 'riwayat kehadiran {kursus}',
        'masuk ke halaman absensi', 'buka halaman absensi', 'pindah ke halaman riwayat absen',
    ],
}
for _k, _v in EXTRA8.items():
    EXTRA5[_k] = EXTRA5.get(_k, []) + _v
