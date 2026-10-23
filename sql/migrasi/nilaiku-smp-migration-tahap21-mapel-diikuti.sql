-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 21: Mapel yang Diikuti Murid
-- =====================================================================
-- Dasar: Panduan Pembelajaran & Asesmen 2025 (rapor "diisi mata pelajaran
-- yang diikuti murid") dan Permendikdasmen 13/2025 Lampiran II huruf C
-- (Agama sesuai agama murid; Seni/Prakarya dipilih 1; Koding & KA pilihan).
--
-- SIFAT: ADITIF. Tidak ada DROP TABLE / perubahan data lama.
--   A. subjects.participation ('SEMUA' | 'AGAMA' | 'PILIHAN'), default 'SEMUA'
--      -> semua mapel lama otomatis 'SEMUA', perilaku aplikasi tidak berubah
--         sampai Admin mengatur kategori mapel.
--   B. subjects.religion (khusus mapel AGAMA).
--   C. Tabel student_subjects: siswa yang mengikuti mapel PILIHAN per
--      tahun pelajaran + semester.
-- Aman dijalankan ulang.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A & B. Kategori mapel
-- ---------------------------------------------------------------------
alter table public.subjects add column if not exists participation text not null default 'SEMUA';
alter table public.subjects add column if not exists religion text;

do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'subjects_participation_check') then
    alter table public.subjects add constraint subjects_participation_check
      check (participation in ('SEMUA','AGAMA','PILIHAN'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'subjects_religion_check') then
    alter table public.subjects add constraint subjects_religion_check
      check (religion is null or religion in ('Islam','Kristen','Katolik','Hindu','Buddha','Konghucu','Kepercayaan terhadap Tuhan YME'));
  end if;
end $$;

-- ---------------------------------------------------------------------
-- C. Peserta mapel pilihan
-- ---------------------------------------------------------------------
create table if not exists public.student_subjects (
  id               uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete cascade,
  semester         text not null,
  class_id         uuid not null references public.classes(id) on delete cascade,
  student_id       uuid not null references public.students(id) on delete cascade,
  subject_id       uuid not null references public.subjects(id) on delete cascade,
  created_at       timestamptz not null default now(),
  created_by       uuid references public.profiles(id) on delete set null,
  unique (academic_year_id, semester, student_id, subject_id)
);

create index if not exists student_subjects_ctx_idx
  on public.student_subjects (academic_year_id, semester, class_id);

alter table public.student_subjects enable row level security;

drop policy if exists student_subjects_select on public.student_subjects;
create policy student_subjects_select on public.student_subjects
  for select to authenticated
  using (true);

drop policy if exists student_subjects_insert on public.student_subjects;
create policy student_subjects_insert on public.student_subjects
  for insert to authenticated
  with check (
    public.is_admin()
    or ( public.is_homeroom_teacher(class_id, academic_year_id, semester)
         and not public.is_report_locked(student_id, academic_year_id, semester) )
  );

drop policy if exists student_subjects_delete on public.student_subjects;
create policy student_subjects_delete on public.student_subjects
  for delete to authenticated
  using (
    public.is_admin()
    or ( public.is_homeroom_teacher(class_id, academic_year_id, semester)
         and not public.is_report_locked(student_id, academic_year_id, semester) )
  );
-- (Tidak ada policy UPDATE: baris hanya ditambah/dihapus lewat centang.)

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only) — jalankan setelah migrasi
-- ---------------------------------------------------------------------
-- 1) select column_name, data_type, column_default from information_schema.columns
--     where table_schema='public' and table_name='subjects'
--       and column_name in ('participation','religion');
--    -> 2 baris.
-- 2) select policyname, cmd from pg_policies where tablename='student_subjects' order by 1;
--    -> 3 baris (delete, insert, select).
-- 3) select name, participation, religion from public.subjects order by name;
--    -> semua 'SEMUA'. Kirim hasil query ini juga, supaya kategori tiap mapel
--       bisa dicek bersama sebelum diatur di aplikasi.
