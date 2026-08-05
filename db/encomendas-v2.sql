-- Coral Village Residence — Encomendas v2: foto do pacote, código de rastreio e quem recebeu.
-- Rode DEPOIS de portaria.sql. Equipara a tela de Entregas ao padrão de mercado (Condfy).

alter table encomendas add column if not exists codigo_rastreio text;
alter table encomendas add column if not exists foto_caminho text;   -- URL pública da foto
alter table encomendas add column if not exists recebido_por text;   -- nome de quem registrou na portaria

-- Bucket PÚBLICO das fotos de encomenda (miniatura na lista, sem URL assinada).
insert into storage.buckets (id, name, public) values ('encomendas', 'encomendas', true)
  on conflict (id) do nothing;

drop policy if exists storage_encomendas_ler on storage.objects;
create policy storage_encomendas_ler on storage.objects for select
  using (bucket_id = 'encomendas');
drop policy if exists storage_encomendas_gerir on storage.objects;
create policy storage_encomendas_gerir on storage.objects for all to authenticated
  using (bucket_id = 'encomendas' and meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (bucket_id = 'encomendas' and meu_papel() in ('portaria','supervisor','sindico','subsindico'));
