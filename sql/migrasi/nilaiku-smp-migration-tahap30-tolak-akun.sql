-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 30: Tolak / Hapus Akun Pendaftar
-- =====================================================================
-- Admin dapat menolak pendaftar (mis. orang luar sekolah) dari menu
-- Kelola Pengguna. Akun dihapus permanen dari Supabase Auth + profilnya.
--
-- Pengaman (semua dicek di database, bukan hanya di aplikasi):
--   * hanya Admin yang boleh menjalankan;
--   * tidak bisa menghapus akun sendiri atau akun Admin;
--   * hanya akun yang NONAKTIF / menunggu persetujuan;
--   * ditolak bila akun pernah diberi penugasan (assignment guru / wali kelas)
--     — akun guru sungguhan cukup dibiarkan nonaktif, riwayatnya tetap utuh.
-- Penghapusan tercatat di Log Aktivitas (trigger profiles dari Tahap 23).
-- SIFAT: ADITIF (fungsi baru). Aman dijalankan ulang.
-- =====================================================================

create or replace function public.admin_reject_user(p_user_id uuid)
returns void
language plpgsql
security definer
set search_path = public, auth
as $$
declare v_role text; v_active boolean; v_name text;
begin
  if not public.is_admin() then
    raise exception 'NILAIKU_ARSIP: Hanya Admin yang dapat menolak/menghapus akun.';
  end if;
  if p_user_id = auth.uid() then
    raise exception 'NILAIKU_ARSIP: Tidak dapat menghapus akun Anda sendiri.';
  end if;
  select role, coalesce(is_active, true), coalesce(name, email) into v_role, v_active, v_name
    from public.profiles where id = p_user_id;
  if not found then
    raise exception 'NILAIKU_ARSIP: Akun tidak ditemukan.';
  end if;
  if v_role = 'admin' then
    raise exception 'NILAIKU_ARSIP: Akun Admin tidak dapat dihapus dari aplikasi.';
  end if;
  if v_active then
    raise exception 'NILAIKU_ARSIP: Hanya akun yang menunggu persetujuan / nonaktif yang dapat ditolak.';
  end if;
  if exists (select 1 from public.teacher_assignments where teacher_id = p_user_id)
     or exists (select 1 from public.homeroom_assignments where teacher_id = p_user_id) then
    raise exception 'NILAIKU_ARSIP: Akun "%" pernah mendapat penugasan mengajar/wali kelas, jadi tidak dihapus. Biarkan nonaktif agar riwayatnya tetap utuh.', v_name;
  end if;
  delete from public.profiles where id = p_user_id;
  delete from auth.users where id = p_user_id;
end $$;

revoke all on function public.admin_reject_user(uuid) from public;
revoke all on function public.admin_reject_user(uuid) from anon;
grant execute on function public.admin_reject_user(uuid) to authenticated;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select proname, prosecdef as security_definer from pg_proc
--  where proname = 'admin_reject_user';
--   -> 1 baris, security_definer = true
