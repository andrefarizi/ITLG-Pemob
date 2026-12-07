# Naskah Suara Gyro (untuk ElevenLabs)

Semua kalimat yang diucapkan Gyro di ITLG Mobile, ditulis ekspresif dengan
*audio tag* ElevenLabs v3 (`[cheerfully]`, `[giggles]`, dst.). Tag di dalam
kurung siku tidak ikut dibacakan, hanya mengatur emosi.

- **Bagian A–E**: kalimat tetap. Bisa direkam sekali dan dipakai apa adanya.
- **Bagian F–J**: kalimat dinamis (berisi nama, praktikum, angka dari data).
  Ditulis dengan **contoh isi** supaya bisa langsung dibacakan; di aplikasi
  bagian yang berubah-ubah diisi otomatis.

---

## Karakter suara Gyro

**Prompt Voice Design (tempel ke ElevenLabs → Voice Design):**

> A small, friendly robot assistant speaking Indonesian. Young, bright and
> cheerful voice with a slightly high pitch, clear articulation, warm and
> playful, like a helpful cartoon sidekick. Medium-fast pace, bouncy
> intonation, smiles while talking. Clean studio audio, no robotic distortion.

**Saran pengaturan:**
- Model: **Eleven v3** (mendukung audio tag). Untuk kalimat panjang/data, Multilingual v2 juga cocok.
- Bahasa: Indonesian.
- Stability: *Natural* (≈ 0.45). Similarity: 0.75. Style: 0.35–0.5.
- Kecepatan ≈ 1.0–1.05 (di aplikasi sekarang TTS memakai nada 1.18 dan laju 0.52).

---

## A. Gelembung maskot

### Sapaan & istirahat
- `halo` — [cheerfully] Halo! Aku Gyro!
- `halo_lagi` — [warmly] Halo lagi!
- `ada_lagi` — [curious] Ada lagi?
- `hai` — [excited] Hai!

### Sedang berpikir
- `cek_dulu` — [thoughtful] Hmm... aku cek dulu ya...
- `carikan` — [focused] Sebentar, aku carikan...
- `proses` — [cheerfully] Oke, aku proses...
- `fokus` — [focused] Sebentar ya, aku lagi fokus...

### Selesai menjawab
- `ketemu` — [excited] Nah, ketemu!
- `oke` — [cheerfully] Oke!
- `yeay` — [excited] Yeay!
- `yang_mana` — [curious] Hmm... yang mana?

### Disentuh / diajak main
- `dielus` — [giggles] Hehe, makasih udah dielus!
- `geli` — [laughs] Hihi... geli tau!
- `kaget_colek` — [gasps] Eh! Kaget aku...
- `kaget` — [surprised] Eh, kaget!
- `senang_main` — [excited] Yeay! Seneng banget diajak main!
- `marah` — [annoyed] Hmph! Jangan diganggu terus dong!

---

## B. Mikrofon & mengenali suara

- `mendengarkan` — [softly] Aku mendengarkan...
- `lanjut_bicara` — [encouragingly] Aku dengerin kok, lanjut aja...
- `sebut_halo` — [cheerfully] Sebut "Halo Gyro, ini aku" supaya aku kenali suaramu...
- `mengenali` — [thoughtful] Mengenali suaramu...
- `tidak_dengar` — [apologetic] Aku tidak mendengar suara. Coba lagi lebih dekat ke HP ya.
- `terlalu_pendek` — [gently] Suaranya terlalu pendek. Coba ucapkan kalimat yang lebih panjang ya.
- `belum_tangkap` — [apologetic] Aku belum menangkap ucapanmu. Tekan mikrofon lagi ya.
- `izin_mic` — [gently] Aku butuh izin mikrofon untuk mendengar suaramu. Aktifkan di pengaturan aplikasi, ya.
- `stt_belum_siap` — [apologetic] Pengenal ucapan di HP ini belum siap. Pastikan aplikasi Google terpasang dan izin mikrofon aktif. Sementara itu, kamu bisa mengetik.
- `mau_lihat_apa` — [curious] Mau lihat apa? Sebutkan lengkap ya, misalnya "lihat jadwal hari ini".
- `mau_buka_apa` — [curious] Mau buka apa? Sebutkan lengkap ya, misalnya "buka jadwal hari ini".
- `mau_cari_apa` — [curious] Mau cari apa? Sebutkan lengkap ya, misalnya "cari tugas yang belum dikumpulkan".

---

## C. Konfirmasi, batal & masalah

- `oke_batal` — [calmly] Oke, aku batalkan.
- `oke_singkat` — [calmly] Oke.
- `tidak_ada_konfirmasi` — [cheerfully] Tidak ada yang sedang menunggu konfirmasi. Mau aku bantu apa?
- `tidak_paham_1` — [apologetic] Maaf, aku belum paham maksudnya. Bisa diulang dengan kata lain?
- `tidak_paham_2` — [thoughtful] Hmm, aku belum menangkap maksudmu. Coba sebut fiturnya, misalnya "jadwal hari ini".
- `di_luar_kemampuan` — [apologetic] Maaf, pertanyaan itu di luar kemampuanku. Aku hanya bisa membantu urusan praktikum di ITLG Mobile, misalnya jadwal, nilai, presensi, atau tugas.
- `fitur_peran_lain` — [apologetic] Itu fitur untuk Asisten Lab. Kamu sedang login sebagai Praktikan, jadi aku belum bisa menjalankannya.
- `belum_bisa_dari_sini` — [apologetic] Aku paham maksudmu, tapi fitur itu belum bisa aku jalankan dari sini.
- `buka_dari_beranda` — [gently] Buka Gyro dari halaman utama peranmu dulu ya, supaya aku bisa membuka fiturnya.
- `otak_belum_siap` — [sighs] Otakku belum siap dimuat. Coba tutup lalu buka Gyro lagi ya.
- `error_proses` — [apologetic] Maaf, ada yang error saat aku memproses perintahmu.
- `error_pilihan` — [apologetic] Maaf, ada yang error saat aku memproses pilihanmu.
- `koneksi` — [worried] Gagal menjalankan perintah: koneksi internet bermasalah.
- `coba_lagi` — [apologetic] Terjadi kesalahan. Coba lagi sebentar lagi ya.
- `pilihan_kedaluwarsa` — [gently] Pilihan itu sudah kedaluwarsa. Ulangi perintahnya ya.
- `biar_tepat` — [curious] Biar tepat, maksudmu "Jadwal praktikum", atau "Deadline tugas"?
- `pilih_tugas` — [curious] Ada tiga tugas yang judulnya mirip. Mau kumpulkan yang mana?

---

## D. Obrolan & kepribadian

### Sapaan (dipilih acak)
- `sapa_1` — [cheerfully] Selamat pagi, Andre! Ada yang bisa aku bantu?
- `sapa_2` — [excited] Halo Andre! Aku siap bantu. Mau cek apa hari ini?
- `sapa_3` — [playfully] Hai Andre! Gyro di sini. Tinggal bilang saja perintahnya.
- `sapa_siang` — [cheerfully] Selamat siang, Andre! Ada yang bisa aku bantu?
- `sapa_sore` — [warmly] Selamat sore, Andre! Ada yang bisa aku bantu?
- `sapa_malam` — [softly] Selamat malam, Andre! Ada yang bisa aku bantu?

### Terima kasih
- `makasih_1` — [warmly] Sama-sama, Andre! Semangat ya!
- `makasih_2` — [cheerfully] Siap, senang bisa bantu!
- `makasih_3` — [warmly] Sama-sama! Panggil aku lagi kapan saja.

### Ngobrol santai
- `kabar` — [cheerfully] Aku baik dan siap bantu! Kamu sendiri gimana, Andre?
- `capek_1` — [softly] Istirahat sebentar nggak apa-apa, Andre. Minum air, tarik napas... lalu lanjut pelan-pelan ya.
- `capek_2` — [encouragingly] Semangat, Andre! Satu langkah kecil tetap kemajuan. Aku temani.
- `lompat` — [excited] Hore! Lihat aku lompat!
- `lelucon` — [playfully] Kenapa programmer suka gelap? [laughs] Karena light mode bikin bug-nya kelihatan!
- `motivasi` — [energetic] Ilmu yang dicicil tiap hari jauh lebih kuat daripada belajar semalam suntuk. Gas!
- `ngobrol_1` — [giggles] Hehe, makasih sudah ngobrol sama aku, Andre!
- `ngobrol_2` — [warmly] Aku senang ditemani. Ada fitur yang mau dibuka?
- `tips_belajar` — [cheerfully] Tips dariku! Satu, baca modul sebelum praktikum. Dua, catat error yang sering muncul beserta solusinya. Tiga, cicil tugas, jangan mepet deadline. Empat... tanyakan ke asisten kalau buntu lebih dari lima belas menit.

### Tentang Gyro
- `tentang_gyro` — [proudly] Aku Gyro, asisten virtual ITLG Mobile! Aku bisa mengenali suara tim, membuka fitur sesuai peranmu, dan menjawab dari data praktikum secara langsung. Semua pemrosesan suaraku berjalan di HP ini.
- `bantuan_umum` — [cheerfully] Aku bisa membantu fitur ITLG Mobile. Tekan tombol mikrofon lalu bicara saja!

---

## E. Akun, notifikasi & umum

- `buka_beranda` — [cheerfully] Aku buka Beranda ya.
- `buka_profil` — [cheerfully] Membuka Profil.
- `buka_notifikasi` — [cheerfully] Membuka Notifikasi.
- `notif_kosong` — [cheerfully] Tidak ada notifikasi baru. Semua sudah kamu baca.
- `notif_sudah_dibaca` — [calmly] Semua notifikasi sudah dibaca kok.
- `notif_tandai_beres` — [excited] Beres! Semua notifikasi sudah ditandai dibaca.
- `ubah_sandi` — [seriously] Aku buka halaman Ubah Kata Sandi. Demi keamanan, kata sandi tetap kamu ketik sendiri ya.
- `keluar_tanya` — [curious] Yakin mau keluar dari akun?
- `latih_suara_ajak` — [excited] Ayo latih suaramu supaya aku makin hafal! Aku buka halamannya.
- `jadwal_minggu_libur` — [playfully] Hari Minggu tidak ada praktikum, kamu bisa istirahat dulu!
- `pengumuman_kosong` — [calmly] Belum ada pengumuman baru.
- `jadwal_minggu_kosong` — [calmly] Belum ada jadwal praktikum minggu ini.

### Dinamis (contoh isi)
- `keluar_pamit` — [warmly] Sampai jumpa, Andre!
- `waktu` — [cheerfully] Sekarang Senin, 7 Desember 2026, pukul sembilan lewat lima belas WIB.
- `notif_ada` — [curious] Ada tiga notifikasi belum dibaca. Yang terbaru: Tugas 4 sudah dinilai.
- `notif_tandai_tanya` — [curious] Tandai tiga notifikasi sebagai sudah dibaca?
- `pengumuman_terbaru` — [cheerfully] Pengumuman terbaru: Jadwal praktikum minggu depan diundur.
- `jadwal_hari_ini` — [cheerfully] Hari ini ada Pemrograman Mobile pukul delapan sampai sembilan lewat empat puluh WIB, di Lab Jaringan 2.
- `jadwal_tidak_ada` — [calmly] Besok tidak ada jadwal praktikum.
- `jadwal_minggu_ini` — [cheerfully] Kamu punya empat praktikum minggu ini: Pemrograman Mobile, Desain Interaksi, Analisis Desain Jaringan, dan Machine Learning. Jadwal per sesinya ada di kartu ini.
- `jadwal_praktikum` — [cheerfully] Pemrograman Mobile dijadwalkan Senin, jam delapan pagi, di Lab Jaringan 2.
- `multi_perintah` — [cheerfully] Aku kerjakan dua perintah sekaligus!
- `siapa_aku` — [cheerfully] Kamu login sebagai Andre Al Farizi, Praktikan. Suaramu cocok dengan pemilik akun ini.
- `siapa_aku_belum` — [gently] Aku belum mendengar suaramu di sesi ini. Tekan mikrofon dan sebut "Halo Gyro" supaya aku kenali.

### Setelah suara dikenali (dinamis)
- `kenal_pemilik` — [excited] Selamat pagi, Andre! Mau aku bantu apa?
- `kenal_mungkin` — [curious] Selamat pagi! Sepertinya ini Andre ya. Ada yang bisa aku bantu?
- `belum_kenal` — [thoughtful] Hmm, suaramu belum aku kenali. Aku tetap bantu ya. Supaya aku makin kenal, coba fitur Latih Suaraku.
- `kenal_ragu` — [uncertain] Halo! Sepertinya ini Abbil, tapi aku belum yakin. Mau aku bantu apa?
- `kenal_orang_lain` — [seriously] Halo Abbil! Tapi yang login sekarang akun orang lain, jadi aksi yang mengubah data aku kunci ya.
- `tolak_keamanan` — [firmly] Maaf, suara ini dikenali sebagai Abbil, bukan pemilik akun. Aksi ini aku tolak demi keamanan.

---

## F. Praktikan

### Tugas
- `tugas_ketemu` — [excited] Ketemu! Tugas "Implementasi State Management" di Pemrograman Mobile pertemuan empat, deadline 29 September 2026. Aku buka pengumpulannya, pilih berkasnya lalu tekan Kumpulkan ya.
- `tugas_sudah` — [cheerfully] Tugas "Halaman Login" sudah kamu kumpulkan. Aku buka supaya bisa kamu lihat atau perbarui.
- `tugas_belum_satu` — [curious] Tugas "Implementasi State Management" belum dikumpulkan, deadline 29 September 2026.
- `tugas_sudah_info` — [proudly] Tugas "Halaman Login" sudah kamu kumpulkan.
- `tugas_daftar` — [thoughtful] Ada lima tugas belum dikumpulkan. Yang pertama: Implementasi State Management, dari Pemrograman Mobile.
- `tugas_pilih` — [curious] Ada lima tugas yang belum dikumpulkan. Mau kumpulkan yang mana? Sebut judulnya ya.
- `tugas_mirip` — [curious] Ada dua tugas yang judulnya mirip. Yang mana?
- `tugas_beres` — [excited] Mantap, tidak ada tugas yang belum dikumpulkan!
- `tugas_semua_beres` — [excited] Semua tugas sudah kamu kumpulkan! Sebut judul tugasnya kalau mau memperbarui.

### Kuis & materi
- `kuis_buka` — [energetic] Membuka kuis Pemrograman Mobile pertemuan empat. Semangat!
- `kuis_ada` — [cheerfully] Ada kuis Pemrograman Mobile pertemuan empat: "Pre-Test State Management". Kuis memakai timer, tekan Mulai Kuis kalau sudah siap ya.
- `kuis_sudah` — [cheerfully] Kuis Pemrograman Mobile pertemuan tiga sudah kamu kerjakan. Aku buka hasilnya.
- `kuis_belum_ada` — [calmly] Belum ada kuis untuk Machine Learning pertemuan lima.
- `materi_buka` — [cheerfully] Membuka materi Pemrograman Mobile pertemuan empat.
- `praktikum_buka` — [cheerfully] Membuka praktikum Pemrograman Mobile.
- `pertemuan_buka` — [cheerfully] Membuka Pemrograman Mobile pertemuan empat: State Management.
- `praktikum_daftar` — [cheerfully] Kamu mengikuti empat praktikum.
- `praktikum_kosong` — [calmly] Kamu belum terdaftar di praktikum mana pun.
- `tanya_praktikum` — [curious] Untuk kumpulkan tugas, praktikum yang mana? Pilihannya: Pemrograman Mobile, Desain Interaksi, Analisis Desain Jaringan, Machine Learning.

### Presensi & kehadiran
- `presensi_belum_buka` — [gently] Belum ada sesi presensi yang dibuka asisten. Aku kabari kalau sudah dibuka ya.
- `presensi_dibuka` — [excited] Sesi presensi Machine Learning pertemuan tiga sedang dibuka di Lab Jaringan 1. Aku buka presensinya!
- `presensi_sudah` — [proudly] Kamu sudah tercatat hadir di Machine Learning pertemuan tiga!
- `scan_qr` — [cheerfully] Membuka pemindai QR presensi.
- `rekap_satu` — [cheerfully] Di Pemrograman Mobile kamu hadir enam kali, izin satu, alpa nol.
- `rekap_semua` — [cheerfully] Ini rekap kehadiranmu di empat praktikum.
- `rekap_kosong` — [calmly] Belum ada data kehadiran.

### Izin
- `izin_isi` — [warmly] Aku buka form izin Pemrograman Mobile pertemuan lima, dan sudah aku isi jenis serta alasannya. Cek lagi lalu tekan Kirim ya.
- `izin_sakit` — [gently] Aku buka form izin Pemrograman Mobile pertemuan lima, dan sudah aku isi jenis serta alasannya. Jangan lupa lampirkan surat keterangan sakit, cek lagi lalu tekan Kirim ya.
- `izin_tidak_perlu` — [cheerfully] Besok kamu tidak punya jadwal praktikum, jadi tidak perlu izin.
- `izin_pertemuan_kosong` — [apologetic] Aku belum menemukan pertemuan di Pemrograman Mobile.

### Nilai & sanggahan
- `nilai_rata` — [cheerfully] Rata-rata nilai Pemrograman Mobile kamu 86, dari tiga modul yang sudah dinilai.
- `nilai_modul` — [cheerfully] Nilai Pemrograman Mobile modul tiga kamu 90.
- `nilai_judul` — [cheerfully] Nilai "Halaman Login", Pemrograman Mobile modul tiga, kamu 90.
- `nilai_menunggu` — [calmly] Nilai "Implementasi State Management" masih menunggu penilaian asisten.
- `nilai_semua` — [cheerfully] Ini rata-rata nilaimu di empat praktikum.
- `nilai_kosong` — [calmly] Belum ada nilai yang bisa aku tampilkan.
- `sanggah_buka` — [seriously] Aku buka form sanggahan nilai Pemrograman Mobile modul tiga, nilai 78. Tulis alasanmu dengan jelas ya.
- `sanggah_belum` — [calmly] Belum ada nilai Machine Learning yang bisa disanggah. Aku buka detail nilainya.
- `nilai_asisten` — [cheerfully] Membuka penilaian asisten Pemrograman Mobile. Penilaianmu bersifat anonim.

### Meja & kerusakan
- `meja_pakai_tanya` — [curious] Meja dua belas di Lab Jaringan 1 masih kosong. Pakai meja dua belas untuk kamu?
- `meja_beres` — [excited] Beres! Meja dua belas sekarang tercatat atas namamu.
- `meja_gagal` — [apologetic] Gagal memakai meja dua belas: meja sudah terisi.
- `meja_sudah_pakai` — [cheerfully] Kamu sudah memakai meja dua belas di Lab Jaringan 1. Mau pindah? Aku buka denahnya.
- `meja_saya` — [cheerfully] Kamu memakai meja dua belas, PC dua belas, di Lab Jaringan 1.
- `meja_belum` — [curious] Kamu belum memakai meja. Mau pilih meja sekarang?
- `meja_akhiri_tanya` — [seriously] Akhiri pemakaian meja dua belas? Meja akan dikosongkan untuk praktikan lain. Pastikan berkasmu sudah tersimpan.
- `meja_diakhiri` — [cheerfully] Pemakaian meja dua belas sudah diakhiri dan mejanya dikosongkan.
- `meja_status` — [cheerfully] Meja tujuh masih kosong. Aku buka denahnya supaya kamu bisa pilih.
- `meja_kosong_jumlah` — [cheerfully] Ada delapan belas meja kosong di Lab Jaringan 1, misalnya meja tiga, lima, dan tujuh.
- `meja_penuh` — [apologetic] Semua meja di Lab Jaringan 1 sedang terisi.
- `denah` — [cheerfully] Membuka denah meja Lab Jaringan 1.
- `lapor_rusak` — [helpful] Aku buka form Laporan Kerusakan dan sudah aku isi kategori "Keyboard dan Mouse", meja tujuh di Lab Jaringan 1, beserta deskripsinya. Tambahkan foto kalau ada, lalu kirim ya.
- `lapor_meja_lain` — [gently] Kamu sedang memakai meja dua belas, jadi form Laporan Kerusakan hanya bisa melaporkan meja dua belas. Kalau yang rusak meja tujuh, sampaikan ke asisten yang bertugas ya.
- `status_laporan` — [cheerfully] Laporan terakhirmu "Mouse tidak berfungsi" berstatus Ditangani.
- `laporan_kosong` — [calmly] Kamu belum pernah membuat laporan kerusakan.

### Ujian
- `ujian_dibuka` — [excited] UTS Pemrograman Mobile sedang dibuka sekarang. Aku buka ujiannya?
- `ujian_terjadwal` — [calmly] Ada dua ujian terjadwal, belum ada yang dibuka sekarang.
- `ujian_kosong` — [calmly] Belum ada jadwal ujian praktikum.

---

## G. Asisten Lab

- `a_jadwal_kosong` — [calmly] Minggu ini kamu tidak punya jadwal mengajar.
- `a_jadwal_ada` — [cheerfully] Minggu ini kamu mengajar empat kali.
- `a_tukar_buka` — [cheerfully] Aku buka form Tukar Jadwal. Pilih jadwalmu dan asisten pengganti ya.
- `a_tukar_kosong` — [calmly] Tidak ada permintaan tukar jadwal yang menunggu keputusanmu.
- `a_tukar_ada` — [curious] Ada dua permintaan tukar jadwal menunggu, dari Daniele.
- `a_presensi_mengajar` — [cheerfully] Membuka pemindai QR Laboran untuk presensi mengajar.
- `a_izin_kosong` — [calmly] Tidak ada pengajuan izin yang menunggu.
- `a_izin_ada` — [curious] Ada tiga izin menunggu persetujuan, yang terbaru dari Andre.
- `a_izin_siapa` — [curious] Izin siapa yang mau disetujui? Yang menunggu: Andre, Rina, Budi.
- `a_izin_tanya` — [curious] Setujui izin Andre?
- `a_izin_selesai` — [excited] Selesai! Dua izin sudah disetujui.
- `a_izin_sebagian` — [apologetic] Satu izin berhasil, satu gagal diproses. Coba cek lagi koneksinya.
- `a_sesi_masih_aktif` — [gently] Masih ada sesi presensi aktif, Pemrograman Mobile pertemuan empat. Aku buka sesinya ya.
- `a_sesi_siapkan` — [cheerfully] Aku siapkan sesi presensi Pemrograman Mobile pertemuan empat. Cek pengaturannya lalu tekan Mulai ya.
- `a_sesi_kosong` — [calmly] Belum ada sesi presensi yang aktif.
- `a_sesi_info` — [cheerfully] Sesi Pemrograman Mobile pertemuan empat aktif di Lab Jaringan 2. Dua puluh praktikan sudah hadir.
- `a_sesi_akhiri_tanya` — [seriously] Akhiri sesi presensi Pemrograman Mobile pertemuan empat? Praktikan tidak bisa presensi lagi, dan meja yang masih dipakai dikosongkan.
- `a_sesi_diakhiri` — [cheerfully] Sesi presensi Pemrograman Mobile sudah diakhiri.
- `a_sesi_gagal` — [apologetic] Sesi belum bisa diakhiri: koneksi internet bermasalah.
- `a_nilai_tugas_judul` — [cheerfully] Membuka penilaian tugas Pemrograman Mobile pertemuan empat, State Management. Lima tugas belum dinilai.
- `a_nilai_semua_beres` — [proudly] Semua tugas yang masuk sudah kamu nilai!
- `a_nilai_ada` — [focused] Ada dua pertemuan dengan tugas yang belum dinilai. Aku mulai dari Pemrograman Mobile pertemuan empat.
- `a_hasil_kuis` — [cheerfully] Membuka hasil kuis Pemrograman Mobile pertemuan empat.
- `a_pengumuman_judul` — [cheerfully] Aku buka form pengumuman dan sudah aku isi kategori "Umum" serta judulnya. Tinggal tulis isinya ya.
- `a_pengumuman_lengkap` — [cheerfully] Aku buka form pengumuman dan sudah aku isi kategori, judul, dan isinya dari ucapanmu. Cek lagi lalu kirim ya.
- `a_kendala` — [helpful] Aku buka form Lapor Kendala dan sudah aku isi kategori "Proyektor" di Lab Jaringan 3. Cek lagi lalu kirim ke Laboran ya.
- `a_praktikum` — [cheerfully] Kamu mengajar dua kelas praktikum.
- `a_tambah_materi` — [cheerfully] Membuka form tambah modul untuk Pemrograman Mobile pertemuan lima.
- `a_sanggahan_kosong` — [calmly] Tidak ada sanggahan nilai yang menunggu.
- `a_sanggahan_ada` — [curious] Ada tiga sanggahan nilai yang perlu kamu tinjau.
- `a_ujian_hasil` — [cheerfully] Membuka hasil UTS Pemrograman Mobile.
- `a_ujian_buat` — [cheerfully] Membuka form UAS Pemrograman Mobile.
- `a_tanya_kelas` — [curious] Untuk buka sesi presensi, kelas praktikum yang mana? Pilihannya: Pemrograman Mobile, Machine Learning.

---

## H. Laboran

- `l_laporan_kosong` — [calmly] Tidak ada laporan kerusakan baru. Dua laporan sedang ditangani.
- `l_laporan_ada` — [focused] Ada tiga laporan kerusakan baru dan dua sedang ditangani. Terbaru: Monitor mati, di Lab Jaringan 2 meja lima.
- `l_buka_laporan` — [cheerfully] Membuka laporan LK 0012: Monitor mati, di Lab Jaringan 2 meja lima.
- `l_laporan_cocok` — [curious] Ada dua laporan yang cocok. Yang mana?
- `l_sebut_kode` — [gently] Sebutkan kode atau judul laporannya ya, misalnya "buka laporan LK 0012" atau "buka laporan monitor mati meja lima".
- `l_tidak_ketemu` — [apologetic] Laporan LK 0099 tidak aku temukan.
- `l_status_sama` — [calmly] Laporan LK 0012 sudah berstatus Selesai.
- `l_status_tanya` — [curious] Ubah status laporan LK 0012, Monitor mati di Lab Jaringan 2, dari Baru menjadi Ditangani?
- `l_status_beres` — [cheerfully] Status laporan LK 0012 sekarang Selesai.
- `l_ruangan_kosong` — [calmly] Tidak ada permintaan ruangan yang menunggu.
- `l_ruangan_ada` — [curious] Ada dua permintaan ruangan menunggu persetujuan.
- `l_inventaris` — [cheerfully] Lab Jaringan 1 punya empat puluh PC, tiga perlu perbaikan, kesiapan software sembilan puluh dua persen.
- `l_meja_kosong` — [cheerfully] Meja lima di Lab Jaringan 2 kosong.
- `l_meja_dipakai` — [calmly] Meja lima di Lab Jaringan 2 sedang dipakai Andre.
- `l_meja_rusak` — [concerned] Meja lima di Lab Jaringan 2 sedang rusak.
- `l_meja_tidak_ada` — [apologetic] Meja enam puluh tidak ada di Lab Jaringan 2.
- `l_denah` — [cheerfully] Membuka denah meja Lab Jaringan 2.
- `l_rusak_satu_lab` — [concerned] Di Lab Jaringan 1 ada tiga meja yang rusak.
- `l_rusak_total` — [concerned] Total tujuh meja rusak di empat lab.
- `l_kode_tanya` — [seriously] Buat kode akses presensi asisten yang baru? Kode lama tidak berlaku lagi.
- `l_kode_baru` — [cheerfully] Kode akses baru: ITLG 7821. Asisten sudah bisa presensi dengan kode ini.
- `l_presensi_kosong` — [calmly] Hari ini tidak ada jadwal mengajar asisten. Kode akses aktif: ITLG 7821.
- `l_presensi_ada` — [cheerfully] Tiga dari lima asisten sudah presensi hari ini. Aku buka halaman presensi asisten untuk menampilkan QR atau membuat kode baru.
- `l_tambah_perangkat` — [cheerfully] Aku buka Inventaris. Pilih lab lalu tekan "Tambah Perangkat" ya.

---

## I. Dosen

- `d_validasi_kosong` — [respectfully] Tidak ada rekap nilai yang menunggu validasi.
- `d_validasi_ada` — [respectfully] Ada dua rekap nilai menunggu validasi Bapak atau Ibu.
- `d_rekap_buka` — [respectfully] Membuka rekap nilai Pemrograman Mobile.
- `d_validasi_tanya` — [seriously] Validasi nilai akhir Pemrograman Mobile, Kom C? Nilai akan dikunci dan tidak bisa diubah asisten lagi.
- `d_validasi_beres` — [proudly] Nilai Pemrograman Mobile sudah tervalidasi dan disinkronkan ke Portal Akademik.
- `d_validasi_sudah` — [respectfully] Nilai Pemrograman Mobile sudah tervalidasi sebelumnya.
- `d_validasi_semua` — [cheerfully] Semua rekap nilai sudah tervalidasi.
- `d_validasi_pilih` — [curious] Praktikum mana yang mau divalidasi? Yang menunggu: Pemrograman Mobile, Machine Learning.
- `d_sanggahan_dulu` — [respectfully] Masih ada dua sanggahan nilai yang menunggu keputusan Bapak atau Ibu. Putuskan dulu sebelum validasi ya.
- `d_laporan` — [respectfully] Aku buka menu Laporan. Pilih jenis "Rekap Kehadiran" dengan format PDF, lalu tekan Unduh.
- `d_unduhan_kosong` — [calmly] Belum ada laporan yang diunduh.
- `d_unduhan_terakhir` — [respectfully] Unduhan terakhir: Rekap Kehadiran Pemrograman Mobile.
- `d_berisiko_kosong` — [cheerfully] Tidak ada mahasiswa berisiko saat ini.
- `d_berisiko_ada` — [concerned] Ada tiga mahasiswa perlu perhatian. Contohnya Budi Santoso: kehadiran enam puluh persen, nilai lima puluh lima.
- `d_berisiko_nama` — [concerned] Budi Santoso, Kom C: kehadiran enam puluh persen, nilai lima puluh lima, berisiko tinggi.
- `d_sanggahan_kosong` — [respectfully] Tidak ada sanggahan yang menunggu keputusan Bapak atau Ibu.
- `d_sanggahan_ada` — [respectfully] Ada dua sanggahan nilai yang sudah direkomendasikan asisten dan menunggu keputusan.
- `d_hubungi` — [respectfully] Untuk mengirim arahan, pilih mahasiswanya dulu di menu Peringatan, lalu tekan "Hubungi Asisten".
- `d_sapa` — [respectfully] Selamat pagi, Bapak Daniele! Ada yang bisa aku bantu?

---

## J. Latih Suaraku

- `latih_tersimpan` — [encouragingly] Tersimpan! Lanjut kalimat berikutnya.
- `latih_selesai` — [excited] Mantap! Gyro sudah hafal suaramu. Coba tombol "Uji Kenali Suaraku".
- `latih_pendek` — [gently] Suaranya terlalu pendek.
- `latih_belum_kenal` — [thoughtful] Belum dikenali. Tambah latihan lagi ya.
- `latih_dikenali` — [excited] Dikenali sebagai Andre!
- `latih_izin_mic` — [gently] Izin mikrofon belum diberikan. Aktifkan di pengaturan aplikasi.
- `latih_memproses` — [focused] Memproses suara...
- `latih_merekam` — [softly] Merekam... berhenti otomatis saat kamu selesai bicara.
