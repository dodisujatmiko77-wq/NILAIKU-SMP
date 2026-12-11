-- Tahap 40: Wali Kelas boleh MEMBACA (SELECT saja) komponen & item penilaian kelasnya,
-- agar Rapor Digital wali menghitung Nilai Akhir sama dengan Admin (sebelumnya tampil 0).
-- Diagnosa: grade_periods_select = true (sudah terbaca semua); grade_components_select dan
-- grade_component_items_select hanya Admin + guru mapel penugasan.
-- ADDITIVE: hanya CREATE POLICY ... FOR SELECT. Tanpa DROP TABLE, tanpa ubah data, tanpa akses tulis.
-- Kebijakan require_active_user (RESTRICTIVE) dan kepsek_* yang sudah ada tetap berlaku.

drop policy if exists grade_components_wali_select on public.grade_components;
create policy grade_components_wali_select on public.grade_components
  for select to authenticated
  using (exists (select 1 from public.grade_periods gp
    where gp.id = grade_components.grade_period_id
      and public.is_homeroom_teacher(gp.class_id, gp.academic_year_id, gp.semester)));

drop policy if exists grade_component_items_wali_select on public.grade_component_items;
create policy grade_component_items_wali_select on public.grade_component_items
  for select to authenticated
  using (exists (select 1 from public.grade_components gc
    join public.grade_periods gp on gp.id = gc.grade_period_id
    where gc.id = grade_component_items.grade_component_id
      and public.is_homeroom_teacher(gp.class_id, gp.academic_year_id, gp.semester)));

-- VERIFIKASI (read-only):
-- select tablename, policyname, cmd from pg_policies
--  where schemaname='public' and policyname in ('grade_components_wali_select','grade_component_items_wali_select');
