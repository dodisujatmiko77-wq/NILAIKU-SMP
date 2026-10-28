-- =====================================================================
-- NilaiKu SMP · Hapus CP & TP untuk diinput ulang · TAHAP A: PRATINJAU
-- HANYA MEMBACA — tidak mengubah apa pun. Jalankan dulu, periksa hasilnya,
-- baru jalankan TAHAP B (nilaiku-smp-cptp-hapus-B-eksekusi.sql).
-- =====================================================================
select * from (
  -- 1. Per mata pelajaran
  select 1 as urut, s.name as mata_pelajaran,
         count(distinct lo.id)::text  as cp,
         count(distinct t.id)::text   as tp,
         count(distinct gci.id)::text as kolom_nilai_tertaut_tp,
         count(distinct gp.id) filter (where gp.processing_method = 'PERSENTASE_TP')::text as periode_persentase_tp
  from public.learning_outcomes lo
  join public.subjects s on s.id = lo.subject_id
  left join public.learning_objectives t on t.learning_outcome_id = lo.id
  left join public.grade_component_items gci on gci.learning_objective_id = t.id
  left join public.grade_components gc on gc.id = gci.grade_component_id
  left join public.grade_periods gp on gp.id = gc.grade_period_id
  group by s.name
  union all
  -- 2. Total
  select 2, 'TOTAL',
         (select count(*) from public.learning_outcomes)::text,
         (select count(*) from public.learning_objectives)::text,
         (select count(*) from public.grade_component_items where learning_objective_id is not null)::text,
         (select count(distinct gc.grade_period_id) from public.grade_component_items gci
            join public.grade_components gc on gc.id = gci.grade_component_id
            join public.grade_periods gp on gp.id = gc.grade_period_id
           where gci.learning_objective_id is not null and gp.processing_method = 'PERSENTASE_TP')::text
  union all
  -- 3. Penghalang: tautan TP pada periode TERKUNCI atau rapor kelas DIKUNCI/DISAHKAN
  select 3, 'PENGHALANG (harus 0)',
         '-', '-',
         (select count(*) from public.grade_component_items gci
            join public.grade_components gc on gc.id = gci.grade_component_id
           where gci.learning_objective_id is not null
             and public.nilaiku_period_frozen(gc.grade_period_id))::text,
         '-'
) x order by urut, mata_pelajaran;
-- Catatan:
-- * kolom_nilai_tertaut_tp: kolom nilai (UH 1, SLM 1, …) yang tautan TP-nya akan dilepas. Nilai siswa TIDAK dihapus.
-- * periode_persentase_tp: kelas–mapel yang memakai pengolahan Persentase TP; setelah tautan dilepas,
--   Nilai Akhirnya sementara dihitung dengan Pembobotan sampai guru menautkan TP baru.
-- * PENGHALANG harus 0. Bila > 0, TAHAP B akan berhenti tanpa mengubah apa pun.
