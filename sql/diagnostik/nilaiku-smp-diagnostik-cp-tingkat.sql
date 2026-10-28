-- =====================================================================
-- NilaiKu SMP · Diagnostik (HANYA MEMBACA) · Tingkat CP per mata pelajaran
-- Tidak mengubah apa pun. Jalankan di Supabase SQL Editor.
--
-- Sejak v1.78, CP & TP disaring per tingkat (VII / VIII / IX) berdasarkan isian
-- "Tingkat" pada CP. CP yang tingkatnya kosong dianggap berlaku semua tingkat,
-- sehingga tetap muncul untuk semua guru. Kueri ini menghitung, per mapel,
-- berapa CP yang sudah dan belum diberi tingkat.
-- =====================================================================
select
  s.name                                                        as mata_pelajaran,
  count(*) filter (where upper(trim(coalesce(lo.grade_level,''))) in ('VII','7','KELAS VII'))   as cp_kelas_vii,
  count(*) filter (where upper(trim(coalesce(lo.grade_level,''))) in ('VIII','8','KELAS VIII')) as cp_kelas_viii,
  count(*) filter (where upper(trim(coalesce(lo.grade_level,''))) in ('IX','9','KELAS IX'))     as cp_kelas_ix,
  count(*) filter (where upper(trim(coalesce(lo.grade_level,''))) not in ('VII','7','KELAS VII','VIII','8','KELAS VIII','IX','9','KELAS IX'))
                                                                as cp_tanpa_tingkat,
  count(*)                                                      as total_cp
from public.learning_outcomes lo
join public.subjects s on s.id = lo.subject_id
where not coalesce(lo.is_archived, false)
group by s.name
order by cp_tanpa_tingkat desc, s.name;
-- Bila kolom cp_tanpa_tingkat > 0: buka menu CP & Tujuan Pembelajaran (Admin, Tingkat: Semua tingkat),
-- klik "Ubah CP" pada CP berlabel oranye "Semua tingkat", lalu pilih Tingkat yang sesuai.
