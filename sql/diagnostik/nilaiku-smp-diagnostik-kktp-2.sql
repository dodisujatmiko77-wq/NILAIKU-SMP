-- NilaiKu SMP · Diagnostik KKTP 2 (Tahap 35, ANALISIS) — nama kelas & tingkat
-- HANYA MEMBACA. Tidak mengubah data apa pun. Hasil dalam SATU tabel.

select * from (
  -- 1. Nama kelas yang ada di database
  select 1 as urut, 'nama kelas' as bagian, '-' as tabel,
         string_agg(name, ', ' order by name) as detail
  from public.classes

  -- 2. Policy yang mencocokkan nama kelas dengan tingkat (pola VII-/VIII-/IX-)
  union all
  select 2, 'policy pola nama', tablename::text,
         policyname || ' | ' || cmd || ' | using=' || coalesce(qual,'-') || ' | check=' || coalesce(with_check,'-')
  from pg_policies
  where schemaname='public'
    and (coalesce(qual,'') ~ 'grade_level' or coalesce(with_check,'') ~ 'grade_level')

  -- 3. Fungsi di schema public yang memakai pola tingkat pada nama kelas
  union all
  select 3, 'fungsi pola nama', p.proname::text, left(regexp_replace(pg_get_functiondef(p.oid), '\s+', ' ', 'g'), 400)
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
  where n.nspname='public' and p.prokind='f'
    and pg_get_functiondef(p.oid) ~ '(VIII|grade_level)'

  -- 4. Policy tabel template Komponen Penilaian
  union all
  select 4, 'policy template', tablename::text,
         policyname || ' | ' || permissive || ' | ' || cmd || ' | using=' || coalesce(qual,'-')
  from pg_policies
  where schemaname='public' and tablename in ('grade_component_templates','grade_component_template_items','grade_component_template_subitems')

  -- 5. Jumlah baris yang bergantung pada tingkat
  union all select 5, 'jumlah baris', 'grade_component_templates', count(*)::text from public.grade_component_templates
  union all select 5, 'jumlah baris', 'grade_components', count(*)::text from public.grade_components
  union all select 5, 'jumlah baris', 'kokurikuler_themes (per tingkat)', count(*)::text from public.kokurikuler_themes where grade_level is not null
  union all select 5, 'jumlah baris', 'learning_outcomes (per tingkat)', count(*)::text from public.learning_outcomes where grade_level is not null
) x
order by urut, tabel, detail;
