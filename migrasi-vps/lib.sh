# Fungsi bersama untuk 02-salin-data.sh dan 03-cek-hasil.sh (di-source, bukan dijalankan).
# SUMBER  = Supabase Cloud lama  -> HANYA DIBACA
# TUJUAN  = Postgres di VPS (container "db")
PROJ=${PROJ:-/opt/supabase-project}
log(){ printf '\n===> %s\n' "$*"; }
die(){ printf '\nGAGAL: %s\n' "$*" >&2; exit 1; }

if [ -n "${TEST_HOOKS:-}" ]; then
  # shellcheck disable=SC1090
  . "$TEST_HOOKS"           # hanya untuk pengujian lokal
else
  cd "$PROJ" 2>/dev/null || die "Folder $PROJ tidak ada. Jalankan 01-pasang-supabase.sh dulu."
  if [ -z "${SRC:-}" ]; then
    echo "Tempel Connection string Supabase LAMA (Dashboard > Connect > Session pooler),"
    echo "contoh: postgresql://postgres.eohwbotugwtdpwbkhjmy:SANDI@aws-1-ap-southeast-1.pooler.supabase.com:5432/postgres"
    read -rsp "Connection string (tidak tampil saat ditempel): " SRC; echo
  fi
  case "$SRC" in postgres://*|postgresql://*) ;; *) die "Connection string harus diawali postgresql://";; esac
  case "$SRC" in *YOUR-PASSWORD*|*\[*\]*) die "Ganti [YOUR-PASSWORD] dengan sandi database Supabase lama.";; esac
  # Jaga koneksi tetap hidup saat menyalin tabel besar (Supabase Cloud bisa memutus koneksi diam)
  case "$SRC" in *keepalives*) ;; *\?*) SRC="$SRC&keepalives=1&keepalives_idle=20&keepalives_interval=10&keepalives_count=6" ;; *) SRC="$SRC?keepalives=1&keepalives_idle=20&keepalives_interval=10&keepalives_count=6" ;; esac
  export SRC
  src_psql(){ docker compose exec -T -e PGURL="$SRC" db bash -c 'exec psql "$PGURL" -X -q -v ON_ERROR_STOP=1 "$@"' _ "$@"; }
  src_dump(){ docker compose exec -T -e PGURL="$SRC" db bash -c 'exec pg_dump "$PGURL" "$@"' _ "$@"; }
  dst_psql(){ docker compose exec -T db psql -X -q -U supabase_admin -d postgres -v ON_ERROR_STOP=1 "$@"; }
fi

# Daftar tabel public pada satu sisi
tables_of(){ "$1" -Atc "select tablename from pg_tables where schemaname='public' order by 1"; }

# Hitung baris tepat per tabel: keluaran "tabel|jumlah"
counts_of(){ # counts_of <fungsi_psql> <file_daftar_tabel>
  local q="" t
  while read -r t; do [ -n "$t" ] || continue
    q="${q}${q:+ union all }select '$t', count(*) from public.\"$t\""
  done < "$2"
  q="${q}${q:+ union all }select '[auth.users]', count(*) from auth.users union all select '[auth.identities]', count(*) from auth.identities"
  "$1" -At -F'|' -c "select * from ($q) x order by 1"
}

# Ringkasan struktur: keluaran "nama|nilai"
struct_of(){
  "$1" -At -F'|' -c "
  select 'kebijakan RLS', count(*)::text from pg_policies where schemaname='public'
  union all select 'tabel ber-RLS', count(*)::text from pg_tables where schemaname='public' and rowsecurity
  union all select 'fungsi public', count(*)::text from pg_proc where pronamespace='public'::regnamespace
  union all select 'trigger public', count(*)::text from pg_trigger t join pg_class c on c.oid=t.tgrelid where c.relnamespace='public'::regnamespace and not t.tgisinternal
  union all select 'trigger auth', count(*)::text from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_proc p on p.oid=t.tgfoid where c.relnamespace='auth'::regnamespace and p.pronamespace='public'::regnamespace and not t.tgisinternal
  union all select 'indeks public', count(*)::text from pg_indexes where schemaname='public'
  union all select 'view public', count(*)::text from pg_views where schemaname='public'
  union all select 'realtime', coalesce(string_agg(tablename,',' order by tablename),'-') from pg_publication_tables where pubname='supabase_realtime' and schemaname='public'
  order by 1"
}
