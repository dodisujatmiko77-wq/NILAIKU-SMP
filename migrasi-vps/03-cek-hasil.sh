#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Migrasi VPS · Langkah 03: bandingkan Cloud vs VPS
#   bash 03-cek-hasil.sh
# Membandingkan jumlah baris SETIAP tabel, akun login, kebijakan RLS, fungsi,
# trigger, indeks dan daftar Realtime. Hanya membaca kedua database.
# Catatan: saat uji coba (Cloud masih dipakai guru) selisih kecil wajar.
#          Saat migrasi FINAL (Cloud sudah dikunci) semuanya harus COCOK.
# =====================================================================
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$KIT/lib.sh"
W=${1:-$(mktemp -d)}

tables_of src_psql > "$W/cek-tabel.txt"
counts_of src_psql "$W/cek-tabel.txt" > "$W/cek-cloud.txt"
counts_of dst_psql "$W/cek-tabel.txt" > "$W/cek-vps.txt" 2> "$W/cek-err.txt" || { cat "$W/cek-err.txt"; die "Ada tabel yang tidak ada di VPS."; }
struct_of src_psql > "$W/struktur-cloud.txt"
struct_of dst_psql > "$W/struktur-vps.txt"

beda=0
printf '\n%-34s %10s %10s  %s\n' "TABEL" "CLOUD" "VPS" "HASIL"
while IFS='|' read -r t a; do
  b=$(awk -F'|' -v t="$t" '$1==t{print $2}' "$W/cek-vps.txt")
  if [ "$a" = "$b" ]; then h="cocok"; else h="BEDA"; beda=$((beda+1)); fi
  printf '%-34s %10s %10s  %s\n' "$t" "$a" "${b:--}" "$h"
done < "$W/cek-cloud.txt"
printf '\n%-20s %-28s %-28s %s\n' "STRUKTUR" "CLOUD" "VPS" "HASIL"
while IFS='|' read -r k a; do
  b=$(awk -F'|' -v k="$k" '$1==k{print $2}' "$W/struktur-vps.txt")
  if [ "$a" = "$b" ]; then h="cocok"; else h="BEDA"; beda=$((beda+1)); fi
  printf '%-20s %-28.28s %-28.28s %s\n' "$k" "$a" "${b:--}" "$h"
done < "$W/struktur-cloud.txt"

if [ -z "${TEST_HOOKS:-}" ]; then
  URL=$(grep '^SUPABASE_PUBLIC_URL=' .env | cut -d= -f2-); ANON=$(grep '^ANON_KEY=' .env | cut -d= -f2-)
  echo
  for p in auth/v1/health "rest/v1/app_settings?select=*&limit=1"; do
    c=$(curl -s -o /dev/null -w '%{http_code}' "$URL/$p" -H "apikey: $ANON" -H "Authorization: Bearer $ANON" || true)
    echo "API $URL/$p -> HTTP $c"; [ "$c" = 200 ] || beda=$((beda+1))
  done
fi

echo
if [ "$beda" = 0 ]; then echo "HASIL: SEMUA COCOK"; else echo "HASIL: $beda BEDA (saat uji coba wajar bila hanya jumlah baris yang sedikit berbeda)"; fi
