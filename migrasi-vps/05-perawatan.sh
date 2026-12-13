#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Perawatan rutin VPS
#
#   bash 05-perawatan.sh             perawatan bulanan (aman):
#                                    backup -> update Ubuntu -> bersih-bersih -> cek kesehatan
#   bash 05-perawatan.sh --cek       hanya cek kesehatan (tidak mengubah apa pun)
#   bash 05-perawatan.sh --supabase  perawatan + perbarui Supabase ke rilis terbaru
#                                    (JANGAN di masa rapor; buat snapshot VPS di hPanel dulu)
#
# Jalankan saat aplikasi sepi (malam/libur): update Docker dapat membuat aplikasi
# berhenti ±1–2 menit. Catatan setiap perawatan: /opt/nilaiku-backup/perawatan.log
# =====================================================================
set -euo pipefail
PROJ=${PROJ:-/opt/supabase-project}
BK=${BK:-/opt/nilaiku-backup}
MODE="${1:-}"
case "$MODE" in ""|--cek|--supabase) ;; *) echo "Pilihan tidak dikenal: $MODE (pakai --cek atau --supabase)"; exit 1;; esac
[ "$(id -u)" = 0 ] || { echo "Jalankan sebagai root"; exit 1; }
cd "$PROJ" || { echo "Folder $PROJ tidak ada"; exit 1; }
mkdir -p "$BK"
exec > >(tee -a "$BK/perawatan.log") 2>&1

log(){ printf '\n===> %s\n' "$*"; }
die(){ printf '\nGAGAL: %s\n' "$*" >&2; exit 1; }
URL=$(grep '^SUPABASE_PUBLIC_URL=' .env | cut -d= -f2-)
ANON=$(grep '^ANON_KEY=' .env | cut -d= -f2-)

tunggu_sehat(){ # tunggu maks 3 menit sampai tidak ada layanan "starting"
  for _ in $(seq 36); do
    docker compose ps --format '{{.Status}}' | grep -qi 'starting' || return 0
    sleep 5
  done
}

MASALAH=0
cek(){
  MASALAH=0
  echo "Layanan:"
  docker compose ps -a --format '{{.Service}}|{{.Status}}' | while IFS='|' read -r s st; do
    case "$st" in Up*unhealthy*|Exited*|Restarting*|Dead*|Created*) printf '  %-12s %s   <-- MASALAH\n' "$s" "$st";;
                  *) printf '  %-12s %s\n' "$s" "$st";; esac
  done
  n=$(docker compose ps -a --format '{{.Status}}' | grep -ciE 'unhealthy|exited|restarting|dead|created' || true)
  MASALAH=$((MASALAH + n))
  for p in auth/v1/health "rest/v1/app_settings?select=id&limit=1"; do
    c=$(curl -s -o /dev/null -m 20 -w '%{http_code}' "$URL/$p" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" || true)
    printf 'API %-40s HTTP %s\n' "/$p" "$c"; [ "$c" = 200 ] || MASALAH=$((MASALAH+1))
  done
  d=$(df --output=pcent / | tail -1 | tr -dc '0-9')
  echo "Disk terpakai: ${d}%   $(free -h | awk '/Mem:/{print "RAM terpakai: "$3" dari "$2}')   Hidup sejak: $(uptime -p)"
  [ "$d" -lt 85 ] || { echo "PERINGATAN: disk hampir penuh"; MASALAH=$((MASALAH+1)); }
  last=$(ls -1t "$BK"/nilaiku-*.dump 2>/dev/null | head -1 || true)
  if [ -n "$last" ]; then
    umur=$(( ( $(date +%s) - $(stat -c %Y "$last") ) / 3600 ))
    echo "Backup terakhir: $(basename "$last") ($(du -h "$last" | cut -f1), $umur jam lalu)"
    [ "$umur" -le 30 ] || { echo "PERINGATAN: backup otomatis tidak berjalan > 30 jam"; MASALAH=$((MASALAH+1)); }
  else
    echo "PERINGATAN: belum ada backup"; MASALAH=$((MASALAH+1))
  fi
  echo "Sertifikat HTTPS berlaku sampai: $(echo | timeout 10 openssl s_client -connect "${URL#https://}:443" -servername "${URL#https://}" 2>/dev/null | openssl x509 -noout -enddate 2>/dev/null | cut -d= -f2 || echo '?')"
}

echo; echo "################ Perawatan NilaiKu $(date '+%F %T') ${MODE:-bulanan} ################"

log "Kondisi awal"
cek
if [ "$MODE" = "--cek" ]; then
  echo; [ "$MASALAH" = 0 ] && echo "HASIL: SEHAT" || echo "HASIL: ADA $MASALAH MASALAH (kirim tangkapan layar ke pendamping)"
  exit 0
fi

log "1. Backup database sebelum perawatan"
"$BK/backup.sh" || die "Backup gagal. Perawatan dihentikan, tidak ada yang diubah."
tail -1 "$BK/backup.log"

log "2. Update Ubuntu (paket keamanan & perbaikan)"
export DEBIAN_FRONTEND=noninteractive
apt-get update -qq
apt-get -y -qq -o Dpkg::Options::=--force-confdef -o Dpkg::Options::=--force-confold upgrade
apt-get -y -qq autoremove
apt-get -qq clean

if [ "$MODE" = "--supabase" ]; then
  log "3. Perbarui Supabase"
  echo "Pratinjau perubahan:"
  sh update.sh --dry-run || die "Pratinjau update gagal. Tidak ada yang diubah."
  read -rp "Terapkan update Supabase? Sudah buat snapshot VPS di hPanel? (ketik YA): " a
  if [ "$a" = "YA" ]; then
    set +e; sh update.sh; rc=$?; set -e
    if [ "$rc" != 0 ]; then
      die "Update Supabase belum selesai (kode $rc). Layanan lama TETAP berjalan. Kirim tangkapan layar ke pendamping.
       Konfigurasi sebelum update tersimpan di $PROJ/backups/pre-update-*.tgz"
    fi
    # Pengaturan khusus NilaiKu harus tetap ada setelah update
    grep -q 'encode zstd gzip' volumes/proxy/caddy/Caddyfile || \
      sed -i '0,/^{\$PROXY_DOMAIN} {$/s//{$PROXY_DOMAIN} {\n    encode zstd gzip/' volumes/proxy/caddy/Caddyfile
    sh run.sh config add caddy >/dev/null 2>&1 || true
    sh run.sh config add nilaiku >/dev/null 2>&1 || true
    sh run.sh pull
    sh run.sh recreate
  else
    echo "Update Supabase dilewati."
  fi
else
  log "3. Menyalakan ulang layanan yang berhenti (bila ada)"
  docker compose up -d >/dev/null 2>&1 || true
fi

log "4. Bersih-bersih"
docker image prune -af --filter "until=168h" | tail -1 || true
journalctl --vacuum-time=30d >/dev/null 2>&1 || true
echo "Selesai"

log "Kondisi akhir"
tunggu_sehat
cek

echo
if [ "$MASALAH" = 0 ]; then echo "HASIL: SEHAT"; else echo "HASIL: ADA $MASALAH MASALAH (kirim tangkapan layar ke pendamping)"; fi
if [ -f /var/run/reboot-required ]; then
  echo
  echo "Ubuntu meminta VPS di-restart agar update kernel berlaku."
  echo "Aplikasi akan mati ±2 menit lalu hidup sendiri. Setelah itu jalankan: bash $0 --cek"
  read -rp "Restart VPS sekarang? (ketik YA, atau Enter untuk nanti): " r
  [ "$r" = "YA" ] && { echo "Restart..."; sleep 2; reboot; }
fi
echo
echo "Ingat: unduh backup ke laptop (scp root@IP-VPS:$BK/*.dump .)"
