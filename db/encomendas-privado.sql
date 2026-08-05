-- Coral Village Residence — Encomendas: bucket PRIVADO (a foto da etiqueta tem PII).
-- Rode DEPOIS de encomendas-v2.sql. Correção de segurança/LGPD (auditoria A2).
--
-- A foto da etiqueta traz nome do destinatário (e a IA lê nome/rastreio). Deixar
-- o bucket público expõe PII a qualquer um com a URL. Passa a privado + URL assinada.
-- Leitura: portaria/gestão (gerenciam) e o morador da PRÓPRIA unidade
-- (caminho novo = <unidade_id>/arquivo, casando com storage.foldername).

update storage.buckets set public = false where id = 'encomendas';

-- Remove a leitura pública antiga.
drop policy if exists storage_encomendas_ler on storage.objects;

drop policy if exists storage_encomendas_gerir on storage.objects;
create policy storage_encomendas_gerir on storage.objects for all to authenticated
  using (bucket_id = 'encomendas' and meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (bucket_id = 'encomendas' and meu_papel() in ('portaria','supervisor','sindico','subsindico'));

drop policy if exists storage_encomendas_propria on storage.objects;
create policy storage_encomendas_propria on storage.objects for select to authenticated
  using (bucket_id = 'encomendas' and (storage.foldername(name))[1] = minha_unidade()::text);
