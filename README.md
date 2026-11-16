# Teman Kelompok

Aplikasi Flutter + backend PHP/MySQL untuk membagi kelompok kuliah lewat gacha roda, acak otomatis, atau sesi join ber-PIN, lengkap dengan tugas, deadline, dan pengingat.

**Tugas kelompok** **Universitas Muhammadiyah Bandung**

## Anggota Kelompok

| No | Nama | NIM |
|---|---|---|
| 1 | Nazhmi Putra Ardiyan | 240102095 |
| 2 | Putra Muhammad Syafiq Rasyid | 240102098 |
| 3 | Muhammad Ghifar Rahman | 240102078 |
| 4 | Taufiqurrahman I P | 240102127 |
| 5 | Farhan Hidayah | 240102029 |

## Tentang Aplikasi

Pembagian kelompok manual sering dianggap tidak adil dan memakan waktu kelas. Teman Kelompok mengacak pembagian di depan kelas, mencatat hasilnya, lalu mengikat tugas dan deadline ke kelompok tersebut.

**Alur Dosen:** tambah mata kuliah (kode unik per mata kuliah), lihat mahasiswa yang terdaftar, gacha roda / spin otomatis / sesi join PIN 6 digit, atur tugas dan deadline, terima tugas per kelompok, riwayat pembagian.

**Alur Mahasiswa:** masuk kelas lewat kode mata kuliah, lihat kelompok dan anggota, tugas dengan sisa waktu, join kelompok lewat PIN, tautan grup WhatsApp, notifikasi, pengingat deadline.

**Teknologi:** Flutter 3 / Dart 3, PHP 8.3 (REST JSON), MySQL 8, Docker Compose, Caddy (HTTPS produksi), flutter_local_notifications.

## Struktur Proyek

| Folder | Isi |
|---|---|
| `lib/` | Kode aplikasi Flutter (layar, state, layanan API, tema, widget) |
| `test/` | Tes unit Flutter |
| `backend/api/` | API PHP (satu file `index.php`) |
| `backend/db/` | Skema database MySQL |
| `backend/deploy/` | Paket produksi HTTPS (Caddy, Docker, cadangan) |
| `backend/tests/` | Tes API otomatis (PHP + SQLite) |
| `tools/` | `setup_android.py`: menyiapkan izin dan notifikasi Android/iOS |
| `assets/` | Gambar dan logo |

## Mulai Cepat

```bash
# 1. Backend
cd backend
docker compose up -d --build        # API: http://localhost:8090/api/health

# 2. Aplikasi (dari folder proyek)
flutter create --platforms=android,ios .   # hanya jika folder android/ belum ada
flutter pub get
python3 tools/setup_android.py             # izin, notifikasi, desugaring
flutter run
```

Alamat server bisa diubah di layar masuk (ikon server): `10.0.2.2:8090` untuk emulator, `IP-LAPTOP:8090` untuk HP asli (satu WiFi). Rincian lengkap ada di bagian berikut.

## Pengujian

```bash
python3 backend/tests/run_tests.py   # 45 pemeriksaan API (butuh PHP CLI)
flutter test                         # tes unit Flutter
```

Catatan jujur: tes API sudah dijalankan dan lulus; kode Flutter baru diperiksa statis, jadi jalankan `flutter analyze` dan `flutter test` di komputermu.

## PENTING: pakai proyek ini sebagai proyek BARU
Kalau kamu menempelkan isi zip ini ke proyek lamamu, file lama (`lib/pages/`, `theme_controller.dart`, `auth_service.dart`, `foto_profil.dart`, `kontak.dart`, `data.dart`, `constants.dart`, `widgets/app_logo.dart`, `widgets/user_avatar.dart`, `test/widget_test.dart`) ikut terbawa dan menimbulkan puluhan error merah. Cara bersih:
1. Ekstrak zip ke folder baru, mis. `teman_kelompok_baru`.
2. Salin folder `android/` (dan `ios/` bila ada) dari proyek lamamu ke folder baru. Atau buat baru: `flutter create . --project-name teman_kelompok`.
3. `flutter pub get` lalu `dart run flutter_launcher_icons`.

## 1. Jalankan backend
```bash
cd backend
docker compose up -d --build
```
- API: http://localhost:8090/api/health
- phpMyAdmin: http://localhost:8091 (root / root)
- Tabel dibuat otomatis dari `db/schema.sql`. Reset total: `docker compose down -v`.
- Tanpa Docker: salin `backend/api` ke htdocs XAMPP, impor `backend/db/schema.sql` di phpMyAdmin, atur env `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASS`.

## 2. Jalankan aplikasi
```bash
flutter run
```
Alamat server (di layar masuk, ikon server di pojok, tanpa build ulang):
- Emulator Android: `http://10.0.2.2:8090/api` (default)
- HP asli (satu WiFi dengan laptop): `http://IP-LAPTOP:8090/api`. Izinkan port 8090 di firewall Windows.

## Aturan data
Tidak ada data palsu. Data mahasiswa **hanya** dari akun yang mendaftar. Belum ada akun mahasiswa = daftar mahasiswa di sisi dosen kosong. Mahasiswa muncul di kelas setelah memasukkan kode mata kuliah (tiap mata kuliah punya kode sendiri). Hanya mahasiswa yang sudah masuk kelas yang bisa digacha atau ikut sesi join; server menolak NIM yang tidak terdaftar.

Alur uji: daftar sebagai dosen → buat mata kuliah (catat kodenya, mis. MK-AB12) → daftar beberapa akun mahasiswa → di tiap akun mahasiswa isi kode mata kuliah → kembali ke dosen untuk gacha, buat tugas, atau buka sesi join.

Dokumentasi endpoint: `backend/README.md`.


## Foto profil (image_picker)

Setelah mengambil proyek ini jalankan `flutter pub get` (paket baru: `image_picker`).
Proyek ini tidak menyertakan folder `android/` dan `ios/`; setelah `flutter create .`:

- **iOS** (`ios/Runner/Info.plist`): tambahkan
  `NSPhotoLibraryUsageDescription` ("Pilih foto profil dari galeri") dan
  `NSCameraUsageDescription` ("Ambil foto profil dengan kamera").
- **Android**: tidak perlu izin tambahan untuk galeri; kamera dibuka lewat aplikasi kamera bawaan.

Foto diperkecil di aplikasi (maks. 640 px) lalu disimpan di database (kolom `users.avatar`),
dan hanya bisa dilihat pemiliknya serta orang yang satu mata kuliah dengannya.


## Beranda langit, Riwayat, dan tugas per pembagian

- **Beranda** dosen dan mahasiswa: langit hidup yang berubah mengikuti jam perangkat
  (pagi: burung, siang: pesawat, sore: layang-layang, malam: bintang jatuh), sapaan, jam digital
  + analog, kalender bulanan (titik kuning = ada deadline), mata kuliah, tugas, dan notifikasi.
- **Tema terang/gelap otomatis**: gelap 18.30-04.59, terang di luar itu. Tidak ada pengaturan manual.
- **Riwayat** punya tab sendiri (ikon jam) untuk dosen dan mahasiswa.
- **Tugas terikat ke satu pembagian kelompok** (`tasks.draw_id`). Saat membuat/mengedit tugas dosen
  memilih pembagian mana yang dipakai, jadi satu mata kuliah dengan 2 tugas bisa punya 2 susunan
  kelompok berbeda. Mahasiswa melihat "Kelompokmu" per tugas. Tugas tanpa pembagian = seluruh kelas.
- "Spin manual" diganti nama menjadi **Spin Otomatis**.


## Fitur keamanan dan pengingat

**Perlu setelah `flutter pub get`**: paket baru `flutter_local_notifications` dan `timezone`. Setelah `flutter create --platforms=android,ios .`, jalankan sekali:
```bash
python3 tools/setup_android.py              # uji ke laptop lewat http
python3 tools/setup_android.py --cleartext off   # build rilis memakai HTTPS
```
Script menambah izin internet & notifikasi, receiver notifikasi terjadwal, core library desugaring (wajib untuk notifikasi), dan di iOS delegate notifikasi. Aman diulang; file asli dicadangkan `*.bak`.

| Fitur | Keterangan |
|---|---|
| Pengingat deadline | Notifikasi lokal (jalan walau aplikasi tertutup): mahasiswa H-3, 24 jam, dan saat deadline untuk tugas yang belum diterima dosen; dosen saat deadline bila masih ada kelompok belum diterima. Saklar di Pengaturan. Jadwal disusun ulang tiap data berubah; iOS membatasi 64 notifikasi, jadi 60 terdekat yang dijadwalkan. Karena lokal, perubahan yang terjadi saat aplikasi tertutup baru ikut setelah aplikasi dibuka lagi. |
| Multi-perangkat | Satu akun bisa masuk di beberapa HP (maks. 8 sesi terbaru). Token disimpan di server sebagai hash. Keluar hanya mengeluarkan perangkat itu; ganti/reset password mengeluarkan semua perangkat. |
| Batas percobaan login | 5 salah dalam 15 menit untuk kombinasi email+IP = terkunci 5 menit, plus batas 30 gagal per IP. Orang lain tidak bisa mengunci akunmu dari IP berbeda. |
| Pemulihan dosen | Saat daftar, dosen mendapat kode pemulihan (`XXXX-XXXX-XXXX`, tampil sekali, server hanya menyimpan hash). Lupa password: layar Lupa Kata Sandi → tab Dosen. Kode sekali pakai (setelah dipakai terbit kode baru). Dosen lama bisa membuatnya di Pengaturan → Kode Pemulihan. |
| Deploy HTTPS | `backend/deploy/` (Caddy + Let's Encrypt, MySQL tertutup, cadangan DB). Panduan: `backend/deploy/DEPLOY.md`. |
| Tes otomatis | `python3 backend/tests/run_tests.py` (butuh PHP CLI, tanpa Docker; 45 pemeriksaan API) dan `flutter test` (pembagian kelompok, perencana pengingat). |

Database dari versi sebelumnya dimigrasi otomatis (tabel `sessions`, `login_attempts`, kolom `recovery_hash`); token lama tetap berlaku sampai habis masa berlakunya.

End