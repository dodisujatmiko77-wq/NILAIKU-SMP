-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 41: Peran PETUGAS CETAK (per tingkat VII/VIII/IX)
-- =====================================================================
-- Peran baru 'cetak':
--   * HANYA MEMBACA data yang dibutuhkan untuk mencetak rapor;
--   * hanya untuk kelas pada tingkat yang ditugaskan Admin (VII / VIII / IX),
--     tingkat dibaca dari awalan nama kelas (mis. "VII-A", "VIII-3", "IX A");
--   * TIDAK BOLEH menulis apa pun (policy RESTRICTIVE seperti Kepsek);
--   * penugasan tingkat disimpan di tabel baru print_assignments (hanya Admin
--     yang boleh menulis), sehingga petugas tidak bisa menambah tingkatnya sendiri.
-- SIFAT: ADITIF. Tidak ada DROP TABLE, tidak ada ubah/hapus data.
-- Aman dijalankan ulang.
-- =====================================================================

-- A. Izinkan nilai role 'cetak'
alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role = any (array['admin'::text, 'guru'::text, 'kepsek'::text, 'cetak'::text]));

-- B. Tabel penugasan tingkat
create table if not exists public.print_assignments (
  user_id    uuid not null references public.profiles(id) on delete cascade,
  level      text not null check (level in ('VII','VIII','IX')),
  created_at timestamptz not null default now(),
  primary key (user_id, level)
);
alter table public.print_assignments enable row level security;

-- C. Fungsi pengecek (SECURITY DEFINER agar tidak terkena RLS tabel yang dibaca)
create or replace function public.is_cetak()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.profiles
                  where id = auth.uid() and role = 'cetak' and coalesce(is_active, true));
$$;

create or replace function public.class_level(p_class uuid)
returns text language sql stable security definer set search_path = public as $$
  select case
    when upper(btrim(name)) ~ '^VIII([^A-Z]|$)' then 'VIII'
    when upper(btrim(name)) ~ '^VII([^A-Z]|$)'  then 'VII'
    when upper(btrim(name)) ~ '^IX([^A-Z]|$)'   then 'IX'
    else null end
  from public.classes where id = p_class;
$$;

create or replace function public.print_class_ok(p_class uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_cetak() and exists (
    select 1 from public.print_assignments pa
     where pa.user_id = auth.uid() and pa.level = public.class_level(p_class));
$$;

create or replace function public.print_student_ok(p_student uuid)
returns boolean language sql stable security definer set search_path = public as $$
  select public.is_cetak() and (
    exists (select 1 from public.students s where s.id = p_student and public.print_class_ok(s.class_id))
    or exists (select 1 from public.student_class_history h where h.student_id = p_student and public.print_class_ok(h.class_id)));
$$;

-- D. Policy print_assignments: Admin tulis; Admin/pemilik baca
drop policy if exists print_assignments_select on public.print_assignments;
create policy print_assignments_select on public.print_assignments for select to authenticated
  using (public.is_admin() or user_id = auth.uid());
drop policy if exists print_assignments_admin_write on public.print_assignments;
create policy print_assignments_admin_write on public.print_assignments for all to authenticated
  using (public.is_admin()) with check (public.is_admin());
drop policy if exists require_active_user on public.print_assignments;
create policy require_active_user on public.print_assignments as restrictive for all to authenticated
  using ((select public.is_active_user()));
drop policy if exists kepsek_read on public.print_assignments;
create policy kepsek_read on public.print_assignments for select to authenticated using ((select public.is_kepsek()));
drop policy if exists kepsek_no_insert on public.print_assignments;
create policy kepsek_no_insert on public.print_assignments as restrictive for insert to authenticated with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_update on public.print_assignments;
create policy kepsek_no_update on public.print_assignments as restrictive for update to authenticated using (not (select public.is_kepsek())) with check (not (select public.is_kepsek()));
drop policy if exists kepsek_no_delete on public.print_assignments;
create policy kepsek_no_delete on public.print_assignments as restrictive for delete to authenticated using (not (select public.is_kepsek()));

-- E. Policy BACA untuk petugas cetak (permissive, digabung OR dengan policy yang sudah ada)
do $$
declare r record;
begin
  for r in select * from (values
    ('scores','class'), ('conversions','class'), ('descriptions','class'),
    ('student_subjects','class'), ('report_status','class'), ('homeroom_assignments','class'),
    ('student_attendance','student'), ('student_extracurriculars','student'), ('achievements','student'),
    ('homeroom_notes','student'), ('kokurikuler_notes','student'), ('student_promotions','student'),
    ('student_identity','student')
  ) as v(tbl, kind) loop
    if to_regclass('public.'||r.tbl) is null then
      raise notice 'tabel % tidak ada, dilewati', r.tbl; continue;
    end if;
    execute format('drop policy if exists cetak_read on public.%I', r.tbl);
    if r.kind = 'class' then
      execute format('create policy cetak_read on public.%I for select to authenticated using (public.print_class_ok(class_id))', r.tbl);
    else
      execute format('create policy cetak_read on public.%I for select to authenticated using (public.print_student_ok(student_id))', r.tbl);
    end if;
  end loop;
end $$;

drop policy if exists cetak_read on public.grade_components;
create policy cetak_read on public.grade_components for select to authenticated
  using (exists (select 1 from public.grade_periods gp
    where gp.id = grade_components.grade_period_id and public.print_class_ok(gp.class_id)));
drop policy if exists cetak_read on public.grade_component_items;
create policy cetak_read on public.grade_component_items for select to authenticated
  using (exists (select 1 from public.grade_components gc join public.grade_periods gp on gp.id = gc.grade_period_id
    where gc.id = grade_component_items.grade_component_id and public.print_class_ok(gp.class_id)));

-- nama wali kelas pada rapor: hanya wali dari kelas yang boleh dicetak petugas
drop policy if exists cetak_read on public.profiles;
create policy cetak_read on public.profiles for select to authenticated
  using (public.is_cetak() and id in (select teacher_id from public.homeroom_assignments where public.print_class_ok(class_id)));

-- F. Larang menulis untuk 'cetak' di SEMUA tabel ber-RLS (restrictive, seperti Kepsek)
do $$
declare t text;
begin
  for t in select tablename from pg_tables where schemaname = 'public' and rowsecurity loop
    execute format('drop policy if exists cetak_no_insert on public.%I', t);
    execute format('drop policy if exists cetak_no_update on public.%I', t);
    execute format('drop policy if exists cetak_no_delete on public.%I', t);
    execute format('create policy cetak_no_insert on public.%I as restrictive for insert to authenticated with check (not (select public.is_cetak()))', t);
    if t = 'profiles' then
      execute format('create policy cetak_no_update on public.%I as restrictive for update to authenticated using ((not (select public.is_cetak())) or id = auth.uid()) with check ((not (select public.is_cetak())) or id = auth.uid())', t);
    else
      execute format('create policy cetak_no_update on public.%I as restrictive for update to authenticated using (not (select public.is_cetak())) with check (not (select public.is_cetak()))', t);
    end if;
    execute format('create policy cetak_no_delete on public.%I as restrictive for delete to authenticated using (not (select public.is_cetak()))', t);
  end loop;
end $$;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- 1) select pg_get_constraintdef(oid) from pg_constraint where conname='profiles_role_check';
--    -> role = ANY (admin, guru, kepsek, cetak)
-- 2) select policyname, count(*) from pg_policies where schemaname='public'
--     and policyname like 'cetak%' group by 1 order by 1;
--    -> cetak_no_delete/insert/update = jumlah tabel ber-RLS; cetak_read = 16 (15 bila ada tabel yang dilewati)
-- 3) select public.class_level(id) as tingkat, name from public.classes order by name;
--    -> SEMUA kelas harus punya tingkat (VII/VIII/IX); bila ada NULL, nama kelasnya tidak dikenali.
-- 4) select tablename, rowsecurity from pg_tables where tablename='print_assignments';  -> rowsecurity = true
