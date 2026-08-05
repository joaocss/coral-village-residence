-- Coral Village Residence — Foto do morador (perfil / facial).
-- Rode DEPOIS de cadastro.sql, politicas.sql e integracao-acesso.sql (usa moradores.foto_url).
--
-- Bucket PRIVADO das fotos de morador (foto facial é dado sensível — LGPD).
-- A gestão gerencia; o morador lê a foto da PRÓPRIA unidade (path = <unidade_id>/...).
-- O caminho é guardado em moradores.foto_url; a exibição usa URL assinada.

insert into storage.buckets (id, name, public) values ('moradores-fotos', 'moradores-fotos', false)
  on conflict (id) do nothing;

drop policy if exists storage_moradores_fotos_gestao on storage.objects;
create policy storage_moradores_fotos_gestao on storage.objects for all to authenticated
  using (bucket_id = 'moradores-fotos' and meu_papel() in ('supervisor','sindico','subsindico'))
  with check (bucket_id = 'moradores-fotos' and meu_papel() in ('supervisor','sindico','subsindico'));

drop policy if exists storage_moradores_fotos_propria on storage.objects;
create policy storage_moradores_fotos_propria on storage.objects for select to authenticated
  using (bucket_id = 'moradores-fotos' and (storage.foldername(name))[1] = minha_unidade()::text);
