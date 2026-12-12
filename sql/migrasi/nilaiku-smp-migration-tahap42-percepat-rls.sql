-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 42: Percepat pemeriksaan akses (RLS)
-- =====================================================================
-- Masalah (diukur 12 Des 2026): kebijakan baca memanggil fungsi di SETIAP BARIS.
--   * scores_select/conversions_select/descriptions_select: is_admin() per baris
--     (Admin membaca 47 rb baris nilai ~1,6 dtk hanya untuk cek izin);
--   * Tahap 40 (wali) & Tahap 41 (petugas cetak): fungsi per baris untuk semua akun.
-- Perbaikan: logika SAMA PERSIS, tetapi bagian yang tidak bergantung pada baris
-- dibungkus "(select ...)" sehingga dihitung SEKALI per query, dan kebijakan
-- wali/cetak diberi penjaga di depan agar akun lain langsung dilewati.
-- SIFAT: hanya mengganti POLICY (drop policy + create policy) dan menambah fungsi.
-- Tidak ada DROP TABLE, tidak ada ubah/hapus data. Siapa boleh membaca apa: TIDAK berubah.
-- Aman dijalankan ulang.
-- =====================================================================

begin;  -- seluruh perubahan dalam satu transaksi: berhasil semua atau tidak sama sekali
-- Bila tabel sedang dipakai, jangan menunggu lama: gagal cepat (lalu ulangi saat sepi), bukan menggantung.
set local lock_timeout = '8s';
set local statement_timeout = '60s';

-- A. Fungsi bantu (SECURITY DEFINER, hasil dihitung sekali per query lewat "(select ...)")
create or replace function public.has_homeroom_assignment()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from public.homeroom_assignments where teacher_id = auth.uid());
$$;

create or replace function public.print_class_ids()
returns uuid[] language sql stable security definer set search_path = public as $$
  select coalesce(array_agg(c.id), '{}'::uuid[])
    from public.classes c
   where public.is_cetak()
     and exists (select 1 from public.print_assignments pa
                  where pa.user_id = auth.uid() and pa.level = public.class_level(c.id));
$$;

create or replace function public.print_student_ids()
returns uuid[] language sql stable security definer set search_path = public as $$
  with k as (select unnest(public.print_class_ids()) as id)
  select coalesce(array_agg(distinct x.sid), '{}'::uuid[]) from (
    select s.id as sid from public.students s where s.class_id in (select id from k)
    union
    select h.student_id from public.student_class_history h where h.class_id in (select id from k)
  ) x;
$$;

-- B. scores / conversions / descriptions: is_admin() & auth.uid() dihitung sekali.
--    Hanya diganti bila isi kebijakan lama SAMA PERSIS dengan yang diharapkan; bila beda -> dilewati (NOTICE).
do $$
declare t text; cur text; expected text;
begin
  foreach t in array array['scores','conversions','descriptions'] loop
    select regexp_replace(qual, '\s+', ' ', 'g') into cur
      from pg_policies where schemaname='public' and tablename=t and policyname=t||'_select' and cmd='SELECT';
    expected := regexp_replace(format(
      '(is_admin() OR (EXISTS ( SELECT 1 FROM teacher_assignments ta WHERE ((ta.teacher_id = auth.uid()) AND (ta.academic_year_id = %1$s.academic_year_id) AND (ta.semester = %1$s.semester) AND (ta.class_id = %1$s.class_id) AND (ta.subject_id = %1$s.subject_id)))) OR is_homeroom_teacher(class_id, academic_year_id, semester))', t), '\s+', ' ', 'g');
    if cur like '%SELECT is_admin() AS is_admin%' then
      raise notice 'SUDAH %_select dioptimalkan sebelumnya -> tidak diubah', t; continue;
    end if;
    if cur is distinct from expected then
      raise notice 'LEWATI %_select: isi kebijakan berbeda dari yang diharapkan -> tidak diubah. Isi sekarang: %', t, cur;
      continue;
    end if;
    execute format('drop policy %I on public.%I', t||'_select', t);
    execute format($p$create policy %1$I on public.%2$I for select to authenticated using (
        (select public.is_admin())
        or exists (select 1 from public.teacher_assignments ta
                    where ta.teacher_id = (select auth.uid())
                      and ta.academic_year_id = %2$I.academic_year_id and ta.semester = %2$I.semester
                      and ta.class_id = %2$I.class_id and ta.subject_id = %2$I.subject_id)
        or public.is_homeroom_teacher(class_id, academic_year_id, semester))$p$,
      t||'_select', t);
    raise notice 'OK %_select diganti', t;
  end loop;
end $$;

-- C. Tahap 40 (wali kelas membaca komponen): penjaga di depan
drop policy if exists grade_components_wali_select on public.grade_components;
create policy grade_components_wali_select on public.grade_components
  for select to authenticated
  using ((select public.has_homeroom_assignment()) and exists (select 1 from public.grade_periods gp
    where gp.id = grade_components.grade_period_id
      and public.is_homeroom_teacher(gp.class_id, gp.academic_year_id, gp.semester)));

drop policy if exists grade_component_items_wali_select on public.grade_component_items;
create policy grade_component_items_wali_select on public.grade_component_items
  for select to authenticated
  using ((select public.has_homeroom_assignment()) and exists (select 1 from public.grade_components gc
    join public.grade_periods gp on gp.id = gc.grade_period_id
    where gc.id = grade_component_items.grade_component_id
      and public.is_homeroom_teacher(gp.class_id, gp.academic_year_id, gp.semester)));

-- D. Tahap 41 (petugas cetak): daftar kelas/murid yang boleh dihitung sekali per query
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
    if to_regclass('public.'||r.tbl) is null then continue; end if;
    execute format('drop policy if exists cetak_read on public.%I', r.tbl);
    if r.kind = 'class' then
      execute format('create policy cetak_read on public.%I for select to authenticated using ((select public.is_cetak()) and class_id = any ((select public.print_class_ids())::uuid[]))', r.tbl);
    else
      execute format('create policy cetak_read on public.%I for select to authenticated using ((select public.is_cetak()) and student_id = any ((select public.print_student_ids())::uuid[]))', r.tbl);
    end if;
  end loop;
end $$;

drop policy if exists cetak_read on public.grade_components;
create policy cetak_read on public.grade_components for select to authenticated
  using ((select public.is_cetak()) and exists (select 1 from public.grade_periods gp
    where gp.id = grade_components.grade_period_id and gp.class_id = any ((select public.print_class_ids())::uuid[])));
drop policy if exists cetak_read on public.grade_component_items;
create policy cetak_read on public.grade_component_items for select to authenticated
  using ((select public.is_cetak()) and exists (select 1 from public.grade_components gc join public.grade_periods gp on gp.id = gc.grade_period_id
    where gc.id = grade_component_items.grade_component_id and gp.class_id = any ((select public.print_class_ids())::uuid[])));
drop policy if exists cetak_read on public.profiles;
create policy cetak_read on public.profiles for select to authenticated
  using ((select public.is_cetak()) and id in (select teacher_id from public.homeroom_assignments
    where class_id = any ((select public.print_class_ids())::uuid[])));

notify pgrst, 'reload schema';

commit;

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- 1) Pastikan 3 kebijakan utama sudah memakai "(SELECT is_admin()":
--    select tablename, policyname, left(regexp_replace(qual,'\s+',' ','g'),120) as awal
--      from pg_policies where schemaname='public' and policyname in ('scores_select','conversions_select','descriptions_select');
--    -> awal: "(( SELECT is_admin() AS is_admin) OR ..."   (bila masih "(is_admin() OR", lihat NOTICE "LEWATI")
-- 2) Ukur ulang (bandingkan dengan 1,58 dtk sebelumnya):
--    begin;
--    select set_config('request.jwt.claims', json_build_object('sub',(select id from public.profiles where role='admin' order by created_at limit 1),'role','authenticated')::text, true);
--    set local role authenticated;
--    explain analyze select id, student_id, class_id from public.scores;
--    rollback;
-- 3) Jumlah kebijakan cetak_read tetap 16:
--    select count(*) from pg_policies where schemaname='public' and policyname='cetak_read';
