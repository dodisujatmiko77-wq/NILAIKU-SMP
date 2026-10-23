-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 29: Persetujuan Akun oleh Admin
-- =====================================================================
-- Tujuan: pendaftaran tetap terbuka, tetapi akun baru BELUM AKTIF sampai
-- disetujui Admin, dan database menolak akses data dari akun yang tidak aktif.
--
-- SIFAT: ADITIF. Policy lama TIDAK diubah/dihapus.
--   A. is_active_user(): akun yang sedang login aktif?
--      (profil lama dengan is_active NULL dianggap aktif — tidak ada guru lama
--       yang tiba-tiba terkunci)
--   B. Trigger: profil BARU otomatis nonaktif (menunggu persetujuan), kecuali
--      Admin atau bila belum ada satu pun Admin aktif (pengaman instalasi baru).
--   C. Policy RESTRICTIVE "require_active_user" di setiap tabel ber-RLS:
--      Postgres menggabungkannya dengan AND ke semua policy lama, sehingga akun
--      nonaktif tidak bisa membaca/menulis apa pun. Pengecualian tabel
--      profiles: akun nonaktif tetap boleh membaca & melengkapi profilnya
--      sendiri (role & is_active tetap dijaga trigger Tahap 16b).
-- Aman dijalankan ulang.
-- =====================================================================

-- A. Fungsi akun aktif
create or replace function public.is_active_user()
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select coalesce((select coalesce(p.is_active, true) from profiles p where p.id = auth.uid()), false);
$$;

-- B. Profil baru menunggu persetujuan
create or replace function public.profiles_pending_approval()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if new.role = 'admin'
     or not exists (select 1 from profiles where role = 'admin' and coalesce(is_active, true)) then
    new.is_active := true;
  else
    new.is_active := false;
  end if;
  return new;
end $$;

-- Nama diawali "zz_" agar berjalan SETELAH trigger BEFORE INSERT lain di profiles
-- (urutan trigger Postgres = urutan abjad nama), mis. penentu Admin pertama.
drop trigger if exists zz_profiles_pending_approval on public.profiles;
create trigger zz_profiles_pending_approval before insert on public.profiles
  for each row execute function public.profiles_pending_approval();

-- C. Policy restriktif di semua tabel public yang RLS-nya aktif
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' and rowsecurity loop
    execute format('drop policy if exists require_active_user on public.%I', t);
    if t = 'profiles' then
      execute format($p$create policy require_active_user on public.%I as restrictive for all to authenticated
        using ((select public.is_active_user()) or id = auth.uid())
        with check ((select public.is_active_user()) or id = auth.uid())$p$, t);
    else
      execute format($p$create policy require_active_user on public.%I as restrictive for all to authenticated
        using ((select public.is_active_user()))
        with check ((select public.is_active_user()))$p$, t);
    end if;
  end loop;
end $$;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- 1) Jumlah tabel yang sudah dijaga:
--    select count(*) as tabel_dijaga from pg_policies
--     where schemaname='public' and policyname='require_active_user';
-- 2) PENTING — tabel public yang RLS-nya MATI (policy apa pun tidak berlaku di sana):
--    select tablename from pg_tables where schemaname='public' and not rowsecurity order by 1;
--    -> idealnya 0 baris. Bila ada, kirimkan daftarnya.
-- 3) Akun yang saat ini nonaktif / menunggu persetujuan:
--    select name, email, role, is_active from profiles where is_active = false order by created_at;
