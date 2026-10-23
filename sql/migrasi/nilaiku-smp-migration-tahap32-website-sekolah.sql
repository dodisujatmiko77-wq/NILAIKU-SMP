-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 32: Website Sekolah
-- =====================================================================
-- Menambah kolom "website" di Identitas Sekolah, untuk ditampilkan pada
-- halaman Identitas Sekolah di Rapor Digital (butir 12. Website).
-- SIFAT: ADITIF (kolom baru, boleh kosong). Data lama tidak berubah.
-- Aman dijalankan ulang.
-- =====================================================================

alter table public.school_profile add column if not exists website text;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select column_name, data_type from information_schema.columns
--  where table_schema='public' and table_name='school_profile' and column_name='website';
--   -> 1 baris: website | text
