-- =====================================================================
-- NilaiKu SMP · Hapus CP & TP · TAHAP C: PULIHKAN DARI CADANGAN (hanya bila perlu)
-- Mengembalikan CP, TP, dan tautan item→TP dari cadangan TAHAP B (nilaiku_backup.*_20261028).
-- Aman dijalankan bila guru BELUM menginput CP/TP baru; CP/TP baru yang sudah ada dibiarkan,
-- dan baris cadangan yang id-nya sudah ada dilewati. Satu transaksi.
-- =====================================================================
begin;
insert into public.learning_outcomes    select * from nilaiku_backup.learning_outcomes_20261028   on conflict (id) do nothing;
insert into public.learning_objectives  select * from nilaiku_backup.learning_objectives_20261028 on conflict (id) do nothing;
update public.grade_component_items gci
   set learning_objective_id = b.learning_objective_id
  from nilaiku_backup.item_tp_links_20261028 b
 where gci.id = b.grade_component_item_id
   and gci.learning_objective_id is null
   and exists (select 1 from public.learning_objectives t where t.id = b.learning_objective_id);
commit;

select * from (
  select 1 as urut, 'CP sekarang' as cek, (select count(*) from public.learning_outcomes)::text as hasil
  union all select 2, 'TP sekarang', (select count(*) from public.learning_objectives)::text
  union all select 3, 'Kolom nilai tertaut TP', (select count(*) from public.grade_component_items where learning_objective_id is not null)::text
) x order by urut;
