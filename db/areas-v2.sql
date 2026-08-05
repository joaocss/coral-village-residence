-- Coral Village Residence — Áreas comuns v2 (foto + critério de reserva).
-- Rode DEPOIS de areas-reservas.sql.
--
-- Foto da área (bucket público 'areas') e critério de reserva por unidade:
--   'varias'       -> a unidade pode ter várias reservas ao mesmo tempo
--   'uma_bloqueia' -> só uma reserva ativa; bloqueia nova enquanto houver reserva futura
--   'intervalo'    -> após reservar, só pode nova depois de `intervalo_dias` dias

alter table areas_comuns add column if not exists foto_caminho text;
alter table areas_comuns add column if not exists criterio_reserva text not null default 'varias';
alter table areas_comuns drop constraint if exists areas_comuns_criterio_check;
alter table areas_comuns add constraint areas_comuns_criterio_check
  check (criterio_reserva in ('varias','uma_bloqueia','intervalo'));
alter table areas_comuns add column if not exists intervalo_dias int;

-- Bucket PÚBLICO das fotos das áreas (para exibir no <img> sem URL assinada).
insert into storage.buckets (id, name, public) values ('areas', 'areas', true)
  on conflict (id) do nothing;

drop policy if exists storage_areas_ler on storage.objects;
create policy storage_areas_ler on storage.objects for select
  using (bucket_id = 'areas');
drop policy if exists storage_areas_gerir on storage.objects;
create policy storage_areas_gerir on storage.objects for all to authenticated
  using (bucket_id = 'areas' and meu_papel() in ('supervisor','sindico','subsindico'))
  with check (bucket_id = 'areas' and meu_papel() in ('supervisor','sindico','subsindico'));
