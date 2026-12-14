-- NilaiKu SMP — Diagnostik mapel Agama (HANYA MEMBACA, tidak mengubah apa pun)
-- 1) Siswa aktif yang AGAMA-nya belum diisi di Identitas Siswa (mereka tetap tampil di semua mapel agama).
-- 2) Nilai mapel agama yang terisi untuk siswa beragama lain (salah input), per kelas & mapel.
select 'Agama belum diisi' as cek, c.name as kelas, count(*) as jumlah_siswa,
       string_agg(s.name, ', ' order by s.name) as siswa
  from public.students s
  join public.classes c on c.id = s.class_id
  left join public.student_identity si on si.student_id = s.id
 where coalesce(trim(si.religion),'') = ''
 group by c.name
union all
select 'Nilai agama salah input', c.name || ' · ' || sub.name, count(distinct sc.student_id),
       string_agg(distinct st.name || ' (' || si.religion || ')', ', ')
  from public.scores sc
  join public.subjects sub on sub.id = sc.subject_id and sub.participation = 'AGAMA' and sub.religion is not null
  join public.student_identity si on si.student_id = sc.student_id and coalesce(trim(si.religion),'') <> ''
  join public.students st on st.id = sc.student_id
  join public.classes c on c.id = sc.class_id
 where lower(trim(si.religion)) <> lower(trim(sub.religion))
 group by c.name, sub.name
 order by 1, 2;
