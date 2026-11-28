-- Coral Village Residence: correcoes de seguranca (lote 2).
-- Rode DEPOIS de politicas.sql, documentos-portal.sql e administradora.sql.
-- Idempotente: pode ser reexecutado.

-- Login desativado perde o acesso na hora. O token do Auth continua valido ate
-- expirar, e toda a RLS passa por meu_papel()/minha_unidade(): devolvendo null
-- para perfil inativo, nenhuma politica casa.
create or replace function meu_papel()
returns text language sql stable security definer set search_path = public as $$
  select papel from perfis where id = auth.uid() and ativo;
$$;

create or replace function minha_unidade()
returns bigint language sql stable security definer set search_path = public as $$
  select unidade_id from perfis where id = auth.uid() and ativo;
$$;

-- Arquivo do bucket 'documentos-portal' so e legivel se a linha correspondente
-- em documentos_portal for visivel ao usuario. A subconsulta roda com a RLS de
-- documentos_portal, que ja aplica o alcance (todos, sindico, selecionados).
-- Arquivo sem linha na tabela fica restrito a gestao (politica storage_docs_portal_gerir).
drop policy if exists storage_docs_portal_ler on storage.objects;
create policy storage_docs_portal_ler on storage.objects for select to authenticated
  using (
    bucket_id = 'documentos-portal'
    and meu_papel() is not null
    and exists (select 1 from public.documentos_portal d where d.caminho = storage.objects.name)
  );
