# Deploy ke server dengan HTTPS

Tujuannya: aplikasi di HP asli memakai `https://api.domainmu.id/api` (bukan IP laptop), jadi
data & password terenkripsi dan tidak perlu izin `cleartext`.

## Yang dibutuhkan
- Server/VPS Linux dengan Docker + Docker Compose (Ubuntu 22.04+ cukup), port 80 dan 443 terbuka.
- Satu domain/subdomain yang A-record-nya mengarah ke IP server (mis. `api.kampusmu.ac.id`).

## Langkah
```bash
git clone <repo-kamu> temankelompok && cd temankelompok/backend/deploy
cp .env.example .env
nano .env                      # isi DOMAIN, DB_PASS, DB_ROOT_PASS (acak: openssl rand -hex 24)
docker compose -f docker-compose.prod.yml up -d --build
```
Tunggu 1-2 menit (Caddy meminta sertifikat otomatis), lalu buka `https://DOMAINMU/api/health`.
Jawabannya harus `{"ok":true,"app":"Teman Kelompok API"}`.

## Pakai di aplikasi
Bangun APK dengan alamat server:
```bash
flutter build apk --release --dart-define=API_BASE=https://DOMAINMU/api
```
Atau ubah alamat di layar masuk (ikon server) tanpa build ulang.

## Perawatan
| Tugas | Perintah (dari `backend/deploy`) |
|---|---|
| Lihat log | `docker compose -f docker-compose.prod.yml logs -f api` |
| Update kode | `git pull && docker compose -f docker-compose.prod.yml up -d --build api` |
| Cadangkan DB | `./backup.sh` (pasang di cron harian) |
| Pulihkan DB | `gunzip -c backups/FILE.sql.gz \| docker compose -f docker-compose.prod.yml exec -T mysql sh -c 'mysql -uroot -p"$MYSQL_ROOT_PASSWORD" temankelompok'` |

Skema database baru dimigrasi otomatis oleh API saat dipanggil, tidak perlu langkah manual.

## Keamanan
- MySQL dan API tidak dipublikasikan ke internet; hanya Caddy (80/443).
- `TRUST_PROXY=1` membuat pembatas login membaca IP asli dari Caddy. Jangan buka port API langsung,
  karena header itu bisa dipalsukan kalau API dapat diakses tanpa Caddy.
- Ganti `.env` secara berkala dan jangan commit ke git (tambahkan `.env` ke `.gitignore`).
- phpMyAdmin sengaja tidak ada di produksi. Untuk mengintip data: `docker compose -f docker-compose.prod.yml exec mysql mysql -uroot -p temankelompok`.
- Kalau dosen lupa password dan kode pemulihan hilang: reset lewat database
  (`UPDATE users SET password_hash=... WHERE email=...`) atau minta dosen masuk dari perangkat lain untuk membuat kode baru.
