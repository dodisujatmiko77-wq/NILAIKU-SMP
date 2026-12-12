-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 43: Ramping-kan daftar tabel Realtime
-- =====================================================================
-- Bukti (pg_stat_statements, 12 Des 2026): query pembaca WAL Realtime
-- ("SELECT wal->>... as type, schema, table ...") = 2,56 juta panggilan,
-- 21.445 detik (~6 jam) CPU — beban terbesar, penyebab CPU ~100% sejak 5 Des.
-- Publikasi supabase_realtime memuat 23 tabel, padahal aplikasi (v2.0.21) hanya
-- mendengarkan 7 tabel master: classes, subjects, students, components,
-- predikat_settings, app_settings, profiles.
-- Tahap ini MENGELUARKAN 16 tabel lain dari publikasi Realtime (terutama scores,
-- descriptions, conversions, audit_log yang berubah ribuan kali per hari).
-- SIFAT: TIDAK menghapus/mengubah data maupun tabel. Hanya daftar pantauan Realtime.
-- Bisa dikembalikan kapan saja (lihat bagian PEMULIHAN di bawah). Aman dijalankan ulang.
-- PENTING: pasang aplikasi v2.0.21 lebih dulu (versi lama masih berlangganan tabel nilai;
-- bila tabel dikeluarkan, versi lama hanya kehilangan pembaruan otomatis, tidak error).
-- =====================================================================
begin;
set local lock_timeout = '8s';
set local statement_timeout = '60s';

do $$
declare t text; n int := 0;
begin
  foreach t in array array[
    'scores','conversions','descriptions','audit_log',
    'achievements','homeroom_notes','kokurikuler_notes','report_status',
    'student_attendance','student_extracurriculars','student_promotions',
    'homeroom_assignments','extracurriculars','learning_objectives','learning_outcomes','school_profile'
  ] loop
    if exists (select 1 from pg_publication_tables where pubname='supabase_realtime' and schemaname='public' and tablename=t) then
      execute format('alter publication supabase_realtime drop table public.%I', t);
      n := n + 1;
      raise notice 'dikeluarkan dari Realtime: %', t;
    end if;
  end loop;
  raise notice 'SELESAI: % tabel dikeluarkan', n;
end $$;

commit;

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select tablename from pg_publication_tables where pubname='supabase_realtime' order by tablename;
-- -> tersisa 7: app_settings, classes, components, predikat_settings, profiles, students, subjects
--
-- Ukur dampak 1-2 hari kemudian (bandingkan baris pertama: 2.564.964 panggilan / 21.445.524 ms):
-- select left(regexp_replace(query,'\s+',' ','g'),90) as query, calls, round(total_exec_time) as total_ms
--   from pg_stat_statements order by total_exec_time desc limit 10;
-- (Opsional, untuk memulai hitungan dari nol: select pg_stat_statements_reset();)
--
-- ---------------------------------------------------------------------
-- PEMULIHAN (hanya bila diperlukan; contoh mengembalikan satu tabel)
-- ---------------------------------------------------------------------
-- alter publication supabase_realtime add table public.scores;
