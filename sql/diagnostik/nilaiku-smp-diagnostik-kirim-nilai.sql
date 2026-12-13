-- NilaiKu SMP — Diagnostik sebelum Tahap 45 (alur Kirim → Terima/Kembalikan nilai)
-- HANYA MEMBACA. Tidak mengubah data apa pun. Jalankan di Supabase Studio (SQL Editor) server VPS.
-- Hasilnya satu tabel; salin/kirim tangkapan layarnya.
select 'kolom grade_periods' as bagian, string_agg(column_name||':'||data_type, ', ' order by ordinal_position) as isi
  from information_schema.columns where table_schema='public' and table_name='grade_periods'
union all
select 'kebijakan '||tablename||' / '||policyname||' ('||cmd||', '||permissive||')',
       coalesce('USING '||qual,'')||coalesce(' CHECK '||with_check,'')
  from pg_policies where schemaname='public'
   and tablename in ('grade_periods','scores','conversions','descriptions','teacher_assignments','profiles','report_status')
union all
select 'fungsi '||p.proname, pg_get_function_identity_arguments(p.oid)
  from pg_proc p join pg_namespace n on n.oid=p.pronamespace
 where n.nspname='public' and p.proname in ('is_admin','is_homeroom_teacher','is_kepsek','is_cetak','is_active_user','require_active_user')
union all
select 'pemicu '||event_object_table||' / '||trigger_name, action_timing||' '||event_manipulation
  from information_schema.triggers where trigger_schema='public'
   and event_object_table in ('grade_periods','scores','conversions','descriptions')
order by 1;
