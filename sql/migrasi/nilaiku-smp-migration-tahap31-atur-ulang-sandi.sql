-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 31: Admin Mengatur Ulang Kata Sandi Guru
-- =====================================================================
-- Cadangan bila guru lupa kata sandi dan email atur-ulang tidak sampai
-- (email bawaan Supabase sangat terbatas). Admin memberi kata sandi
-- sementara dari menu Kelola Pengguna, lalu guru menggantinya sendiri
-- lewat "🔑 Ganti Sandi".
--
-- Pengaman:
--   * hanya Admin yang boleh menjalankan;
--   * tidak untuk akun Admin (termasuk diri sendiri — Admin memakai
--     "🔑 Ganti Sandi" atau "Lupa kata sandi?");
--   * minimal 6 karakter;
--   * kata sandi disimpan ter-hash (bcrypt), tidak pernah dicatat;
--   * sesi lama akun tersebut diakhiri (perangkat lain otomatis keluar);
--   * tercatat di Log Aktivitas (tanpa kata sandinya).
-- SIFAT: ADITIF (fungsi baru). Aman dijalankan ulang.
-- =====================================================================

create extension if not exists pgcrypto with schema extensions;

create or replace function public.admin_set_password(p_user_id uuid, p_password text)
returns void
language plpgsql
security definer
set search_path = public, auth, extensions
as $$
declare v_role text; v_name text; v_admin text;
begin
  if not public.is_admin() then
    raise exception 'NILAIKU_ARSIP: Hanya Admin yang dapat mengatur ulang kata sandi.';
  end if;
  select role, coalesce(name, email) into v_role, v_name from public.profiles where id = p_user_id;
  if not found then
    raise exception 'NILAIKU_ARSIP: Akun tidak ditemukan.';
  end if;
  if v_role = 'admin' then
    raise exception 'NILAIKU_ARSIP: Kata sandi akun Admin tidak dapat diatur ulang dari sini. Gunakan "🔑 Ganti Sandi" atau "Lupa kata sandi?".';
  end if;
  if p_password is null or length(p_password) < 6 then
    raise exception 'NILAIKU_ARSIP: Kata sandi minimal 6 karakter.';
  end if;

  update auth.users
     set encrypted_password = extensions.crypt(p_password, extensions.gen_salt('bf')),
         updated_at = now()
   where id = p_user_id;
  if not found then
    raise exception 'NILAIKU_ARSIP: Akun login tidak ditemukan.';
  end if;

  -- akhiri sesi lama di semua perangkat
  delete from auth.refresh_tokens where user_id = p_user_id::text;
  if to_regclass('auth.sessions') is not null then
    execute 'delete from auth.sessions where user_id = $1' using p_user_id;
  end if;

  select coalesce(nullif(name, ''), email) into v_admin from public.profiles where id = auth.uid();
  insert into public.activity_log (actor_id, actor_name, action, table_name, record_id, new_data)
  values (auth.uid(), v_admin, 'UPDATE', 'kata_sandi', p_user_id::text,
          jsonb_build_object('keterangan', 'Kata sandi diatur ulang oleh Admin', 'akun', v_name));
end $$;

revoke all on function public.admin_set_password(uuid, text) from public;
revoke all on function public.admin_set_password(uuid, text) from anon;
grant execute on function public.admin_set_password(uuid, text) to authenticated;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select proname, prosecdef as security_definer from pg_proc
--  where proname = 'admin_set_password';
--   -> 1 baris, security_definer = true
