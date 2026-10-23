-- =====================================================================
-- NilaiKu SMP · Tahap 39 · Foto Profil Pengguna
-- Sifat: HANYA MENAMBAH (satu tabel baru + policy). Tidak ada DROP TABLE,
--        tidak ada data lama yang diubah atau dihapus. Aman dijalankan ulang.
--
-- Tujuan: setiap pengguna (Admin, Guru, Kepala Sekolah) dapat memasang foto
-- profilnya sendiri dari menu Profil Saya (v1.70).
--
-- Kenapa tabel terpisah (bukan kolom di profiles)?
--   Daftar pengguna (profiles) dimuat di banyak halaman dan dikirim lewat
--   realtime ke semua perangkat. Foto di tabel sendiri hanya diambil saat perlu.
-- Foto disimpan sebagai data gambar JPEG kecil (±256 px, ±10–30 KB),
-- dibatasi maksimal ±200 KB per foto oleh constraint di bawah.
--
-- Catatan: tabel ini sengaja TIDAK diberi trigger Log Aktivitas, karena isi
-- foto akan ikut tersalin ke log dan membuat database cepat penuh.
-- Jalankan SEKALI di Supabase SQL Editor.
-- =====================================================================

-- 1. Tabel (satu baris per pengguna)
create table if not exists public.profile_photos (
  user_id    uuid primary key references public.profiles(id) on delete cascade,
  photo      text not null,
  updated_at timestamptz not null default now(),
  constraint profile_photos_format check (photo like 'data:image/%'),
  constraint profile_photos_size   check (length(photo) <= 200000)
);

-- 2. RLS
alter table public.profile_photos enable row level security;

-- Baca: semua pengguna yang login (agar foto bisa tampil, mis. di daftar pengguna).
drop policy if exists pp_select on public.profile_photos;
create policy pp_select on public.profile_photos for select to authenticated
  using (true);

-- Tulis: hanya foto MILIK SENDIRI.
drop policy if exists pp_own_write on public.profile_photos;
create policy pp_own_write on public.profile_photos for all to authenticated
  using (user_id = auth.uid()) with check (user_id = auth.uid());

-- Admin boleh menghapus/mengganti foto siapa pun (mis. foto tidak pantas).
drop policy if exists pp_admin_write on public.profile_photos;
create policy pp_admin_write on public.profile_photos for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Wajib untuk setiap tabel baru: akun harus aktif.
drop policy if exists require_active_user on public.profile_photos;
create policy require_active_user on public.profile_photos as restrictive for all to authenticated
  using ((select public.is_active_user())) with check ((select public.is_active_user()));

-- Kepala Sekolah: baca semua; menulis HANYA foto miliknya sendiri
-- (sama seperti pengecualian profil sendiri pada Tahap 34).
drop policy if exists kepsek_read on public.profile_photos;
create policy kepsek_read on public.profile_photos for select to authenticated
  using ((select public.is_kepsek()));
drop policy if exists kepsek_no_insert on public.profile_photos;
create policy kepsek_no_insert on public.profile_photos as restrictive for insert to authenticated
  with check ((not (select public.is_kepsek())) or user_id = auth.uid());
drop policy if exists kepsek_no_update on public.profile_photos;
create policy kepsek_no_update on public.profile_photos as restrictive for update to authenticated
  using ((not (select public.is_kepsek())) or user_id = auth.uid())
  with check ((not (select public.is_kepsek())) or user_id = auth.uid());
drop policy if exists kepsek_no_delete on public.profile_photos;
create policy kepsek_no_delete on public.profile_photos as restrictive for delete to authenticated
  using ((not (select public.is_kepsek())) or user_id = auth.uid());

notify pgrst, 'reload schema';

-- =====================================================================
-- VERIFIKASI (hasil dalam SATU tabel)
-- =====================================================================
select * from (
  select 1 as urut, 'tabel ada' as cek, (to_regclass('public.profile_photos') is not null)::text as hasil
  union all
  select 2, 'RLS aktif', (select relrowsecurity::text from pg_class where oid='public.profile_photos'::regclass)
  union all
  select 3, 'policy terpasang', (select count(*) from pg_policies where schemaname='public' and tablename='profile_photos')::text
  union all
  select 4, 'require_active_user', (select count(*) from pg_policies where schemaname='public' and tablename='profile_photos' and policyname='require_active_user')::text
  union all
  select 5, 'policy kepsek', (select count(*) from pg_policies where schemaname='public' and tablename='profile_photos' and policyname like 'kepsek%')::text
  union all
  select 6, 'isi awal (harus 0)', (select count(*) from public.profile_photos)::text
) x order by urut;
-- Harapan: tabel ada = true, RLS aktif = true, policy = 8, require_active_user = 1, policy kepsek = 4, isi awal = 0.
