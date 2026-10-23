-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 18: "Arsip, bukan Hapus" untuk data master
-- =====================================================================
-- SIFAT: ADITIF. Tidak ada DROP TABLE, tidak mengubah foreign key lama,
-- tidak menghapus/mengubah baris data apa pun.
--
-- Isi:
--   A. Kolom arsip (is_archived, archived_at) pada 5 tabel master.
--   B. Trigger BEFORE DELETE ("penjaga hapus") yang MENOLAK penghapusan
--      permanen bila data masih dirujuk oleh data akademik siswa —
--      karena FK lama banyak yang ON DELETE CASCADE (hapus 1 kelas =
--      seluruh nilai, rapor, kehadiran kelas itu ikut terhapus).
--   C. Jalan darurat khusus SQL Editor (bukan dari aplikasi):
--        begin;
--        set local nilaiku.allow_hard_delete = 'on';
--        delete from ... ;
--        commit;
--
-- Aman dijalankan ulang (IF NOT EXISTS / CREATE OR REPLACE / DROP TRIGGER IF EXISTS).
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. Kolom arsip
-- ---------------------------------------------------------------------
alter table public.classes             add column if not exists is_archived boolean not null default false;
alter table public.classes             add column if not exists archived_at timestamptz;
alter table public.subjects            add column if not exists is_archived boolean not null default false;
alter table public.subjects            add column if not exists archived_at timestamptz;
alter table public.extracurriculars    add column if not exists is_archived boolean not null default false;
alter table public.extracurriculars    add column if not exists archived_at timestamptz;
alter table public.learning_outcomes   add column if not exists is_archived boolean not null default false;
alter table public.learning_outcomes   add column if not exists archived_at timestamptz;
alter table public.learning_objectives add column if not exists is_archived boolean not null default false;
alter table public.learning_objectives add column if not exists archived_at timestamptz;

-- ---------------------------------------------------------------------
-- B0. Saklar darurat (hanya bisa dinyalakan lewat SET LOCAL di SQL Editor)
-- ---------------------------------------------------------------------
create or replace function public.nilaiku_hard_delete_allowed()
returns boolean
language sql
stable
as $$
  select coalesce(current_setting('nilaiku.allow_hard_delete', true), '') = 'on';
$$;

-- ---------------------------------------------------------------------
-- B1. Kelas
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_classes()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare refs text[] := '{}';
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from students                 where class_id = old.id) then refs := refs || 'siswa'::text; end if;
  if exists (select 1 from scores                   where class_id = old.id) then refs := refs || 'nilai'::text; end if;
  if exists (select 1 from conversions              where class_id = old.id) then refs := refs || 'konversi'::text; end if;
  if exists (select 1 from descriptions             where class_id = old.id) then refs := refs || 'deskripsi'::text; end if;
  if exists (select 1 from report_status            where class_id = old.id) then refs := refs || 'status rapor'::text; end if;
  if exists (select 1 from student_attendance       where class_id = old.id) then refs := refs || 'kehadiran'::text; end if;
  if exists (select 1 from student_extracurriculars where class_id = old.id) then refs := refs || 'ekstrakurikuler siswa'::text; end if;
  if exists (select 1 from achievements             where class_id = old.id) then refs := refs || 'prestasi'::text; end if;
  if exists (select 1 from homeroom_notes           where class_id = old.id) then refs := refs || 'catatan wali kelas'::text; end if;
  if exists (select 1 from kokurikuler_notes        where class_id = old.id) then refs := refs || 'kokurikuler'::text; end if;
  if exists (select 1 from student_promotions       where class_id = old.id or next_class_id = old.id) then refs := refs || 'kenaikan kelas'::text; end if;
  if cardinality(refs) > 0 then
    raise exception 'NILAIKU_ARSIP: Kelas "%" tidak dapat dihapus permanen karena masih dipakai oleh data: %. Gunakan Arsipkan.',
      coalesce(to_jsonb(old)->>'name', old.id::text), array_to_string(refs, ', ');
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_classes on public.classes;
create trigger trg_guard_delete_classes before delete on public.classes
  for each row execute function public.guard_delete_classes();

-- ---------------------------------------------------------------------
-- B2. Mata Pelajaran
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_subjects()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare refs text[] := '{}';
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from scores            where subject_id = old.id) then refs := refs || 'nilai'::text; end if;
  if exists (select 1 from conversions       where subject_id = old.id) then refs := refs || 'konversi'::text; end if;
  if exists (select 1 from descriptions      where subject_id = old.id) then refs := refs || 'deskripsi'::text; end if;
  if exists (select 1 from learning_outcomes where subject_id = old.id) then refs := refs || 'CP/TP'::text; end if;
  if cardinality(refs) > 0 then
    raise exception 'NILAIKU_ARSIP: Mata pelajaran "%" tidak dapat dihapus permanen karena masih dipakai oleh data: %. Gunakan Arsipkan.',
      coalesce(to_jsonb(old)->>'name', old.id::text), array_to_string(refs, ', ');
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_subjects on public.subjects;
create trigger trg_guard_delete_subjects before delete on public.subjects
  for each row execute function public.guard_delete_subjects();

-- ---------------------------------------------------------------------
-- B3. Tahun Pelajaran (tidak diarsip — tahun nonaktif sudah = arsip)
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_academic_years()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare refs text[] := '{}';
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from scores                   where academic_year_id = old.id) then refs := refs || 'nilai'::text; end if;
  if exists (select 1 from conversions              where academic_year_id = old.id) then refs := refs || 'konversi'::text; end if;
  if exists (select 1 from descriptions             where academic_year_id = old.id) then refs := refs || 'deskripsi'::text; end if;
  if exists (select 1 from report_status            where academic_year_id = old.id) then refs := refs || 'status rapor'::text; end if;
  if exists (select 1 from student_attendance       where academic_year_id = old.id) then refs := refs || 'kehadiran'::text; end if;
  if exists (select 1 from student_extracurriculars where academic_year_id = old.id) then refs := refs || 'ekstrakurikuler siswa'::text; end if;
  if exists (select 1 from achievements             where academic_year_id = old.id) then refs := refs || 'prestasi'::text; end if;
  if exists (select 1 from homeroom_notes           where academic_year_id = old.id) then refs := refs || 'catatan wali kelas'::text; end if;
  if exists (select 1 from kokurikuler_notes        where academic_year_id = old.id) then refs := refs || 'kokurikuler'::text; end if;
  if exists (select 1 from student_promotions       where academic_year_id = old.id) then refs := refs || 'kenaikan kelas'::text; end if;
  if cardinality(refs) > 0 then
    raise exception 'NILAIKU_ARSIP: Tahun Pelajaran "%" tidak dapat dihapus karena sudah memiliki data: %.',
      coalesce(to_jsonb(old)->>'name', old.id::text), array_to_string(refs, ', ');
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_academic_years on public.academic_years;
create trigger trg_guard_delete_academic_years before delete on public.academic_years
  for each row execute function public.guard_delete_academic_years();

-- ---------------------------------------------------------------------
-- B4. Ekstrakurikuler (master)
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_extracurriculars()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from student_extracurriculars where extracurricular_id = old.id) then
    raise exception 'NILAIKU_ARSIP: Kegiatan "%" tidak dapat dihapus permanen karena sudah diikuti siswa (tercatat di rapor). Gunakan Arsipkan.',
      coalesce(to_jsonb(old)->>'name', old.id::text);
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_extracurriculars on public.extracurriculars;
create trigger trg_guard_delete_extracurriculars before delete on public.extracurriculars
  for each row execute function public.guard_delete_extracurriculars();

-- ---------------------------------------------------------------------
-- B5. CP dan TP — ditolak bila TP sudah ditautkan ke item penilaian
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_learning_outcomes()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from learning_objectives lo
               join grade_component_items gci on gci.learning_objective_id = lo.id
              where lo.learning_outcome_id = old.id) then
    raise exception 'NILAIKU_ARSIP: CP ini tidak dapat dihapus permanen karena TP di dalamnya sudah ditautkan ke item penilaian. Gunakan Arsipkan.';
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_learning_outcomes on public.learning_outcomes;
create trigger trg_guard_delete_learning_outcomes before delete on public.learning_outcomes
  for each row execute function public.guard_delete_learning_outcomes();

create or replace function public.guard_delete_learning_objectives()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from grade_component_items where learning_objective_id = old.id) then
    raise exception 'NILAIKU_ARSIP: TP ini tidak dapat dihapus permanen karena sudah ditautkan ke item penilaian. Gunakan Arsipkan.';
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_learning_objectives on public.learning_objectives;
create trigger trg_guard_delete_learning_objectives before delete on public.learning_objectives
  for each row execute function public.guard_delete_learning_objectives();

-- ---------------------------------------------------------------------
-- B6. Komponen & Item Penilaian — ditolak bila sudah ada nilai DAN
--     periodenya LOCKED atau rapor kelas itu sudah DIKUNCI/DISAHKAN.
--     (Saat periode masih OPEN, guru tetap boleh merapikan komponen;
--      aplikasi akan memberi konfirmasi berisi jumlah nilai yang ikut terhapus.)
-- ---------------------------------------------------------------------
create or replace function public.nilaiku_period_frozen(p_grade_period_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from grade_periods gp
     where gp.id = p_grade_period_id
       and ( gp.status = 'LOCKED'
             or exists (select 1 from report_status rs
                         where rs.class_id = gp.class_id
                           and rs.academic_year_id = gp.academic_year_id
                           and rs.semester = gp.semester
                           and rs.status in ('DIKUNCI','DISAHKAN')) )
  );
$$;

create or replace function public.guard_delete_grade_components()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if public.nilaiku_period_frozen(old.grade_period_id)
     and exists (select 1 from grade_component_items gci
                   join scores s on s.grade_component_item_id = gci.id
                  where gci.grade_component_id = old.id) then
    raise exception 'NILAIKU_ARSIP: Komponen "%" tidak dapat dihapus karena sudah berisi nilai dan periode/rapor kelas ini sudah dikunci.',
      coalesce(to_jsonb(old)->>'name', old.id::text);
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_grade_components on public.grade_components;
create trigger trg_guard_delete_grade_components before delete on public.grade_components
  for each row execute function public.guard_delete_grade_components();

create or replace function public.guard_delete_grade_component_items()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare v_period uuid;
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  select gc.grade_period_id into v_period from grade_components gc where gc.id = old.grade_component_id;
  if v_period is not null
     and public.nilaiku_period_frozen(v_period)
     and exists (select 1 from scores where grade_component_item_id = old.id) then
    raise exception 'NILAIKU_ARSIP: Item penilaian "%" tidak dapat dihapus karena sudah berisi nilai dan periode/rapor kelas ini sudah dikunci.',
      coalesce(to_jsonb(old)->>'name', old.id::text);
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_grade_component_items on public.grade_component_items;
create trigger trg_guard_delete_grade_component_items before delete on public.grade_component_items
  for each row execute function public.guard_delete_grade_component_items();

-- ---------------------------------------------------------------------
-- B7. Siswa — melengkapi cek di aplikasi (studentHasAcademicData hanya
--     mengecek 3 tabel; di DB semua tabel akademik ikut CASCADE)
-- ---------------------------------------------------------------------
create or replace function public.guard_delete_students()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare refs text[] := '{}';
begin
  if public.nilaiku_hard_delete_allowed() then return old; end if;
  if exists (select 1 from scores                   where student_id = old.id) then refs := refs || 'nilai'::text; end if;
  if exists (select 1 from conversions              where student_id = old.id) then refs := refs || 'konversi'::text; end if;
  if exists (select 1 from descriptions             where student_id = old.id) then refs := refs || 'deskripsi'::text; end if;
  if exists (select 1 from report_status            where student_id = old.id) then refs := refs || 'status rapor'::text; end if;
  if exists (select 1 from student_attendance       where student_id = old.id) then refs := refs || 'kehadiran'::text; end if;
  if exists (select 1 from student_extracurriculars where student_id = old.id) then refs := refs || 'ekstrakurikuler'::text; end if;
  if exists (select 1 from achievements             where student_id = old.id) then refs := refs || 'prestasi'::text; end if;
  if exists (select 1 from homeroom_notes           where student_id = old.id) then refs := refs || 'catatan wali kelas'::text; end if;
  if exists (select 1 from kokurikuler_notes        where student_id = old.id) then refs := refs || 'kokurikuler'::text; end if;
  if exists (select 1 from student_promotions       where student_id = old.id) then refs := refs || 'kenaikan kelas'::text; end if;
  if cardinality(refs) > 0 then
    raise exception 'NILAIKU_ARSIP: Siswa "%" tidak dapat dihapus permanen karena sudah memiliki data: %. Ubah Status Siswa (Mutasi/Lulus/Keluar).',
      coalesce(to_jsonb(old)->>'name', old.id::text), array_to_string(refs, ', ');
  end if;
  return old;
end $$;

drop trigger if exists trg_guard_delete_students on public.students;
create trigger trg_guard_delete_students before delete on public.students
  for each row execute function public.guard_delete_students();

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only) — jalankan setelah migrasi
-- ---------------------------------------------------------------------
-- select event_object_table as tabel, trigger_name
--   from information_schema.triggers
--  where trigger_schema='public' and trigger_name like 'trg_guard_delete_%'
--  order by 1;
-- -> harus 9 baris.
--
-- select table_name, column_name from information_schema.columns
--  where table_schema='public' and column_name in ('is_archived','archived_at')
--  order by 1,2;
-- -> harus 10 baris.
