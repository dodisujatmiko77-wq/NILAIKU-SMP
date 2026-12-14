-- NilaiKu SMP — Tahap 46: agama siswa terbaca oleh guru mapel (untuk mapel Agama)
-- MASALAH : agama siswa disimpan di student_identity, yang hanya boleh dibaca Admin & wali kelas (RLS).
--           Guru mapel (mis. guru PAI) tidak tahu agama siswa, sehingga aplikasi menampilkan SEMUA siswa
--           di Input Nilai/Beranda mapel agama → kelengkapan tidak bisa 100%, dan nilai bisa terisi untuk
--           siswa beragama lain (lalu ikut muncul di rapornya).
-- SOLUSI  : satu fungsi BACA-SAJA yang hanya mengembalikan (student_id, agama) — bukan identitas lain —
--           untuk siswa di kelas yang diajar/diwalikan pemanggil (tahun mana pun yang ada penugasannya),
--           atau semua siswa bila pemanggil Admin/Kepala Sekolah. Akun nonaktif tidak mendapat apa pun.
--           Tidak ada tabel/kolom/kebijakan yang diubah. Aman dijalankan berulang.

create or replace function public.agama_siswa_saya()
returns table(student_id uuid, religion text)
language sql stable security definer set search_path = public
as $$
  with me as (
    select p.id, p.role from public.profiles p
     where p.id = auth.uid() and coalesce(p.is_active, true)
  ), kelas as (
    select ta.class_id, ta.academic_year_id from public.teacher_assignments ta where ta.teacher_id = (select id from me)
    union
    select ha.class_id, ha.academic_year_id from public.homeroom_assignments ha where ha.teacher_id = (select id from me)
  )
  select si.student_id, si.religion
    from public.student_identity si
   where si.religion is not null
     and exists (select 1 from me)
     and ( exists (select 1 from me where role in ('admin','kepsek'))
        or si.student_id in (select s.id from public.students s where s.class_id in (select class_id from kelas))
        or si.student_id in (select h.student_id from public.student_class_history h
                               join kelas k on k.class_id = h.class_id and k.academic_year_id = h.academic_year_id) );
$$;

revoke all on function public.agama_siswa_saya() from public, anon;
grant execute on function public.agama_siswa_saya() to authenticated;

-- VERIFIKASI (baca-saja): harus muncul 1 baris, security_definer = true
select proname, prosecdef as security_definer
  from pg_proc where proname = 'agama_siswa_saya' and pronamespace = 'public'::regnamespace;
