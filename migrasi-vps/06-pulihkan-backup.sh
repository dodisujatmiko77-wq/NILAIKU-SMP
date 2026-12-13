#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Pulihkan database VPS dari file backup (.dump)
#
#   bash 06-pulihkan-backup.sh                         pakai backup TERBARU di /opt/nilaiku-backup
#   bash 06-pulihkan-backup.sh /opt/nilaiku-backup/nilaiku-2026-12-14-0130.dump
#
# Cara kerja (aman):
#   1. Backup kondisi SEKARANG dulu (agar pemulihan bisa dibatalkan).
#   2. File backup dibuka ke database sementara "nilaiku_pulih" (data aplikasi belum disentuh).
#   3. Isi database aplikasi diganti dari database sementara memakai 02-salin-data.sh
#      (satu transaksi: bila gagal, data aplikasi tetap seperti sebelumnya), lalu dibandingkan.
#   4. Database sementara dihapus.
# PERHATIAN: semua perubahan SETELAH waktu backup tersebut akan hilang.
# =====================================================================
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
PROJ=${PROJ:-/opt/supabase-project}
BK=${BK:-/opt/nilaiku-backup}
TMPDB=nilaiku_pulih
log(){ printf '\n===> %s\n' "$*"; }
die(){ printf '\nGAGAL: %s\n' "$*" >&2; exit 1; }

if [ -n "${TEST_HOOKS:-}" ]; then
  # shellcheck disable=SC1090
  . "$TEST_HOOKS"     # menyediakan adm_psql, adm_restore, PULIH_SRC (pengujian lokal)
else
  [ "$(id -u)" = 0 ] || die "Jalankan sebagai root"
  cd "$PROJ" || die "Folder $PROJ tidak ada"
  adm_psql(){ docker compose exec -T db psql -X -q -U supabase_admin -v ON_ERROR_STOP=1 "$@"; }
  adm_restore(){ docker compose exec -T db pg_restore -U supabase_admin --no-owner "$@"; }
  PULIH_SRC="postgresql://supabase_admin@/$TMPDB?host=/var/run/postgresql"
fi

F="${1:-$(ls -1t "$BK"/nilaiku-*.dump 2>/dev/null | head -1 || true)}"
[ -n "$F" ] && [ -f "$F" ] || die "File backup tidak ditemukan: ${F:-(kosong)}"
log "File backup: $F"
echo "Ukuran: $(du -h "$F" | cut -f1)   Waktu file: $(date -r "$F" '+%F %T')"
echo
echo "PERHATIAN: database aplikasi akan DIKEMBALIKAN ke isi file ini."
echo "Semua nilai/perubahan yang dibuat SETELAH $(date -r "$F" '+%F %T') akan HILANG."
if [ -z "${YA:-}" ]; then read -rp "Lanjut? ketik PULIHKAN: " a; [ "$a" = "PULIHKAN" ] || exit 1; fi

if [ -z "${TEST_HOOKS:-}" ]; then
  log "1/4 Backup kondisi sekarang (untuk membatalkan pemulihan bila perlu)"
  "$BK/backup.sh" || die "Backup kondisi sekarang gagal; pemulihan dibatalkan."
  tail -1 "$BK/backup.log"
fi

log "2/4 Membuka file backup ke database sementara"
adm_psql -d postgres -c "drop database if exists $TMPDB with (force);" -c "create database $TMPDB;"
# Ekstensi seperti di database aplikasi (fungsi NilaiKu memakai pgcrypto dsb.)
adm_psql -d postgres -At -F'|' -c "select extname, extnamespace::regnamespace from pg_extension where extname<>'plpgsql'" |
while IFS='|' read -r e s; do
  adm_psql -d "$TMPDB" -c "create schema if not exists \"$s\"; do \$\$ begin create extension if not exists \"$e\" with schema \"$s\"; exception when others then null; end \$\$;" >/dev/null 2>&1 || true
done
set +e
adm_restore -d "$TMPDB" < "$F" > /tmp/nilaiku-pulih.log 2>&1
set -e
n=$(grep -c 'error:' /tmp/nilaiku-pulih.log || true)
echo "  pesan galat pg_restore (umumnya objek bawaan Supabase yang sudah ada, wajar): $n"
cnt=$(adm_psql -d "$TMPDB" -Atc "select count(*) from public.scores" 2>/dev/null || echo "?")
[ "$cnt" != "?" ] || { tail -15 /tmp/nilaiku-pulih.log; die "Isi backup tidak bisa dibuka. Data aplikasi TIDAK diubah."; }
echo "  backup berisi $cnt nilai, $(adm_psql -d "$TMPDB" -Atc "select count(*) from auth.users") akun"

log "3/4 Mengganti isi database aplikasi (02-salin-data.sh, satu transaksi)"
set +e
SRC="$PULIH_SRC" YA=1 WORK="$BK/pulih-$(date +%Y%m%d-%H%M%S)" bash "$KIT/02-salin-data.sh"
rc=$?
set -e

log "4/4 Menghapus database sementara"
adm_psql -d postgres -c "drop database if exists $TMPDB with (force);" >/dev/null
[ "$rc" = 0 ] || die "Pemulihan gagal; data aplikasi tetap seperti sebelum pemulihan."
echo
echo "PEMULIHAN SELESAI. Minta pengguna memuat ulang aplikasi (Ctrl+F5)."
echo "Untuk membatalkan: pulihkan lagi dari backup 'kondisi sekarang' yang dibuat di langkah 1/4."
