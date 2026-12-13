-- NilaiKu SMP — Tahap 45a: nama guru mapel untuk halaman Kesiapan Nilai Kelas (v2.1.1+)
-- MASALAH : wali kelas tidak boleh membaca profil guru lain (RLS profiles), sehingga kolom Guru tampil "—".
-- SOLUSI  : satu fungsi BACA-SAJA. Hanya mengembalikan guru pengampu kelas yang diminta, dan HANYA bila
--           pemanggil adalah Admin, Kepala Sekolah, atau wali kelas itu pada tahun & semester tersebut.
--           Tidak ada tabel/kolom/kebijakan yang diubah. Aman dijalankan berulang.
-- Kolom yang dikembalikan: mapel, id guru, nama guru, no. HP (untuk tombol "Ingatkan" WA wali kelas).

create or replace function public.guru_mapel_kelas(p_class uuid, p_year uuid, p_semester text)
returns table(subject_id uuid, teacher_id uuid, name text, phone text)
language sql stable security definer set search_path = public
as $$
  select ta.subject_id, ta.teacher_id, p.name, p.phone
    from public.teacher_assignments ta
    join public.profiles p on p.id = ta.teacher_id
   where ta.class_id = p_class and ta.academic_year_id = p_year and ta.semester = p_semester
     and exists (select 1 from public.profiles me
                  where me.id = auth.uid() and coalesce(me.is_active, true)
                    and (me.role in ('admin','kepsek')
                         or public.is_homeroom_teacher(p_class, p_year, p_semester)));
$$;

revoke all on function public.guru_mapel_kelas(uuid, uuid, text) from public, anon;
grant execute on function public.guru_mapel_kelas(uuid, uuid, text) to authenticated;

-- VERIFIKASI (baca-saja): harus muncul 1 baris, security_definer = true
select proname, prosecdef as security_definer, pg_get_function_identity_arguments(oid) as argumen
  from pg_proc where proname = 'guru_mapel_kelas' and pronamespace = 'public'::regnamespace;
