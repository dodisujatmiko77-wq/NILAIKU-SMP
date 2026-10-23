-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 23
--   A. Tema Kokurikuler per tahun ajaran (Permendikdasmen 13/2025 Pasal 18)
--   B. Opsi pengolahan nilai per periode: Pembobotan / Persentase TP tercapai
--      (Panduan Pembelajaran & Asesmen 2025, 3 opsi pengolahan nilai)
--   C. Log Aktivitas menyeluruh (trigger otomatis, hanya bisa dibaca Admin)
-- =====================================================================
-- SIFAT: ADITIF. Tidak ada DROP TABLE, tidak mengubah/menghapus data lama.
-- Tabel audit_log lama (log konversi) TETAP ada dan tetap dipakai.
-- Aman dijalankan ulang.
-- =====================================================================

-- ---------------------------------------------------------------------
-- A. Tema Kokurikuler
-- ---------------------------------------------------------------------
create table if not exists public.kokurikuler_themes (
  id               uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete cascade,
  grade_level      text,               -- 'VII' | 'VIII' | 'IX' | null = semua tingkat
  name             text not null,
  form             text not null default 'LINTAS_DISIPLIN', -- bentuk kegiatan (Pasal 16 ayat 2)
  description      text,
  sequence         int  not null default 1,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now()
);
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'kokurikuler_themes_form_check') then
    alter table public.kokurikuler_themes add constraint kokurikuler_themes_form_check
      check (form in ('LINTAS_DISIPLIN','TUJUH_KEBIASAAN','LAINNYA'));
  end if;
  if not exists (select 1 from pg_constraint where conname = 'kokurikuler_themes_grade_check') then
    alter table public.kokurikuler_themes add constraint kokurikuler_themes_grade_check
      check (grade_level is null or grade_level in ('VII','VIII','IX'));
  end if;
end $$;
create index if not exists kokurikuler_themes_year_idx on public.kokurikuler_themes (academic_year_id);

alter table public.kokurikuler_themes enable row level security;
drop policy if exists kokurikuler_themes_select on public.kokurikuler_themes;
create policy kokurikuler_themes_select on public.kokurikuler_themes for select to authenticated using (true);
drop policy if exists kokurikuler_themes_write on public.kokurikuler_themes;
create policy kokurikuler_themes_write on public.kokurikuler_themes for all to authenticated
  using (public.is_admin()) with check (public.is_admin());

-- ---------------------------------------------------------------------
-- B. Opsi pengolahan nilai per periode penilaian
--    BOBOT         = rata-rata item per komponen x bobot komponen (cara lama, default)
--    PERSENTASE_TP = jumlah TP tercapai / jumlah TP x 100 (butuh item ditautkan ke TP)
-- ---------------------------------------------------------------------
alter table public.grade_periods add column if not exists processing_method text not null default 'BOBOT';
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'grade_periods_processing_method_check') then
    alter table public.grade_periods add constraint grade_periods_processing_method_check
      check (processing_method in ('BOBOT','PERSENTASE_TP'));
  end if;
end $$;

-- ---------------------------------------------------------------------
-- C. Log Aktivitas
-- ---------------------------------------------------------------------
create table if not exists public.activity_log (
  id               bigint generated always as identity primary key,
  created_at       timestamptz not null default now(),
  actor_id         uuid,
  actor_name       text,
  action           text not null,      -- INSERT | UPDATE | DELETE
  table_name       text not null,
  record_id        text,
  academic_year_id uuid,
  semester         text,
  class_id         uuid,
  subject_id       uuid,
  student_id       uuid,
  old_data         jsonb,              -- UPDATE: hanya kolom yang berubah
  new_data         jsonb
);
create index if not exists activity_log_created_idx on public.activity_log (created_at desc);
create index if not exists activity_log_table_idx   on public.activity_log (table_name, created_at desc);
create index if not exists activity_log_actor_idx   on public.activity_log (actor_id, created_at desc);

alter table public.activity_log enable row level security;
drop policy if exists activity_log_select on public.activity_log;
create policy activity_log_select on public.activity_log for select to authenticated using (public.is_admin());
-- Tidak ada policy INSERT/UPDATE/DELETE: log tidak bisa diubah dari aplikasi;
-- hanya ditulis oleh trigger di bawah (SECURITY DEFINER).

create or replace function public.log_activity()
returns trigger
language plpgsql
security definer
set search_path = public
as $$
declare
  o jsonb := case when tg_op in ('UPDATE','DELETE') then to_jsonb(old) end;
  n jsonb := case when tg_op in ('INSERT','UPDATE') then to_jsonb(new) end;
  src jsonb;
  o_diff jsonb; n_diff jsonb;
  who uuid := auth.uid();
  who_name text;
begin
  begin
    if tg_op = 'UPDATE' then
      select jsonb_object_agg(key, value) into n_diff
        from jsonb_each(n)
       where key not in ('updated_at')
         and (o -> key) is distinct from value;
      if n_diff is null then return null; end if;     -- tidak ada perubahan berarti
      select jsonb_object_agg(key, o -> key) into o_diff from jsonb_object_keys(n_diff) as key;
    else
      o_diff := o; n_diff := n;
    end if;
    src := coalesce(n, o);
    if who is not null then
      select coalesce(nullif(name,''), email) into who_name from profiles where id = who;
    end if;
    insert into activity_log (actor_id, actor_name, action, table_name, record_id,
                              academic_year_id, semester, class_id, subject_id, student_id,
                              old_data, new_data)
    values (who, coalesce(who_name, case when who is null then 'Sistem/SQL Editor' end), tg_op, tg_table_name,
            coalesce(src->>'id', src->>'student_id'),
            nullif(src->>'academic_year_id','')::uuid, src->>'semester',
            nullif(src->>'class_id','')::uuid, nullif(src->>'subject_id','')::uuid,
            case when tg_table_name = 'students' then nullif(src->>'id','')::uuid
                 else nullif(src->>'student_id','')::uuid end,
            o_diff, n_diff);
  exception when others then
    -- Pencatatan log TIDAK BOLEH menggagalkan penyimpanan data pengguna.
    raise warning 'log_activity gagal pada %: %', tg_table_name, sqlerrm;
  end;
  return null;
end $$;

do $$
declare t text;
begin
  foreach t in array array[
    'scores','conversions','descriptions','report_status','student_attendance',
    'student_extracurriculars','achievements','homeroom_notes','kokurikuler_notes',
    'student_promotions','students','student_identity','student_subjects',
    'classes','subjects','extracurriculars','learning_outcomes','learning_objectives',
    'grade_periods','grade_components','grade_component_items',
    'teacher_assignments','homeroom_assignments','academic_years',
    'school_profile','report_settings','subject_kkm','grade_level_subject_kkm',
    'predikat_settings','profiles','kokurikuler_themes'
  ] loop
    if to_regclass('public.'||t) is not null then
      execute format('drop trigger if exists trg_log_activity on public.%I', t);
      execute format('create trigger trg_log_activity after insert or update or delete on public.%I
                      for each row execute function public.log_activity()', t);
    end if;
  end loop;
end $$;

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only) — jalankan setelah migrasi
-- ---------------------------------------------------------------------
-- 1) select count(*) as jumlah_trigger_log from information_schema.triggers
--     where trigger_schema='public' and trigger_name='trg_log_activity';
--    -> 93 (31 tabel x 3 event INSERT/UPDATE/DELETE).
-- 2) select table_name, column_name from information_schema.columns
--     where table_schema='public' and (
--       (table_name='grade_periods' and column_name='processing_method') or
--       (table_name in ('kokurikuler_themes','activity_log') and column_name='id'))
--     order by 1;
--    -> 3 baris.
-- 3) Setelah mengubah satu data apa saja di aplikasi:
--    select created_at, actor_name, action, table_name, new_data
--      from activity_log order by id desc limit 5;
