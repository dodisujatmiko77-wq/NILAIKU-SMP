-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 33: Tanggal Halaman Keterangan Diri Peserta Didik
-- =====================================================================
-- Halaman "Keterangan Tentang Diri Peserta Didik" mendapat tanggal tanda
-- tangan sendiri, terpisah dari Tanggal Penerbitan Rapor (isi rapor).
-- Disimpan per Tahun Pelajaran + Semester di tabel report_settings,
-- berdampingan dengan issue_date.
-- SIFAT: ADITIF (kolom baru, boleh kosong). Data lama tidak berubah.
-- Aman dijalankan ulang.
-- =====================================================================

alter table public.report_settings add column if not exists identity_date date;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select column_name, data_type from information_schema.columns
--  where table_schema='public' and table_name='report_settings' and column_name='identity_date';
--   -> 1 baris: identity_date | date
