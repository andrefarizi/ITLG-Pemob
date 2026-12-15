# Gyro "Jarvis" — Asisten Suara ITLG Mobile

Gyro bisa diajak bicara, mengenali siapa yang bicara dari suaranya, menjawab
dari data aplikasi secara langsung, dan membuka/menjalankan fitur sesuai
peran akun yang login (Praktikan, Asisten Lab, Laboran, Dosen).
Semua pemrosesan suara dan pemahaman perintah berjalan **di HP (offline)**.

## Cara pakai
| Aksi | Hasil |
|---|---|
| Ketuk **Tanya Gyro** di bilah atas | Buka Gyro |
| **Tekan lama** Tanya Gyro | Buka Gyro dan langsung mendengarkan |
| Ketuk tombol **mikrofon** | Pertama kali: Gyro meminta "Halo Gyro, ini aku" untuk mengenali suara, lalu mendengarkan perintah |
| **Tekan lama** mikrofon | Kenali ulang suara |
| Ketuk chip suara (kanan atas) | Info pengenal suara, Latih Suaraku, matikan suara Gyro |
| Ucapkan "latih suaraku" | Rekam 5 kalimat supaya Gyro makin hafal suaramu di mic HP ini |

Aksi yang mengubah data (mis. akhiri sesi presensi, setujui izin, tandai laporan
selesai, validasi nilai, keluar akun) selalu memunculkan **kartu konfirmasi**. Bisa dijawab
dengan tombol atau ucapan "ya"/"batal". Bila suara dikenali dengan yakin
sebagai **orang lain** (bukan pemilik akun), aksi itu ditolak.

## Kalimat panjang, banyak perintah, dan pertanyaan lanjutan
- **Kalimat panjang & berbelit** tetap dipahami: basa-basi, alasan ("soalnya …", "karena …"),
  dan ekor kalimat diabaikan; inti perintah yang dipakai.
  Contoh: *"eh gyro jadi gini aku tuh bingung soalnya besok ada praktikum, jadwal aku besok jam berapa aja"*.
- **Beberapa perintah sekaligus** dipisah dan dikerjakan berurutan:
  *"cek nilai basis data terus habis itu tampilkan jadwal besok"*. Bila salah satunya perlu
  konfirmasi, Gyro berhenti di situ dan menyebut sisa perintahnya.
- **Pertanyaan lanjutan** memakai konteks 3 menit terakhir: *"nilai pemob berapa"* → *"kalau basdat?"*.
- **Kalau ragu, Gyro bertanya** dan memberi 2–3 pilihan (bisa diketuk atau dijawab
  "yang kedua" / menyebut nama fiturnya), bukan menebak.

## Jejak perubahan di halaman tujuan
Setiap perintah yang dieksekusi meninggalkan jejak yang terlihat:
| Jenis | Yang tampil |
|---|---|
| **Dibuka Gyro** | Setelah halaman tujuan terbuka, kartu emas turun dari atas berisi halaman yang dibuka dan konteksnya (praktikum, pertemuan, hari, lab, meja, kode laporan) |
| **Diisi Gyro** | Form izin, laporan kerusakan, pengumuman, dan lapor kendala diisi dari ucapanmu; field yang diisi diberi bingkai emas berdenyut + label "Diisi Gyro" selama beberapa detik. Tetap bisa diedit sebelum dikirim |
| **Diubah Gyro** | Data yang diubah tampil *sebelum → sesudah* (mis. Status laporan ~~Baru~~ → **Selesai**), di chat dan di atas halaman tujuan |

Kartu jejak bisa diketuk untuk melihat semua baris dan diusap ke atas untuk ditutup.
**Riwayat Aksi Gyro** (chip suara → Riwayat Aksi Gyro) menyimpan 30 aksi terakhir di HP.

## Aksi tulis baru (selalu dengan konfirmasi)
| Peran | Ucapan | Yang diubah |
|---|---|---|
| Praktikan | "pakai meja 12" | Meja 12 dipesan atas namamu |
| Praktikan | "akhiri pemakaian meja" | Meja dikosongkan |
| Asisten Lab | "setujui izin Budi" / "tolak izin Sari" / "acc semua izin" | Status izin Menunggu → Disetujui/Ditolak |
| Laboran | "tandai LK 0012 selesai" / "LK 7 sedang ditangani" | Status laporan + catatan penanganan |
| Laboran | "buat kode akses baru" | Kode presensi asisten lama → baru |
| Dosen | "validasi nilai Basis Data" | Nilai dikunci (dicek dulu: tidak boleh ada sanggahan menunggu) |

## Contoh perintah per peran
- **Praktikan**: "jadwal besok", "deadline tugas pemob", "nilai saya", "aku mau absen",
  "scan qr", "kerjakan kuis basis data", "materi modul 4", "ajukan izin sakit pertemuan 5",
  "berapa meja kosong", "pc 12 rusak", "status laporan saya", "ujian", "nilai asisten".
- **Asisten Lab**: "jadwal mengajar kamis", "tukar jadwal", "ada izin yang menunggu",
  "buka sesi presensi pemob pertemuan 6", "tutup sesi presensi", "tugas yang belum dinilai",
  "hasil kuis", "buat pengumuman", "presensi mengajar", "sanggahan nilai", "buat UTS".
- **Laboran**: "berapa laporan kerusakan baru", "buka laporan LK 0012", "permintaan ruangan",
  "inventaris lab jaringan 2", "berapa meja rusak", "denah meja lab jaringan 1",
  "buat kode presensi asisten".
- **Dosen**: "rekap yang perlu divalidasi", "rekap nilai pemob", "mahasiswa berisiko",
  "sanggahan yang menunggu", "unduh laporan kehadiran pdf", "riwayat unduhan".
- **Semua**: "halo gyro", "siapa aku", "jam berapa", "ada notifikasi baru", "tandai semua dibaca",
  "buka profil", "ganti kata sandi", "keluar akun", "jadwal praktikum hari ini", "pengumuman".

## Arsitektur
```
mic ─► record (PCM 16 kHz) ─► GyroVoiceModel (GE2E, Dart murni, isolate) ─► GyroVoiceprintBook ─► siapa yang bicara
mic ─► speech_to_text (id-ID) ─► teks ─► GyroBrain (intent + entitas, offline) ─► GyroAgent
                                                         │                       ├─ intent umum (sapa, waktu, notifikasi, …)
                                                         │                       └─ GyroHost.adapter (peran aktif) ─► data service / navigasi
GyroReply ─► chat + kartu + konfirmasi ─► flutter_tts (suara) ─► maskot: gyro.voice()/gyro.word()
```
| Folder | Isi |
|---|---|
| `lib/features/gyro/voice/` | Mesin sidik suara (`gyro_voice_engine.dart`), buku sidik suara, layanan rekam |
| `lib/features/gyro/brain/` | Featurizer teks, model intent, ekstraksi entitas, `GyroBrain` |
| `lib/features/gyro/agent/` | `GyroAgent`, `GyroHost`, tipe jawaban, STT/TTS, aset, draf isian form (`gyro_drafts.dart`), titipan isian ke halaman (`gyro_handoff.dart`), riwayat aksi (`gyro_action_log.dart`) |
| `lib/features/gyro/adapters/` | Kemampuan per peran (dipasang oleh masing-masing shell) |
| `assets/gyro/voice/` | Bobot GE2E float16 (2,8 MB), metadata, sidik suara tim |
| `assets/gyro/brain/` | Model intent (71 intent, ±19.800 fitur, 43.800 kalimat latih) |
| `tool/gyro_voice/`, `tool/gyro_brain/` | Skrip Python untuk melatih ulang |

## Melatih ulang
**Model perintah** (tambah intent/kalimat di `tool/gyro_brain/intents.py`):
```
cd tool/gyro_brain
pip install numpy scikit-learn
python train_brain.py        # menulis assets/gyro/brain/intent_model.json
python gen_dart_slang.py     # wajib bila SLANG di featurize.py diubah
python eval_long.py          # uji kalimat panjang + STT (set uji, tidak dipakai melatih)
python eval_decide.py        # uji keputusan akhir: panjang, STT, multi-perintah
python eval_blind.py         # uji buta 60 kalimat
```
Intent baru juga perlu ditangani di `gyro_agent.dart` (umum) atau adapter perannya.

**Sidik suara tim** (rekaman tidak di-commit):
```
cd tool/gyro_voice
pip install resemblyzer librosa
# taruh rekaman 16 kHz mono di samples/: andre.wav, abbil.wav, daniele.wav, reagan.wav, yeremia_1.wav, ...
python export_assets.py      # menulis assets/gyro/voice/*
```
Pemetaan orang → akun (NIM/NIP, peran, sapaan) ada di `people` dalam `export_assets.py`.

## Akurasi & batasan (jujur)
- Sampel tim hanya 3–18 detik per orang dari rekaman berbeda. Uji silang di potongan 3 detik:
  12 dari 14 dikenali yakin, 0 salah orang; sisanya "belum yakin". Andre dan Reagan punya suara
  yang cukup mirip menurut model, jadi **Latih Suaraku di HP masing-masing sangat disarankan**.
- Gyro juga belajar otomatis: suara pemilik akun yang dikenali sangat yakin ditambahkan ke sidik
  suara lokal (maks. 16 rekaman, disimpan di HP).
- Pengenalan suara **bukan pengganti kata sandi** (bisa ditiru rekaman). Hak akses tetap dari login
  dan RLS di Supabase.
- Ucapan→teks memakai layanan pengenal ucapan Android (Google). Bila tidak tersedia, Gyro tetap
  bisa diketik.
- Sidik suara (vektor 256 angka) disimpan di APK dan HP; rekaman mentah tidak ikut.

## Hasil uji pemahaman perintah (Desember 2026)
Set uji ditulis terpisah dan **tidak dipakai melatih**:
| Uji | Hasil |
|---|---|
| Kalimat panjang & berbelit (79) | 98,7% |
| Gaya hasil ucapan→teks, tanpa tanda baca (10) | 100% |
| Beberapa perintah dalam satu kalimat (5) | 5/5 |
| Uji buta (60) | 98,3% (+1 lewat pilihan klarifikasi) |
| Uji buta final (40) | 97,5% (+1 lewat pilihan klarifikasi) |
| Perintah aksi tulis, termasuk kalimat baru (24) | 24/24 |
Logika keputusan Dart identik dengan referensi Python (205/205 vektor).
