-- =====================================================================
-- NilaiKu SMP · Diagnostik (HANYA MEMBACA) · Pengaman kunci nilai di database
-- Tidak mengubah apa pun. Jalankan di Supabase SQL Editor, lalu kirimkan
-- seluruh hasil tabelnya.
--
-- Tujuan: memastikan database sendiri menolak penyimpanan nilai / konversi /
-- deskripsi bila periode nilai TERKUNCI atau rapor DIKUNCI, dan melihat
-- indeks unik pada tabel nilai.
-- =====================================================================
select * from (
  -- 1. Policy RLS pada tabel nilai
  select 1 as urut, 'policy' as jenis, tablename as tabel, policyname as nama,
         cmd || case when permissive='RESTRICTIVE' then ' (restrictive)' else '' end as perintah,
         coalesce('USING: '||qual,'') || coalesce('  CHECK: '||with_check,'') as isi
  from pg_policies
  where schemaname='public' and tablename in ('scores','conversions','descriptions')
  union all
  -- 2. Trigger pada tabel nilai
  select 2, 'trigger', event_object_table, trigger_name,
         string_agg(event_manipulation, ',' order by event_manipulation),
         max(action_statement)
  from information_schema.triggers
  where event_object_schema='public' and event_object_table in ('scores','conversions','descriptions')
  group by event_object_table, trigger_name
  union all
  -- 3. Indeks unik pada tabel nilai
  select 3, 'indeks', tablename, indexname, 'UNIQUE', indexdef
  from pg_indexes
  where schemaname='public' and tablename in ('scores','conversions','descriptions') and indexdef ilike '%unique%'
  union all
  -- 4. RLS aktif?
  select 4, 'rls', relname, 'rls aktif', relrowsecurity::text, ''
  from pg_class where oid in ('public.scores'::regclass,'public.conversions'::regclass,'public.descriptions'::regclass)
) x
order by urut, tabel, nama;
