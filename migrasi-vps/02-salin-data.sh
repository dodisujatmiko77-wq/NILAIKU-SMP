#!/usr/bin/env bash
# =====================================================================
# NilaiKu SMP — Migrasi VPS · Langkah 02: salin database Cloud -> VPS
#   bash 02-salin-data.sh
# - Supabase Cloud lama HANYA DIBACA (pg_dump / COPY TO). Tidak ada yang diubah di sana.
# - Database VPS: skema public + akun login DIKOSONGKAN lalu diisi salinan terbaru.
#   Jadi skrip ini boleh dijalankan berkali-kali (uji coba, lalu final).
# - Semua perubahan di VPS dalam SATU transaksi: bila ada galat, VPS kembali seperti semula.
# - Akun login ikut tersalin beserta sandinya (hash), guru cukup login ulang.
# =====================================================================
set -euo pipefail
KIT="$(cd "$(dirname "$0")" && pwd)"
# shellcheck source=lib.sh
. "$KIT/lib.sh"
WORK=${WORK:-/opt/nilaiku-migrasi/$(date +%Y%m%d-%H%M%S)}
mkdir -p "$WORK"; chmod 700 "$WORK" "$(dirname "$WORK")" 2>/dev/null || true

log "1/7 Cek koneksi"
SV=$(src_psql -Atc "show server_version_num") || die "Tidak bisa terhubung ke Supabase lama. Cek connection string/sandi."
DV=$(dst_psql -Atc "show server_version_num") || die "Database VPS belum berjalan (sh run.sh status)."
echo "Versi Postgres  Cloud: $SV   VPS: $DV"
[ $((SV/10000)) -le $((DV/10000)) ] || die "Versi Postgres Cloud lebih baru dari VPS."
dst_psql -Atc "select 1 from auth.users limit 1" >/dev/null || die "Skema auth di VPS belum siap. Tunggu 1 menit lalu ulangi."

echo
echo "PERHATIAN: database di VPS (bukan Cloud) akan DIKOSONGKAN lalu diisi salinan dari Cloud."
if [ -z "${YA:-}" ]; then read -rp "Lanjut? ketik YA: " a; [ "$a" = "YA" ] || exit 1; fi

log "2/7 Inventaris Cloud"
tables_of src_psql > "$WORK/tabel.txt"
echo "Tabel public: $(wc -l < "$WORK/tabel.txt")"
src_psql -Atc "select nspname from pg_namespace where nspname not in ('public','auth','storage','extensions','graphql','graphql_public','realtime','_realtime','supabase_functions','supabase_migrations','pgbouncer','pgsodium','pgsodium_masks','vault','net','cron','_analytics','information_schema','pg_catalog','pg_toast','_supavisor','topology','tiger','tiger_data','pgmq','pgmq_public','supabase_etl','migrasi_arsip') and nspname !~ '^pg_(temp|toast_temp)_' order by 1" > "$WORK/skema-lain.txt"
if [ -s "$WORK/skema-lain.txt" ]; then
  echo "PERINGATAN: ada skema lain di Cloud yang TIDAK ikut disalin: $(paste -sd, "$WORK/skema-lain.txt")"
fi
src_psql -At -F'|' -c "select extname, extnamespace::regnamespace from pg_extension where extname<>'plpgsql' order by 1" > "$WORK/ekstensi.txt"
src_psql -Atc "select pg_get_triggerdef(t.oid) from pg_trigger t join pg_class c on c.oid=t.tgrelid join pg_proc p on p.oid=t.tgfoid where c.relnamespace='auth'::regnamespace and p.pronamespace='public'::regnamespace and not t.tgisinternal" > "$WORK/trigger-auth.txt"
echo "Trigger pada auth: $(wc -l < "$WORK/trigger-auth.txt")"
src_psql -At -F'|' -c "select pubname, tablename from pg_publication_tables where schemaname='public' order by 1,2" > "$WORK/publikasi.txt"
src_psql -Atc "select rolname from pg_roles where rolname !~ '^pg_' order by 1" > "$WORK/peran-cloud.txt"
dst_psql -Atc "select rolname from pg_roles order by 1" > "$WORK/peran-vps.txt"

log "3/7 Salin akun login (auth.users, auth.identities)"
cols(){ "$1" -Atc "select column_name from information_schema.columns where table_schema='auth' and table_name='$2' and is_generated='NEVER' and coalesce(identity_generation,'')<>'ALWAYS' order by ordinal_position"; }
: > "$WORK/auth.copy"
for t in users identities; do
  cols src_psql "$t" > "$WORK/kolom-$t-cloud.txt"; cols dst_psql "$t" > "$WORK/kolom-$t-vps.txt"
  C=$(grep -Fxf "$WORK/kolom-$t-cloud.txt" "$WORK/kolom-$t-vps.txt" | sed 's/.*/"&"/' | paste -sd,)
  LEWAT=$(grep -Fxvf "$WORK/kolom-$t-vps.txt" "$WORK/kolom-$t-cloud.txt" | paste -sd, || true)
  [ -n "$LEWAT" ] && echo "  auth.$t: kolom hanya ada di Cloud (dilewati): $LEWAT"
  [ -n "$C" ] || die "Kolom auth.$t tidak cocok."
  { echo "COPY auth.$t ($C) FROM stdin;"
    for coba in 1 2 3; do src_psql -c "\\copy (select $C from auth.$t) to stdout" > "$WORK/auth-$t.tmp" && break
      [ "$coba" = 3 ] && die "Gagal menyalin auth.$t 3 kali."; sleep 10; done
    cat "$WORK/auth-$t.tmp"
    echo '\.'; } >> "$WORK/auth.copy"
  echo "  auth.$t: $(src_psql -Atc "select count(*) from auth.$t") baris"
done

log "4/7 Salin struktur + data skema public (pg_dump)"
ok=""
for coba in 1 2 3; do
  if src_dump --schema=public --no-owner > "$WORK/public.sql"; then ok=1; break; fi
  echo "  koneksi terputus (percobaan $coba/3), mengulang dalam 20 detik..."; sleep 20
done
[ -n "$ok" ] || die "pg_dump gagal 3 kali. Supabase lama sedang bermasalah; coba lagi beberapa menit kemudian."
sed -i 's/^CREATE SCHEMA public;$/CREATE SCHEMA IF NOT EXISTS public;/' "$WORK/public.sql"
echo "  ukuran: $(du -h "$WORK/public.sql" | cut -f1)"

log "5/7 Menyusun skrip pemulihan"
R="$WORK/pulihkan.sql"
{
  echo "-- dibuat otomatis oleh 02-salin-data.sh"
  echo "set lock_timeout='30s';"
  # Hak akses skema public di VPS (dipakai ulang setelah skema dibuat ulang)
  dst_psql -Atc "
    select format('alter schema public owner to %I;', nspowner::regrole) from pg_namespace where nspname='public'
    union all
    select format('grant %s on schema public to %s;', a.privilege_type, case when a.grantee=0 then 'public' else quote_ident(a.grantee::regrole::text) end)
      from pg_namespace n, aclexplode(n.nspacl) a where n.nspname='public'
    union all
    select format('alter default privileges for role %I in schema public grant %s on %s to %s;', d.defaclrole::regrole, a.privilege_type,
           case d.defaclobjtype when 'r' then 'tables' when 'S' then 'sequences' when 'f' then 'functions' when 'T' then 'types' end,
           case when a.grantee=0 then 'public' else quote_ident(a.grantee::regrole::text) end)
      from pg_default_acl d, aclexplode(d.defaclacl) a
     where d.defaclnamespace='public'::regnamespace and d.defaclobjtype in ('r','S','f','T')" > "$WORK/acl-public.sql"
  echo "drop schema if exists public cascade;"
  echo "create schema public;"
  cat "$WORK/acl-public.sql"
  echo "do \$\$ begin
    if to_regclass('auth.refresh_tokens') is not null then delete from auth.refresh_tokens; end if;
    if to_regclass('auth.sessions') is not null then delete from auth.sessions; end if;
    if to_regclass('auth.mfa_factors') is not null then delete from auth.mfa_factors; end if;
    if to_regclass('auth.one_time_tokens') is not null then delete from auth.one_time_tokens; end if;
    delete from auth.identities; delete from auth.users; end \$\$;"
  # Peran yang dirujuk dump tetapi belum ada di VPS -> dibuat tanpa login (hanya agar GRANT berhasil)
  grep -Fxvf "$WORK/peran-vps.txt" "$WORK/peran-cloud.txt" | while read -r r; do
    grep -qw -- "$r" "$WORK/public.sql" && echo "do \$\$ begin create role \"$r\" nologin; exception when duplicate_object then null; end \$\$;"
  done || true
  # Ekstensi
  while IFS='|' read -r e s; do
    echo "do \$\$ begin create extension if not exists \"$e\" with schema \"$s\"; exception when others then raise notice 'ekstensi $e dilewati: %', sqlerrm; end \$\$;"
  done < "$WORK/ekstensi.txt"
  # Publikasi realtime harus ada sebelum dump (dump bisa berisi ALTER PUBLICATION ... ADD TABLE)
  cut -d'|' -f1 "$WORK/publikasi.txt" | sort -u | while read -r p; do
    echo "do \$\$ begin if not exists (select 1 from pg_publication where pubname='$p') then create publication \"$p\"; end if; end \$\$;"
  done
  echo "set session_replication_role = replica;"
  cat "$WORK/auth.copy"
  cat "$WORK/public.sql"
  echo "set search_path = public, extensions;"
  echo "set session_replication_role = origin;"
  sed -e 's/^CREATE TRIGGER /CREATE OR REPLACE TRIGGER /' -e 's/$/;/' "$WORK/trigger-auth.txt"
  # Keanggotaan publikasi realtime persis seperti Cloud
  while IFS='|' read -r p t; do
    echo "do \$\$ begin if not exists (select 1 from pg_publication_tables where pubname='$p' and schemaname='public' and tablename='$t') then alter publication \"$p\" add table public.\"$t\"; end if; end \$\$;"
  done < "$WORK/publikasi.txt"
  # Pemilik objek = postgres (seperti di Cloud)
  cat <<'SQL'
do $$ declare r record; begin
  for r in select c.oid::regclass as n from pg_class c
            where c.relnamespace='public'::regnamespace and c.relkind in ('p','r','m','v')
              and c.relowner<>'postgres'::regrole and not c.relispartition
              and not exists (select 1 from pg_depend d where d.classid='pg_class'::regclass and d.objid=c.oid and d.deptype='e')
            order by c.relkind loop
    execute format('alter table %s owner to postgres', r.n); end loop;
  for r in select c.oid::regclass as n from pg_class c
            where c.relnamespace='public'::regnamespace and c.relkind='S' and c.relowner<>'postgres'::regrole
              and not exists (select 1 from pg_depend d where d.classid='pg_class'::regclass and d.objid=c.oid and d.deptype in ('a','i','e')) loop
    execute format('alter sequence %s owner to postgres', r.n); end loop;
  for r in select p.oid::regprocedure as n from pg_proc p
            where p.pronamespace='public'::regnamespace and p.proowner<>'postgres'::regrole
              and not exists (select 1 from pg_depend d where d.classid='pg_proc'::regclass and d.objid=p.oid and d.deptype='e') loop
    execute format('alter routine %s owner to postgres', r.n); end loop;
  for r in select t.oid::regtype as n from pg_type t
            where t.typnamespace='public'::regnamespace and t.typowner<>'postgres'::regrole and t.typtype in ('e','d','c','r')
              and (t.typrelid=0 or (select relkind from pg_class where oid=t.typrelid)='c')
              and not exists (select 1 from pg_depend d where d.classid='pg_type'::regclass and d.objid=t.oid and d.deptype='e') loop
    execute format('alter type %s owner to postgres', r.n); end loop;
end $$;
SQL
} > "$R"
echo "  $(wc -l < "$R") baris"

log "6/7 Memulihkan ke VPS (satu transaksi)"
if ! dst_psql --single-transaction < "$R" > "$WORK/pulihkan.log" 2>&1; then
  tail -20 "$WORK/pulihkan.log"
  die "Pemulihan dibatalkan, database VPS tidak berubah. Kirim 20 baris di atas ke pendamping."
fi
grep -i "notice\|warning" "$WORK/pulihkan.log" | head -5 || true
dst_psql -c "notify pgrst, 'reload schema';" >/dev/null
[ -z "${TEST_HOOKS:-}" ] && { docker compose restart rest realtime >/dev/null 2>&1 || true; }
echo "  berhasil"

log "7/7 Pengecekan otomatis"
SRC="${SRC:-}" bash "$KIT/03-cek-hasil.sh" "$WORK"
echo
echo "Berkas kerja (berisi data murid, JANGAN dibagikan): $WORK"
