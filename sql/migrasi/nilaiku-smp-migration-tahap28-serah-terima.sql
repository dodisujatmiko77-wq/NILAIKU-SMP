-- =====================================================================
-- NilaiKu SMP — Migrasi Tahap 28: Serah Terima Rapor
-- =====================================================================
-- Bukti rapor sudah dibagikan ke orang tua/wali murid, per siswa per
-- tahun pelajaran + semester.
-- SIFAT: ADITIF (tabel baru). Aman dijalankan ulang.
--
-- Akses:
--   baca  : Admin + Wali Kelas kelas tersebut
--   tulis : Admin + Wali Kelas kelas tersebut
--   (tidak dikunci oleh status rapor — serah terima justru terjadi
--    setelah rapor DISAHKAN)
-- Setiap perubahan otomatis tercatat di Log Aktivitas (trigger Tahap 23).
-- =====================================================================

create table if not exists public.report_handovers (
  id               uuid primary key default gen_random_uuid(),
  academic_year_id uuid not null references public.academic_years(id) on delete cascade,
  semester         text not null,
  class_id         uuid not null references public.classes(id) on delete cascade,
  student_id       uuid not null references public.students(id) on delete cascade,
  handed_at        date not null default current_date,  -- tanggal rapor diterima
  receiver_name    text not null,                       -- nama penerima
  relation         text not null default 'ORANG_TUA',   -- hubungan dengan murid
  notes            text,
  created_at       timestamptz not null default now(),
  updated_at       timestamptz not null default now(),
  recorded_by      uuid references public.profiles(id) on delete set null,
  unique (academic_year_id, semester, student_id)
);
do $$
begin
  if not exists (select 1 from pg_constraint where conname = 'report_handovers_relation_check') then
    alter table public.report_handovers add constraint report_handovers_relation_check
      check (relation in ('AYAH','IBU','ORANG_TUA','WALI','MURID','LAINNYA'));
  end if;
end $$;
create index if not exists report_handovers_ctx_idx on public.report_handovers (academic_year_id, semester, class_id);

alter table public.report_handovers enable row level security;

drop policy if exists report_handovers_select on public.report_handovers;
create policy report_handovers_select on public.report_handovers for select to authenticated
  using (public.is_admin() or public.is_homeroom_teacher(class_id, academic_year_id, semester));

drop policy if exists report_handovers_insert on public.report_handovers;
create policy report_handovers_insert on public.report_handovers for insert to authenticated
  with check (public.is_admin() or public.is_homeroom_teacher(class_id, academic_year_id, semester));

drop policy if exists report_handovers_update on public.report_handovers;
create policy report_handovers_update on public.report_handovers for update to authenticated
  using (public.is_admin() or public.is_homeroom_teacher(class_id, academic_year_id, semester))
  with check (public.is_admin() or public.is_homeroom_teacher(class_id, academic_year_id, semester));

drop policy if exists report_handovers_delete on public.report_handovers;
create policy report_handovers_delete on public.report_handovers for delete to authenticated
  using (public.is_admin() or public.is_homeroom_teacher(class_id, academic_year_id, semester));

-- Log Aktivitas (fungsi log_activity dari Tahap 23)
drop trigger if exists trg_log_activity on public.report_handovers;
create trigger trg_log_activity after insert or update or delete on public.report_handovers
  for each row execute function public.log_activity();

notify pgrst, 'reload schema';

-- ---------------------------------------------------------------------
-- VERIFIKASI (read-only)
-- ---------------------------------------------------------------------
-- select policyname, cmd from pg_policies where tablename='report_handovers' order by 1;
--   -> 4 baris (delete, insert, select, update)
-- select count(*) from information_schema.triggers
--  where event_object_table='report_handovers' and trigger_name='trg_log_activity';
--   -> 3
