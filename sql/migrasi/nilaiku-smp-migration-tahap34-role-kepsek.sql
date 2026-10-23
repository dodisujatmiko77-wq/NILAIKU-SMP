-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 34: Role Kepala Sekolah (HANYA MEMANTAU)
-- =====================================================================
-- Peran baru 'kepsek':
--   * BOLEH MEMBACA seluruh data (semua kelas, mapel, nilai, rapor, log);
--   * TIDAK BOLEH MENULIS apa pun (tambah/ubah/hapus) di tabel mana pun,
--     termasuk bila tanpa sengaja diberi penugasan guru/wali kelas;
--   * satu-satunya pengecualian: memperbarui profil (data PTK) miliknya
--     sendiri — kolom role & is_active tetap dijaga trigger Tahap 16b.
--
-- Hasil diagnostik (18 Okt 2026): semua izin tulis yang ada mensyaratkan
-- Admin / guru penugasan / wali kelas, kecuali audit_log_insert (with check
-- true). Policy RESTRICTIVE di bawah menutup semuanya untuk 'kepsek'.
--
-- SIFAT: ADITIF. Policy lama tidak diubah/dihapus. Constraint role
-- diperluas (admin, guru) -> (admin, guru, kepsek); data lama tetap valid.
-- Aman dijalankan ulang.
-- =====================================================================

-- A. Izinkan nilai role 'kepsek'
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role = any (array['admin'::text, 'guru'::text, 'kepsek'::text]));

-- B. Fungsi pengecek
create or replace function public.is_kepsek()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (select 1 from public.profiles
                  where id = auth.uid() and role = 'kepsek' and coalesce(is_active, true));
$$;

-- C. Policy per tabel ber-RLS
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' and rowsecurity loop
    -- C1. Baca semua (permissive): digabung OR dengan policy baca yang sudah ada
    execute format('drop policy if exists kepsek_read on public.%I', t);
    execute format('create policy kepsek_read on public.%I for select to authenticated using ((select public.is_kepsek()))', t);

    -- C2. Larang menulis (restrictive): digabung AND dengan semua policy tulis yang ada
    execute format('drop policy if exists kepsek_no_insert on public.%I', t);
    execute format('drop policy if exists kepsek_no_update on public.%I', t);
    execute format('drop policy if exists kepsek_no_delete on public.%I', t);
    execute format('create policy kepsek_no_insert on public.%I as restrictive for insert to authenticated with check (not (select public.is_kepsek()))', t);
    if t = 'profiles' then
      execute format('create policy kepsek_no_update on public.%I as restrictive for update to authenticated using ((not (select public.is_kepsek())) or id = auth.uid()) with check ((not (select public.is_kepsek())) or id = auth.uid())', t);
    else
      execute format('create policy kepsek_no_update on public.%I as restrictive for update to authenticated using (not (select public.is_kepsek())) with check (not (select public.is_kepsek()))', t);
    end if;
    execute format('create policy kepsek_no_delete on public.%I as restrictive for delete to authenticated using (not (select public.is_kepsek()))', t);
  end loop;
end $$;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- 1) select pg_get_constraintdef(oid) from pg_constraint where conname='profiles_role_check';
--    -> CHECK ((role = ANY (ARRAY['admin'::text, 'guru'::text, 'kepsek'::text])))
-- 2) select policyname, count(*) from pg_policies
--     where schemaname='public' and policyname like 'kepsek%' group by 1 order by 1;
--    -> 4 baris (kepsek_no_delete, kepsek_no_insert, kepsek_no_update, kepsek_read),
--       masing-masing berjumlah sama dengan jumlah tabel ber-RLS (39)
-- 3) Trigger penjaga kolom role di profiles masih terpasang:
--    select tgname from pg_trigger where tgrelid='public.profiles'::regclass and not tgisinternal order by 1;
--    -> harus ada trigger yang memanggil guard_profile_privileged_columns / prevent_self_role_change
