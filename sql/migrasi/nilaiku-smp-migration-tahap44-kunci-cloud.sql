-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 44: KUNCI Supabase Cloud (hanya-baca)
-- =====================================================================
-- Dipakai SAAT MIGRASI FINAL ke VPS, tepat sebelum 02-salin-data.sh dijalankan.
-- Tujuan: tidak ada nilai yang masuk ke Cloud setelah data disalin
--         (mis. guru yang masih membuka tab aplikasi lama). Penyimpanan dari
--         aplikasi lama akan ditolak ("permission denied"), bukan hilang diam-diam.
-- SIFAT: TIDAK menghapus/mengubah data. Hanya mencabut hak INSERT/UPDATE/DELETE
--        peran anon & authenticated pada tabel public. Membaca tetap bisa.
--        Hak sebelum dikunci dicatat di skema migrasi_arsip agar bisa dipulihkan persis.
-- Aman dijalankan ulang (catatan hak tidak ditimpa).
-- =====================================================================
begin;
set local lock_timeout = '8s';
set local statement_timeout = '60s';

create schema if not exists migrasi_arsip;
revoke all on schema migrasi_arsip from anon, authenticated;
create table if not exists migrasi_arsip.hak_tulis_sebelum_kunci as
  select table_name::text, grantee::text, privilege_type::text, now() as dicatat
    from information_schema.role_table_grants
   where table_schema = 'public'
     and grantee in ('anon','authenticated')
     and privilege_type in ('INSERT','UPDATE','DELETE');

revoke insert, update, delete on all tables in schema public from anon, authenticated;

do $$ begin
  raise notice 'DIKUNCI. Hak tulis tercatat: % baris',
    (select count(*) from migrasi_arsip.hak_tulis_sebelum_kunci);
end $$;
commit;

-- ---------------------------------------------------------------------
-- VERIFIKASI (harus 0)
-- ---------------------------------------------------------------------
-- select count(*) from information_schema.role_table_grants
--  where table_schema='public' and grantee in ('anon','authenticated')
--    and privilege_type in ('INSERT','UPDATE','DELETE');
--
-- ---------------------------------------------------------------------
-- PEMBATALAN (hanya bila migrasi DIBATALKAN dan aplikasi kembali ke Cloud)
-- ---------------------------------------------------------------------
-- do $$ declare r record; begin
--   for r in select * from migrasi_arsip.hak_tulis_sebelum_kunci loop
--     execute format('grant %s on public.%I to %I', r.privilege_type, r.table_name, r.grantee);
--   end loop; end $$;
