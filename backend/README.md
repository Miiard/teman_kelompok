# Backend Teman Kelompok (PHP + MySQL + Docker)

Stack sama seperti tugas Miiard.Mart: PHP, MySQL, phpMyAdmin, semuanya lewat Docker.

## Menjalankan
```bash
cd backend
docker compose up -d --build
```
| Layanan | Alamat |
|---|---|
| API | http://localhost:8090/api/health |
| phpMyAdmin | http://localhost:8091 (root / root) |
| MySQL | localhost:3307, database `temankelompok`, user `app` / `app` |

Tabel dibuat otomatis dari `db/schema.sql` saat pertama kali jalan. Kalau mau reset total: `docker compose down -v`.

Kalau pakai Docker/MySQL milikmu sendiri: salin folder `api/` ke `htdocs`, impor `db/schema.sql` lewat phpMyAdmin, dan atur env `DB_HOST`, `DB_NAME`, `DB_USER`, `DB_PASS`.

## Aturan data
- Data mahasiswa **hanya** dari akun yang mendaftar (`POST /api/register`). Belum ada akun mahasiswa = daftar mahasiswa di sisi dosen kosong.
- Setiap mata kuliah punya kode sendiri (contoh `MK-7QX2`), karena satu dosen bisa mengajar beberapa mata kuliah. Mahasiswa masuk lewat kode itu (`POST /api/enroll`). Database lama dimigrasi otomatis (kolom `courses.code` ditambah dan diisi). Hanya mahasiswa yang sudah masuk yang bisa digacha atau ikut sesi join.
- PIN sesi join tidak pernah dikirim ke mahasiswa; harus diverifikasi lewat `/sessions/verify`.

## Endpoint
Semua JSON. Setelah login kirim header `Authorization: Bearer <token>`.

| Method & path | Peran | Fungsi |
|---|---|---|
| POST /register | - | `{name,email,password,role,nim?}` -> `{token,user}` |
| POST /login | - | `{email,password}` -> `{token,user}` |
| GET /sync | semua | seluruh data milik pengguna (matkul, mahasiswa, tugas, histori, kelompok, sesi, notifikasi) |
| POST /courses | dosen | `{name}` -> `{id,code}` |
| POST /courses/{id}/update | dosen | `{name,regenerate_code?}` ubah nama / buat ulang kode |
| POST /courses/{id}/delete | dosen | hapus matkul beserta tugas, pembagian, sesi |
| POST /enroll | mahasiswa | `{code}` kode mata kuliah |
| POST /tasks | dosen | `{course_id,title,deadline,note}` (judul sama = ubah deadline) |
| POST /tasks/{id}/accept | dosen | `{group_index,accepted}` |
| POST /tasks/{id}/accept-all | dosen | terima semua kelompok |
| POST /gacha | dosen | `{course_id,groups:[{members:[nim,...]}]}` simpan hasil gacha |
| POST /sessions | dosen | `{course_id,group_count,capacity,ends_at(ms)}` -> `{pin}` |
| POST /sessions/verify | mahasiswa | `{pin}` |
| POST /sessions/join | mahasiswa | `{session_id,group_index}` |
| POST /group-links | semua | `{course_id,group_name,link}` tautan grup WhatsApp |
| POST /notifications/read | semua | tandai notifikasi dibaca |


## Fitur tambahan (v5)

| Endpoint | Peran | Keterangan |
|---|---|---|
| POST /attendance | dosen | `{course_id, day:'YYYY-MM-DD', entries:[{nim,status}]}` status hadir/izin/sakit (hadir = hapus catatan) |
| POST /tasks/{id}/update | dosen | `{title, deadline, note}` ubah tugas, mahasiswa dinotifikasi |
| POST /tasks/{id}/delete | dosen | hapus tugas |
| POST /draws/{id}/delete | dosen | hapus hasil pembagian dari histori dosen dan mahasiswa |
| POST /draws/{id}/lock | dosen | `{locked}` kunci/buka hasil; hasil terkunci menolak `POST /gacha/{id}` |
| POST /draws/{id}/meta | dosen | `{idx, title?, leader_nim?}` nama kustom dan ketua kelompok |
| POST /courses/{id}/kick | dosen | `{nim}` keluarkan mahasiswa |
| POST /courses/{id}/leave | mahasiswa | keluar dari mata kuliah |
| POST /courses/{id}/reset-password | dosen | `{nim}` buat password sementara untuk mahasiswa di kelasnya |
| POST /auth/forgot | publik | `{email}` mahasiswa minta reset kata sandi; dosen mata kuliahnya dinotifikasi (jawaban selalu sama, maks. 1 permintaan / 10 menit) |
| POST /account/avatar | semua | `{image: base64}` foto profil JPG/PNG/WEBP maks. 400 KB |
| POST /account/avatar/delete | semua | hapus foto profil |
| GET /avatar/{id} | semua | gambar foto profil; hanya untuk pemilik atau orang yang satu mata kuliah |
| POST /account/password | semua | `{old_password,new_password}` mengembalikan token baru, sesi lain keluar |

Keamanan: token login berlaku 30 hari; lihat bagian Auth (v12) untuk pembatas login; header CORS
tidak dikirim kecuali env `CORS_ORIGIN` diisi (aplikasi mobile tidak membutuhkannya). Database lama
dimigrasi otomatis (kolom dan tabel baru dibuat saat API pertama kali dipanggil).

Tugas: `POST /tasks` dan `POST /tasks/{id}/update` menerima `draw_id` (pembagian yang dipakai; `null` = seluruh kelas).
Membuat tugas dengan nama yang sudah ada kini ditolak (409); gunakan update untuk mengubahnya.
`/sync` mengirim `tasks[].draw_id`, `my_groups[].draw_id`, dan `gacha_history[].roster` (anggota semua pembagian).


## Auth (v12)

| Endpoint | Peran | Keterangan |
|---|---|---|
| POST /register | - | dosen: respons memuat `recovery_code` (tampil sekali) |
| POST /logout | semua | keluar dari perangkat ini saja |
| POST /auth/recover | publik | `{email,code,new_password}` dosen lupa password; menerbitkan `{token,user,recovery_code}` baru, semua sesi lama keluar |
| POST /account/recovery | dosen | `{password}` buat kode pemulihan baru; kode lama tidak berlaku |

- Sesi disimpan di tabel `sessions` (hash SHA-256 token, 30 hari, maks. 8 per akun).
- Pembatas percobaan: tabel `login_attempts`, kunci email+IP (5 gagal / 15 menit -> kunci 5 menit) dan IP (30 gagal). Di belakang proxy set `TRUST_PROXY=1` agar IP asli dibaca dari `X-Forwarded-For`; jangan aktifkan bila API bisa diakses langsung.
- `APP_DEBUG=1` menampilkan detail galat server (jangan di produksi).
- Tes: `python3 backend/tests/run_tests.py`.
