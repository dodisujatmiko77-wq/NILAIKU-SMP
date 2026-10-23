-- NilaiKu SMP · Diagnostik KKTP (Tahap 35, ANALISIS) — versi satu tabel hasil
-- HANYA MEMBACA. Tidak mengubah data apa pun.
-- Supabase SQL Editor hanya menampilkan hasil query terakhir,
-- jadi semua pemeriksaan digabung menjadi SATU tabel hasil.

select * from (
  select 1 as urut, 'kolom' as bagian, table_name::text as tabel,
         column_name || ' : ' || data_type || ' | null=' || is_nullable || ' | default=' || coalesce(column_default,'-') as detail
  from information_schema.columns
  where table_schema='public' and table_name in ('app_settings','grade_level_subject_kkm','subject_kkm')

  union all
  select 2, 'constraint', conrelid::regclass::text, conname || ' : ' || pg_get_constraintdef(oid)
  from pg_constraint
  where conrelid in ('public.app_settings'::regclass,'public.grade_level_subject_kkm'::regclass,'public.subject_kkm'::regclass)

  union all
  select 3, 'policy', tablename::text,
         policyname || ' | ' || permissive || ' | ' || cmd || ' | using=' || coalesce(qual,'-') || ' | check=' || coalesce(with_check,'-')
  from pg_policies
  where schemaname='public' and tablename in ('app_settings','grade_level_subject_kkm','subject_kkm')

  union all
  select 4, 'trigger', event_object_table::text, trigger_name || ' : ' || action_timing || ' ' || event_manipulation
  from information_schema.triggers
  where event_object_schema='public' and event_object_table in ('app_settings','grade_level_subject_kkm','subject_kkm')

  union all
  select 5, 'jumlah baris', 'grade_level_subject_kkm', count(*)::text from public.grade_level_subject_kkm
  union all
  select 5, 'jumlah baris', 'subject_kkm', count(*)::text from public.subject_kkm
) x
order by urut, tabel, detail;
