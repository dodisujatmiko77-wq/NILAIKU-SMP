#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Migrasi VPS · Langkah 01: pasang Supabase self-hosted
# Jalankan di VPS (Ubuntu 24.04) sebagai root:
#   bash 01-pasang-supabase.sh  db.domain-anda.com
# Yang dilakukan:
#   1. swap 2 GB (bila belum ada), firewall (hanya 22, 80, 443)
#   2. Docker + Supabase resmi (setup.sh dari github.com/supabase/supabase)
#      dengan SEMUA kunci rahasia dibuat baru & acak
#   3. HTTPS otomatis (Caddy + Let's Encrypt) untuk domain yang diberikan
#   4. Port database/pooler hanya bisa diakses dari dalam VPS
# Aman dijalankan ulang. Tidak menyentuh Supabase Cloud.
# =====================================================================
set -euo pipefail
DOMAIN="${1:-}"
SITE_URL="${SITE_URL:-https://nilaiku-smpn1baradatu.netlify.app}"
UJI_URL="${UJI_URL:-}"            # opsional: situs uji Netlify, mis. https://nilaiku-uji.netlify.app
PROJ=/opt/supabase-project
KIT="$(cd "$(dirname "$0")" && pwd)"
log(){ printf '\n===> %s\n' "$*"; }
die(){ printf '\nGAGAL: %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" = 0 ] || die "Jalankan sebagai root (sudo -i)."
[ -n "$DOMAIN" ] || die "Pakai: bash 01-pasang-supabase.sh db.domain-anda.com"
case "$DOMAIN" in http*|*/*) die "Tulis domain saja tanpa https:// (contoh: db.sekolah.sch.id)";; esac

log "Cek DNS: $DOMAIN harus mengarah ke IP VPS ini"
MYIP=$(curl -4 -fsS https://api.ipify.org || true)
# Tanya DNS internet (bukan /etc/hosts, yang memetakan nama VPS sendiri ke 127.0.1.1)
DNSIP=$(curl -fsS "https://dns.google/resolve?name=$DOMAIN&type=A" 2>/dev/null | grep -o '"data":"[0-9.]*"' | head -1 | cut -d'"' -f4 || true)
echo "IP VPS: ${MYIP:-?}   IP domain: ${DNSIP:-belum ada}"
if [ -z "$DNSIP" ] || [ "$DNSIP" != "$MYIP" ]; then
  echo "PERINGATAN: domain belum mengarah ke VPS ini. HTTPS akan gagal sampai DNS benar."
  read -rp "Tetap lanjut? (ketik YA): " a; [ "$a" = "YA" ] || exit 1
fi

log "Swap 2 GB (penyangga RAM)"
if ! swapon --show | grep -q .; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile >/dev/null && swapon /swapfile
  grep -q '^/swapfile' /etc/fstab || echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

log "Firewall: hanya SSH (22), HTTP (80), HTTPS (443)"
apt-get update -qq && DEBIAN_FRONTEND=noninteractive apt-get install -qq -y ufw curl git jq >/dev/null
ufw allow 22/tcp >/dev/null; ufw allow 80/tcp >/dev/null; ufw allow 443/tcp >/dev/null; ufw allow 443/udp >/dev/null
ufw --force enable >/dev/null; ufw status | head -8

log "Docker + Supabase (versi rilis resmi terbaru)"
if [ ! -f "$PROJ/.env" ]; then
  cd /opt
  curl -fsSL https://raw.githubusercontent.com/supabase/supabase/master/docker/setup.sh -o /opt/supabase-setup.sh
  sh /opt/supabase-setup.sh -y --project-dir supabase-project
fi
cd "$PROJ"
[ -f .env ] || die "Pemasangan Supabase gagal (.env tidak ada)."

setenv(){ # setenv KUNCI NILAI
  if grep -q "^$1=" .env; then sed -i "s|^$1=.*$|$1=$2|" .env; else echo "$1=$2" >> .env; fi; }

log "Konfigurasi NilaiKu"
REDIR="${SITE_URL}/**"; [ -n "$UJI_URL" ] && REDIR="${REDIR},${UJI_URL}/**"
setenv SUPABASE_PUBLIC_URL "https://$DOMAIN"
setenv API_EXTERNAL_URL "https://$DOMAIN/auth/v1"
setenv SITE_URL "$SITE_URL"
setenv ADDITIONAL_REDIRECT_URLS "$REDIR"
setenv PROXY_DOMAIN "$DOMAIN"
setenv DASHBOARD_USERNAME "nilaiku"
setenv ENABLE_EMAIL_SIGNUP "true"
# Akun baru langsung aktif sebagai akun auth, tetapi tetap menunggu persetujuan Admin
# di NilaiKu (Tahap 29). Tidak perlu server email untuk konfirmasi.
setenv ENABLE_EMAIL_AUTOCONFIRM "true"
setenv ENABLE_PHONE_SIGNUP "false"
setenv ENABLE_ANONYMOUS_USERS "false"
setenv PGRST_DB_MAX_ROWS "1000"
setenv STUDIO_DEFAULT_ORGANIZATION "UPT SMPN 1 Baradatu"
setenv STUDIO_DEFAULT_PROJECT "NilaiKu SMP"
grep -q '^POOLER_TENANT_ID=your-tenant-id' .env && setenv POOLER_TENANT_ID "nilaiku"

# Pastikan tidak ada nilai bawaan (contoh) yang tertinggal
for k in POSTGRES_PASSWORD JWT_SECRET DASHBOARD_PASSWORD VAULT_ENC_KEY PG_META_CRYPTO_KEY; do
  v=$(grep "^$k=" .env | cut -d= -f2-)
  case "$v" in ""|your-*|this_password*|*super-secret*) die "$k masih bawaan. Hubungi pendamping.";; esac
done

log "Kompresi gzip/zstd di Caddy (Supabase Cloud juga mengompres; tanpa ini data nilai terkirim mentah)"
CF=volumes/proxy/caddy/Caddyfile
grep -q 'encode zstd gzip' "$CF" || sed -i '0,/^{\$PROXY_DOMAIN} {$/s//{$PROXY_DOMAIN} {\n    encode zstd gzip/' "$CF"
grep -q 'encode zstd gzip' "$CF" || die "Gagal menambah kompresi di $CF"

log "Port database & pooler hanya untuk dalam VPS (Docker melewati ufw)"
cp "$KIT/docker-compose.nilaiku.yml" "$PROJ/docker-compose.nilaiku.yml"
sh run.sh config add caddy >/dev/null 2>&1 || true
sh run.sh config add nilaiku >/dev/null 2>&1 || true
sh run.sh config

log "Menjalankan Supabase (beberapa menit pada percobaan pertama)"
docker compose pull -q
sh run.sh start

log "Status layanan"
docker compose ps --format 'table {{.Service}}\t{{.Status}}'

log "Uji HTTPS"
sleep 5
code=$(curl -s -o /dev/null -w '%{http_code}' "https://$DOMAIN/auth/v1/health" -H "apikey: $(grep '^ANON_KEY=' .env | cut -d= -f2-)" || true)
echo "https://$DOMAIN/auth/v1/health -> HTTP $code (harus 200)"

ANON=$(grep '^ANON_KEY=' .env | cut -d= -f2-)
cat <<MSG

=====================================================================
SELESAI. Kirim 2 baris ini ke pendamping (aman, keduanya memang publik):
  URL      : https://$DOMAIN
  ANON_KEY : $ANON
JANGAN kirim isi .env lainnya (POSTGRES_PASSWORD, SERVICE_ROLE_KEY, JWT_SECRET).
Dashboard Studio : https://$DOMAIN  (user: nilaiku, sandi: lihat dengan
                   'grep DASHBOARD_PASSWORD $PROJ/.env' lalu simpan baik-baik)
Langkah berikutnya: bash $KIT/02-salin-data.sh
=====================================================================
MSG
