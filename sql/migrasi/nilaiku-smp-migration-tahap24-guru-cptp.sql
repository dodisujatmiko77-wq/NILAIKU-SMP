-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 24: Guru mapel mengelola CP/TP & tautan item→TP
-- =====================================================================
-- Kondisi sebelumnya (dicek via pg_policies): learning_outcomes,
-- learning_objectives, grade_component_items hanya bisa ditulis Admin.
--
-- SIFAT: ADITIF. Policy Admin lama TIDAK diubah/dihapus; hanya ditambah
-- policy baru untuk guru mapel (policy Postgres bersifat OR / permissive).
--   A. Fungsi is_subject_teacher(subject_id): guru punya assignment mapel itu
--      (tahun/semester mana pun — CP/TP berlaku lintas tahun).
--   B. CP & TP: guru mapel boleh tambah/ubah/hapus untuk mapel yang diajarnya.
--      (Hapus tetap dijaga trigger Tahap 18: ditolak bila TP sudah ditautkan.)
--   C. Item penilaian: guru boleh UPDATE item di kelas+mapel+periode yang
--      diajarnya selama periode belum LOCKED, dan trigger pengaman memastikan
--      guru HANYA mengubah kolom learning_objective_id (bukan nama/urutan/
--      komponen), serta TP yang dipilih harus milik mapel yang sama.
-- Aman dijalankan ulang.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. Fungsi bantu
-- ---------------------------------------------------------------------
create or replace function public.is_subject_teacher(p_subject_id uuid)
returns boolean
language sql
stable
security definer
set search_path = public
as $$
  select exists (
    select 1 from teacher_assignments ta
     where ta.teacher_id = auth.uid() and ta.subject_id = p_subject_id
  );
$$;

create or replace function public.subject_of_learning_outcome(p_lo_id uuid)
returns uuid
language sql
stable
security definer
set search_path = public
as $$
  select subject_id from learning_outcomes where id = p_lo_id;
$$;

-- ---------------------------------------------------------------------
-- B. CP (learning_outcomes) & TP (learning_objectives) untuk guru mapel
-- ---------------------------------------------------------------------
drop policy if exists learning_outcomes_teacher_insert on public.learning_outcomes;
create policy learning_outcomes_teacher_insert on public.learning_outcomes
  for insert to authenticated
  with check (public.is_subject_teacher(subject_id));

drop policy if exists learning_outcomes_teacher_update on public.learning_outcomes;
create policy learning_outcomes_teacher_update on public.learning_outcomes
  for update to authenticated
  using (public.is_subject_teacher(subject_id))
  with check (public.is_subject_teacher(subject_id));

drop policy if exists learning_outcomes_teacher_delete on public.learning_outcomes;
create policy learning_outcomes_teacher_delete on public.learning_outcomes
  for delete to authenticated
  using (public.is_subject_teacher(subject_id));

drop policy if exists learning_objectives_teacher_insert on public.learning_objectives;
create policy learning_objectives_teacher_insert on public.learning_objectives
  for insert to authenticated
  with check (public.is_subject_teacher(public.subject_of_learning_outcome(learning_outcome_id)));

drop policy if exists learning_objectives_teacher_update on public.learning_objectives;
create policy learning_objectives_teacher_update on public.learning_objectives
  for update to authenticated
  using (public.is_subject_teacher(public.subject_of_learning_outcome(learning_outcome_id)))
  with check (public.is_subject_teacher(public.subject_of_learning_outcome(learning_outcome_id)));

drop policy if exists learning_objectives_teacher_delete on public.learning_objectives;
create policy learning_objectives_teacher_delete on public.learning_objectives
  for delete to authenticated
  using (public.is_subject_teacher(public.subject_of_learning_outcome(learning_outcome_id)));

-- ---------------------------------------------------------------------
-- C. Tautan item penilaian -> TP oleh guru mapel
-- ---------------------------------------------------------------------
drop policy if exists grade_component_items_teacher_link on public.grade_component_items;
create policy grade_component_items_teacher_link on public.grade_component_items
  for update to authenticated
  using (exists (
    select 1
      from grade_components gc
      join grade_periods gp on gp.id = gc.grade_period_id
      join teacher_assignments ta on ta.academic_year_id = gp.academic_year_id
                                 and ta.semester = gp.semester
                                 and ta.class_id = gp.class_id
                                 and ta.subject_id = gp.subject_id
     where gc.id = grade_component_items.grade_component_id
       and ta.teacher_id = auth.uid()
       and gp.status <> 'LOCKED'))
  with check (exists (
    select 1
      from grade_components gc
      join grade_periods gp on gp.id = gc.grade_period_id
      join teacher_assignments ta on ta.academic_year_id = gp.academic_year_id
                                 and ta.semester = gp.semester
                                 and ta.class_id = gp.class_id
                                 and ta.subject_id = gp.subject_id
     where gc.id = grade_component_items.grade_component_id
       and ta.teacher_id = auth.uid()
       and gp.status <> 'LOCKED'));

create or replace function public.guard_grade_item_teacher_update()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare v_subject uuid; v_tp_subject uuid;
begin
  if public.is_admin() then return new; end if;
  if new.grade_component_id is distinct from old.grade_component_id
     or new.name is distinct from old.name
     or new.sequence is distinct from old.sequence
     or new.component_id is distinct from old.component_id then
    raise exception 'NILAIKU_ARSIP: Guru mapel hanya dapat mengubah tautan Tujuan Pembelajaran pada item penilaian. Nama, urutan, dan komponen diatur Admin.';
  end if;
  if new.learning_objective_id is not null then
    select gp.subject_id into v_subject
      from grade_components gc join grade_periods gp on gp.id = gc.grade_period_id
     where gc.id = new.grade_component_id;
    select lo.subject_id into v_tp_subject
      from learning_objectives t join learning_outcomes lo on lo.id = t.learning_outcome_id
     where t.id = new.learning_objective_id;
    if v_tp_subject is distinct from v_subject then
      raise exception 'NILAIKU_ARSIP: TP yang dipilih bukan milik mata pelajaran ini.';
    end if;
  end if;
  return new;
end $$;

drop trigger if exists trg_guard_grade_item_teacher_update on public.grade_component_items;
create trigger trg_guard_grade_item_teacher_update before update on public.grade_component_items
  for each row execute function public.guard_grade_item_teacher_update();

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select tablename, policyname, cmd from pg_policies
--  where schemaname='public' and policyname like '%teacher%'
--  order by 1,2;
-- -> 7 baris (3 learning_outcomes, 3 learning_objectives, 1 grade_component_items).
