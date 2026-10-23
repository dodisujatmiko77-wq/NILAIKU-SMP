-- =====================================================================
-- NilaiKu SMP · Tahap 38 · Komponen Penilaian Sekolah
-- Sifat: HANYA MENAMBAH (satu tabel baru + policy + trigger log).
--        Tidak ada DROP TABLE, tidak ada data lama yang diubah atau dihapus.
--
-- Tujuan: sekolah (Admin) menyusun SENDIRI komponen penilaian satu kali
-- (nama komponen, bobot, item), tersimpan di sini, lalu aplikasi menerapkannya
-- ke semua kelas dan mapel. Tabel ini awalnya KOSONG — aplikasi tidak
-- menyiapkan komponen apa pun.
--
-- Isi kolom components (dibuat oleh aplikasi), contoh:
--   [{"name":"Sumatif Lingkup Materi","weight":60,"items":["SLM 1","SLM 2"]},
--    {"name":"Sumatif Akhir Semester","weight":40,"items":["SAS"]}]
-- Jalankan SEKALI di Supabase SQL Editor.
-- =====================================================================

-- 1. Tabel (satu baris saja, id = 1)
create table if not exists public.school_component_scheme (
  id          smallint primary key default 1,
  components  jsonb not null default '[]'::jsonb,
  updated_at  timestamptz not null default now(),
  updated_by  uuid,
  constraint school_component_scheme_single check (id = 1),
  constraint school_component_scheme_array check (jsonb_typeof(components) = 'array')
);

-- 2. RLS
alter table public.school_component_scheme enable row level security;

drop policy if exists scs_select on public.school_component_scheme;
create policy scs_select on public.school_component_scheme for select to authenticated
  using (true);

drop policy if exists scs_admin_write on public.school_component_scheme;
create policy scs_admin_write on public.school_component_scheme for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Wajib untuk setiap tabel baru: akun harus aktif.
drop policy if exists require_active_user on public.school_component_scheme;
create policy require_active_user on public.school_component_scheme as restrictive for all to authenticated
  using ((select public.is_active_user())) with check ((select public.is_active_user()));

-- Kepala Sekolah: hanya baca.
drop policy if exists kepsek_read on public.school_component_scheme;
create policy kepsek_read on public.school_component_scheme for select to authenticated
  using ((select public.is_kepsek()));
drop policy if exists kepsek_no_insert on public.school_component_scheme;
create policy kepsek_no_insert on public.school_component_scheme as restrictive for insert to authenticated
  with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_update on public.school_component_scheme;
create policy kepsek_no_update on public.school_component_scheme as restrictive for update to authenticated
  using (not (select public.is_kepsek())) with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_delete on public.school_component_scheme;
create policy kepsek_no_delete on public.school_component_scheme as restrictive for delete to authenticated
  using (not (select public.is_kepsek()));

-- 3. Log Aktivitas (fungsi log_activity sudah ada sejak Tahap 23)
drop trigger if exists trg_log_activity on public.school_component_scheme;
create trigger trg_log_activity after insert or update or delete on public.school_component_scheme
  for each row execute function public.log_activity();

-- =====================================================================
-- VERIFIKASI (hasil dalam SATU tabel)
-- =====================================================================
select * from (
  select 1 as urut, 'tabel ada' as cek, (to_regclass('public.school_component_scheme') is not null)::text as hasil
  union all
  select 2, 'policy terpasang', (select count(*) from pg_policies where schemaname='public' and tablename='school_component_scheme')::text
  union all
  select 3, 'trigger log', (select count(*) from information_schema.triggers where event_object_table='school_component_scheme' and trigger_name='trg_log_activity')::text
  union all
  select 4, 'RLS aktif', (select relrowsecurity::text from pg_class where oid='public.school_component_scheme'::regclass)
  union all
  select 5, 'isi awal (harus 0)', (select count(*) from public.school_component_scheme)::text
) x order by urut;
-- Harapan: tabel ada = true, policy = 7, trigger log = 3 (insert, update, delete), RLS aktif = true, isi awal = 0.
