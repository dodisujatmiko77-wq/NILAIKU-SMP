#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Migrasi VPS · Langkah 04: backup harian otomatis
#   bash 04-pasang-backup.sh
# Setiap hari pukul 01.30 WIB: salinan database (skema public + akun login)
# ke /opt/nilaiku-backup, disimpan 14 hari. Unduh salinan ke laptop tiap
# minggu (WinSCP/FileZilla), karena backup di VPS ikut hilang bila VPS rusak.
# =====================================================================
set -euo pipefail
[ "$(id -u)" = 0 ] || { echo "Jalankan sebagai root"; exit 1; }
mkdir -p /opt/nilaiku-backup && chmod 700 /opt/nilaiku-backup
cat > /opt/nilaiku-backup/backup.sh <<'SH'
#!/usr/bin/env bash
set -euo pipefail
cd /opt/supabase-project
F=/opt/nilaiku-backup/nilaiku-$(date +%F-%H%M).dump
docker compose exec -T db pg_dump -U supabase_admin -d postgres -Fc -n public -n auth > "$F.tmp"
mv "$F.tmp" "$F"
find /opt/nilaiku-backup -name 'nilaiku-*.dump' -mtime +14 -delete
echo "$(date '+%F %T') OK $(du -h "$F" | cut -f1) $F" >> /opt/nilaiku-backup/backup.log
SH
chmod 700 /opt/nilaiku-backup/backup.sh
timedatectl set-timezone Asia/Jakarta 2>/dev/null || true
echo '30 1 * * * root /opt/nilaiku-backup/backup.sh 2>> /opt/nilaiku-backup/backup.log' > /etc/cron.d/nilaiku-backup
chmod 644 /etc/cron.d/nilaiku-backup
echo "Uji backup sekarang..."
/opt/nilaiku-backup/backup.sh && tail -1 /opt/nilaiku-backup/backup.log
echo "Terjadwal tiap hari 01.30. Daftar backup: ls -lh /opt/nilaiku-backup"
