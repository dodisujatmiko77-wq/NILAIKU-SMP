-- =====================================================================
-- NilaiKu SMP · Tahap 37 · Riwayat Kelas Siswa per Tahun Pelajaran
-- Sifat: HANYA MENAMBAH (tabel baru, fungsi baru, trigger baru, policy baru).
--        Tidak ada DROP TABLE, tidak ada data lama yang diubah atau dihapus.
--
-- Tujuan: daftar siswa per kelas pada tahun pelajaran LAMA tetap utuh walaupun
-- siswa sudah naik kelas (students.class_id hanya menyimpan kelas saat ini).
--
-- Cara kerja:
--   1. Tabel student_class_history: satu baris per (tahun pelajaran, siswa) = kelasnya di tahun itu.
--   2. Isi awal: semua siswa dicatat di kelasnya sekarang untuk tahun pelajaran AKTIF.
--   3. Trigger pada students: setiap siswa baru / pindah kelas, baris tahun AKTIF ikut diperbarui.
--      Tahun yang sudah tidak aktif tidak pernah disentuh lagi (beku).
-- Jalankan SEKALI di Supabase SQL Editor.
-- =====================================================================

-- 1. Tabel
create table if not exists public.student_class_history (
  id               uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete cascade,
  student_id       uuid not null references public.students(id) on delete cascade,
  class_id         uuid not null references public.classes(id) on delete cascade,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  constraint student_class_history_unique unique (academic_year_id, student_id)
);
create index if not exists student_class_history_year_class_idx
  on public.student_class_history (academic_year_id, class_id);

-- 2. RLS
alter table public.student_class_history enable row level security;

-- Baca: siapa pun yang boleh melihat siswanya (mengikuti RLS tabel students).
drop policy if exists sch_select on public.student_class_history;
create policy sch_select on public.student_class_history for select to authenticated
  using (exists (select 1 from public.students s where s.id = student_class_history.student_id));

-- Tulis: hanya Admin (pengisian otomatis lewat trigger SECURITY DEFINER di bawah).
drop policy if exists sch_admin_write on public.student_class_history;
create policy sch_admin_write on public.student_class_history for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- Wajib untuk setiap tabel baru: akun harus aktif.
drop policy if exists require_active_user on public.student_class_history;
create policy require_active_user on public.student_class_history as restrictive for all to authenticated
  using ((select public.is_active_user())) with check ((select public.is_active_user()));

-- Kepala Sekolah: hanya baca.
drop policy if exists kepsek_read on public.student_class_history;
create policy kepsek_read on public.student_class_history for select to authenticated
  using ((select public.is_kepsek()));
drop policy if exists kepsek_no_insert on public.student_class_history;
create policy kepsek_no_insert on public.student_class_history as restrictive for insert to authenticated
  with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_update on public.student_class_history;
create policy kepsek_no_update on public.student_class_history as restrictive for update to authenticated
  using (not (select public.is_kepsek())) with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_delete on public.student_class_history;
create policy kepsek_no_delete on public.student_class_history as restrictive for delete to authenticated
  using (not (select public.is_kepsek()));

-- 3. Trigger: catat kelas siswa untuk tahun pelajaran AKTIF
create or replace function public.record_student_class_history()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  v_year uuid;
begin
  if new.class_id is null then
    return new;
  end if;
  if tg_op = 'UPDATE' and new.class_id is not distinct from old.class_id then
    return new;
  end if;
  select id into v_year from public.academic_years where is_active order by created_at desc limit 1;
  if v_year is null then
    return new;
  end if;
  insert into public.student_class_history (academic_year_id, student_id, class_id)
  values (v_year, new.id, new.class_id)
  on conflict (academic_year_id, student_id)
  do update set class_id = excluded.class_id, updated_at = now();
  return new;
end;
$$;

drop trigger if exists trg_record_student_class_history on public.students;
create trigger trg_record_student_class_history
  after insert or update of class_id on public.students
  for each row execute function public.record_student_class_history();

-- 4. Isi awal: semua siswa di kelasnya sekarang, untuk tahun pelajaran aktif
insert into public.student_class_history (academic_year_id, student_id, class_id)
select y.id, s.id, s.class_id
from public.students s
cross join lateral (select id from public.academic_years where is_active order by created_at desc limit 1) y
where s.class_id is not null
on conflict (academic_year_id, student_id) do nothing;

-- =====================================================================
-- VERIFIKASI (jalankan setelah migrasi; hasil dalam SATU tabel)
-- =====================================================================
select * from (
  select 1 as urut, 'baris riwayat (tahun aktif)' as cek,
         (select count(*) from public.student_class_history h join public.academic_years y on y.id=h.academic_year_id where y.is_active)::text as hasil
  union all
  select 2, 'siswa yang punya kelas', (select count(*) from public.students where class_id is not null)::text
  union all
  select 3, 'policy terpasang', (select count(*) from pg_policies where schemaname='public' and tablename='student_class_history')::text
  union all
  select 4, 'trigger terpasang', (select count(*) from information_schema.triggers where event_object_table='students' and trigger_name='trg_record_student_class_history')::text
  union all
  select 5, 'RLS aktif', (select relrowsecurity::text from pg_class where oid='public.student_class_history'::regclass)
) x order by urut;
-- Harapan: baris 1 = baris 2 (sekitar 841), policy = 7, trigger = 2 (insert & update), RLS aktif = true.
