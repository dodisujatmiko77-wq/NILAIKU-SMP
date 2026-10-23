-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 18b: kolom school_profile yang hilang
-- =====================================================================
-- Sebab: sejak v1_19 form Identitas Sekolah mengirim kolom cover_emblem_url
-- (URL lambang Garuda untuk cover rapor), tetapi migrasi pembuat kolomnya
-- tidak ikut terbawa dari sesi sebelumnya (kasus yang sama dengan
-- report_settings di Tahap 17).
--
-- SIFAT: ADITIF. Semua kolom yang dikirim form ditambahkan dengan
-- IF NOT EXISTS — kolom yang sudah ada TIDAK disentuh, data tidak berubah.
-- Aman dijalankan ulang.
-- =====================================================================

alter table public.school_profile add column if not exists cover_emblem_url text;

-- Jaring pengaman: kolom lain yang juga dikirim form (seharusnya sudah ada
-- dari Tahap 2 & 16; jika sudah ada, baris ini tidak melakukan apa-apa).
alter table public.school_profile add column if not exists nss           text;
alter table public.school_profile add column if not exists village       text;
alter table public.school_profile add column if not exists district      text;
alter table public.school_profile add column if not exists regency       text;
alter table public.school_profile add column if not exists province      text;
alter table public.school_profile add column if not exists postal_code   text;
alter table public.school_profile add column if not exists report_place  text;
alter table public.school_profile add column if not exists ministry_name text;

-- Minta PostgREST memuat ulang schema cache agar kolom baru langsung dikenali.
notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select column_name, data_type from information_schema.columns
--  where table_schema='public' and table_name='school_profile'
--  order by ordinal_position;
-- -> harus memuat cover_emblem_url.
