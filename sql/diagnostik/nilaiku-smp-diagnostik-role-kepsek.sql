-- =====================================================================
-- NilaiKu SMP — DIAGNOSTIK (READ-ONLY) sebelum menambah role Kepala Sekolah
-- =====================================================================
-- Tidak mengubah apa pun. Jalankan SATU PER SATU dan kirimkan hasilnya.
-- Tujuannya memastikan role baru "kepsek" (hanya memantau) benar-benar
-- tidak bisa menulis data apa pun, sebelum SQL Tahap 34 dibuat.
-- =====================================================================

-- 1) Aturan (constraint) pada tabel profiles — apakah kolom role dibatasi nilainya
select conname, pg_get_constraintdef(oid) as definisi
  from pg_constraint
 where conrelid = 'public.profiles'::regclass;

-- 2) Semua policy yang mengizinkan MENULIS (insert/update/delete/all)
select tablename, policyname, cmd,
       coalesce(qual,'-') as syarat_baris,
       coalesce(with_check,'-') as syarat_tulis
  from pg_policies
 where schemaname = 'public' and cmd <> 'SELECT'
 order by tablename, cmd, policyname;

-- 3) Fungsi & trigger yang membaca/mengatur kolom role
select p.proname as fungsi, pg_get_functiondef(p.oid) as isi
  from pg_proc p
 where p.pronamespace = 'public'::regnamespace
   and pg_get_functiondef(p.oid) ilike '%role%'
 order by 1;
