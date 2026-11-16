#!/usr/bin/env sh
# Cadangan database ke file .sql.gz di folder ./backups  (jalankan dari backend/deploy)
# Contoh cron harian jam 02.00:  0 2 * * * cd /opt/temankelompok/backend/deploy && ./backup.sh
set -eu
mkdir -p backups
f="backups/tk-$(date +%Y%m%d-%H%M%S).sql.gz"
docker compose -f docker-compose.prod.yml exec -T mysql sh -c 'mysqldump -uroot -p"$MYSQL_ROOT_PASSWORD" --single-transaction temankelompok' | gzip > "$f"
echo "Tersimpan: $f"
# simpan 14 cadangan terakhir
ls -1t backups/tk-*.sql.gz | tail -n +15 | xargs -r rm --
