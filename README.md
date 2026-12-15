# 🧪 ITLG Mobile — Sistem  Manajemen Informasi Praktikum & Laboratorium

- Aplikasi mobile Flutter untuk mengelola praktikum laboratorium komputer.
- Dipakai oleh **4 role**: Praktikan, Asisten Laboratorium, Laboran, dan Dosen Pengampu.
- Mencakup jadwal, presensi, meja lab, tugas, kuis, UTS/UAS, nilai, dan laporan kerusakan.
- Data semua role tersambung secara *real-time* lewat Supabase.
- Dilengkapi asisten AI **Tanya Gyro** yang bisa diajak bicara atau mengetik.

---

## 👥 Anggota Kelompok

| No | Nama | NIM |
|:---:|---|:---:|
| 1 | Abbil Rizki Abdillah | 241402033 |
| 2 | Daniele Christian Hasiholland Siahaan | 241402060 |
| 3 | Reagan Brian Siahaan | 241402099 |
| 4 | Andre Al Farizi Sebayang | 241402105 |
| 5 | Yeremia Nicholas Purba | 241402140 |

---

## 🛠️ Tech Stack

| Kategori | Teknologi | Kegunaan di Proyek |
|---|---|---|
| **Mobile Framework & Bahasa** | **Flutter** & **Dart** (`SDK ^3.9.2`) | • Antarmuka dan logika aplikasi untuk 4 role<br>• *State management* bawaan (`ChangeNotifier` & `ListenableBuilder`) |
| **Native Android** | **Kotlin**, **Gradle (JVM 17)** & **MethodChannel** | • Pemilih berkas dan penyimpanan unduhan<br>• Sinkronisasi jadwal ke kalender HP<br>• Notifikasi di *status bar*<br>• Menjaga layar tetap menyala saat kuis/ujian |
| **Backend & Database** | **Supabase** (`supabase_flutter ^2.18.3`) & **PostgreSQL** | • Database utama<br>• *Row Level Security* untuk membatasi akses per role<br>• *Trigger* dan fungsi RPC: kunci meja, kunci jawaban, penguncian nilai |
| **Autentikasi & Real-time** | **Supabase Auth** & **Supabase Realtime** | • Login berbasis NIM/NIP<br>• Kode OTP lewat email untuk lupa kata sandi<br>• Sinkronisasi data dan notifikasi antar role |
| **Penyimpanan Berkas** | **Supabase Storage** (`itlg-uploads`) | • Foto profil, tugas, project ujian, dan modul<br>• Surat izin, bukti sanggahan, dan foto kerusakan |
| **Penyimpanan Lokal** | **Shared Preferences** (`^2.3.0`) | • Pilihan Ingat Saya<br>• Jawaban dan sisa waktu kuis/ujian yang sedang dikerjakan |
| **Pemilih Berkas** | **File Picker** (`^13.4.1`) | • Memilih berkas di perangkat selain Android |
| **Peta & GPS** | **Google Maps Flutter** (`^2.9.0`) & **Geolocator** (`^13.0.2`) | • Peta lokasi laboratorium<br>• Validasi jarak praktikan ke lab saat presensi |
| **QR Code & Kamera** | **QR Flutter** (`^4.1.0`) & **Mobile Scanner** (`^7.5.0`) | • Membuat dan memindai QR<br>• Dipakai untuk presensi praktikan dan asisten |
| **Maskot 3D** | **WebView Flutter** (`^4.10.0`) & **Three.js** | • Animasi maskot **Gyro** di halaman Tanya Gyro |
| **Suara Gyro** | **Speech to Text** (`^7.0.0`), **Flutter TTS** (`^4.2.0`), **Record** (`^6.0.0`), **Audioplayers** (`^6.8.1`) & **ElevenLabs** (Supabase Edge Function) | • Mengenali ucapan pengguna<br>• Membacakan jawaban Gyro |
| **Desain & Tipografi** | **Figma** & **Font Montserrat** | • Acuan warna, komponen, dan ikon<br>• Font di seluruh halaman |

---

## 👥 User Requirements per Role

### 1. 🎓 Praktikan (Mahasiswa)

| Fitur | Deskripsi |
|---|---|
| **Jadwal, Pengumuman & Modul** | • Melihat jadwal mingguan per sesi (C1/C2)<br>• Menyinkronkan jadwal ke kalender HP<br>• Membaca pengumuman asisten<br>• Melihat dan mengunduh modul serta lampiran tugas |
| **Presensi (QR, GPS & Tanda Tangan)** | • Presensi lewat QR dinamis (berganti tiap 5 menit) atau tombol hadir berbasis lokasi<br>• Metode dan batas waktu mengikuti sesi yang dibuka asisten<br>• Verifikasi dengan tanda tangan digital |
| **Riwayat Absensi & Izin** | • Melihat persentase dan detail kehadiran<br>• Mengajukan izin atau sakit dengan lampiran<br>• Melaporkan kendala QR ke asisten |
| **Meja Lab & Laporan Kerusakan** | • Memilih, pindah, dan mengakhiri pemakaian meja (30 meja per lab)<br>• Satu meja tidak bisa dipakai dua orang<br>• Melaporkan kerusakan dengan foto bukti<br>• Memantau status penanganan |
| **Tugas** | • Mengumpulkan berkas, tautan, dan catatan<br>• Mengganti atau membatalkan sebelum tenggat |
| **Kuis & UTS/UAS** | • Mengerjakan kuis dan ujian pilihan ganda satu kali dengan batas waktu<br>• Mengumpulkan project UTS/UAS berupa berkas atau tautan<br>• Keluar aplikasi 3x saat kuis atau ujian pilihan ganda, jawaban dikumpulkan otomatis<br>• Melihat skor dan pembahasan |
| **Nilai, Sanggahan & Penilaian Asisten** | • Melihat nilai tugas, feedback, dan bobot penilaian<br>• Melihat nilai akhir setelah divalidasi dosen<br>• Mengajukan sanggahan nilai dengan bukti<br>• Menilai kinerja asisten |
| **Notifikasi, Profil & Tanya Gyro** | • Menerima notifikasi praktikum<br>• Mengubah foto, nama, nomor HP, dan kata sandi<br>• Bertanya atau memberi perintah ke **Tanya Gyro** |

---

### 2. 🖥️ Asisten Laboratorium (Aslab)

| Fitur | Deskripsi |
|---|---|
| **Sesi & Presensi Praktikan** | • Membuka sesi presensi dengan QR dinamis (berganti tiap 5 menit) dan/atau tombol lokasi<br>• Memantau daftar hadir serta bukti presensi<br>• Mengubah status kehadiran secara manual<br>• Meja otomatis dilepas saat sesi ditutup |
| **Persetujuan Izin** | • Meninjau izin, sakit, dan kendala QR beserta lampiran<br>• Menyetujui, menolak, atau mengubah keputusan |
| **Pertemuan, Modul, Tugas & Kuis** | • Menambah pertemuan<br>• Menambah, mengubah, dan menghapus modul dan tugas<br>• Membuat dan mengubah soal kuis per pertemuan |
| **UTS & UAS** | • Membuat, mengubah, dan menghapus ujian pilihan ganda atau project<br>• Mengatur jadwal buka/tutup, durasi, dan aturan berkas<br>• Melihat hasil, jumlah pelanggaran, dan menilai project |
| **Pengumuman & Perubahan Jadwal** | • Membuat pengumuman untuk praktikan<br>• Mengajukan perubahan jadwal beserta ruangannya ke Laboran<br>• Memantau status dan alasan penolakan |
| **Penilaian & Rekap Nilai** | • Memeriksa tugas serta memberi skor dan feedback<br>• Melihat hasil kuis per mahasiswa<br>• Mengatur bobot tugas, kuis, UTS, UAS, dan presensi (total 100%)<br>• Mengajukan rekap nilai (*Draft → Diajukan → Revisi → Divalidasi*)<br>• Memberi rekomendasi sanggahan nilai ke Dosen |
| **Presensi Mengajar & Tukar Jadwal** | • *Check-in* lewat QR atau kode dari Laboran<br>• Melihat jadwal mengajar dan menyinkronkannya ke kalender HP<br>• Mengajukan, menerima, atau membatalkan tukar jadwal<br>• Menandai tindak lanjut arahan Dosen |
| **Laporan Kendala** | • Melaporkan kendala perangkat lab dengan foto<br>• Memantau status dan catatan Laboran |
| **Notifikasi, Profil & Tanya Gyro** | • Menerima notifikasi aktivitas praktikum<br>• Mengubah foto, nama, nomor HP, dan kata sandi<br>• Bertanya atau memberi perintah ke **Tanya Gyro** |

---

### 3. 🔧 Laboran (Pengawas)

| Fitur | Deskripsi |
|---|---|
| **Presensi Mengajar Asisten** | • Membuat kode akses (berlaku 3 jam) dan QR untuk *check-in* asisten<br>• Memantau kehadiran dan kedisiplinan asisten |
| **Pemantauan 4 Laboratorium** | • Memantau **Lab Jaringan 1–4** secara *real-time*<br>• Melihat asisten yang bertugas dan jumlah mahasiswa hadir<br>• Melihat denah 30 meja per lab (*Tersedia*, *Terisi*, *Rusak*) |
| **Tiket Kerusakan** | • Menerima laporan dari Praktikan dan Aslab<br>• Melihat detail dan foto bukti<br>• Memperbarui status (*Baru → Ditangani → Selesai*) beserta catatan<br>• Pelapor mendapat notifikasi otomatis |
| **Persetujuan Ruangan & Jadwal** | • Meninjau perubahan jadwal dan ruangan dari Aslab<br>• Cek bentrok jadwal otomatis<br>• Menolak dengan alasan dan catatan<br>• Jadwal baru berlaku setelah disetujui |
| **Inventaris Perangkat & Software** | • Mengelola perangkat di 4 laboratorium<br>• Menambah, menandai terpasang, dan menghapus software<br>• Melihat persentase kelengkapan software |
| **Notifikasi, Profil & Tanya Gyro** | • Menerima notifikasi tiket, ruangan, dan presensi asisten<br>• Mengubah foto, nama, nomor HP, dan kata sandi<br>• Bertanya atau memberi perintah ke **Tanya Gyro** |

---

### 4. 👨‍🏫 Dosen Pengampu

| Fitur | Deskripsi |
|---|---|
| **Dashboard Kelas** | • Melihat tingkat kehadiran dan rata-rata nilai<br>• Melihat grafik kehadiran dan nilai tiap praktikum |
| **Validasi Nilai Akhir** | • Melihat rekap nilai sesuai bobot<br>• Melihat rincian tugas, kuis, presensi, UTS, dan UAS per mahasiswa<br>• Memvalidasi nilai atau meminta revisi dengan catatan<br>• Nilai dan bobot terkunci setelah divalidasi |
| **Keputusan Sanggahan Nilai** | • Meninjau sanggahan dan rekomendasi Aslab<br>• Menyetujui atau menolak dengan alasan<br>• Praktikan dan Aslab mendapat notifikasi |
| **Laporan** | • Memilih praktikum, periode, dan isi laporan<br>• Mengunduh dalam format **XLSX** atau **PDF**<br>• Mengunduh ulang dari riwayat |
| **Peringatan Dini & Arahan** | • Melihat mahasiswa berisiko (kehadiran < 75% atau nilai < 70)<br>• Mencari dan memfilter per mata kuliah atau sesi<br>• Mengirim arahan ke Aslab dan memantau tindak lanjutnya |
| **Notifikasi, Profil & Tanya Gyro** | • Menerima notifikasi validasi, sanggahan, dan peringatan<br>• Mengubah foto, nama, nomor HP, dan kata sandi<br>• Bertanya atau memberi perintah ke **Tanya Gyro** |
