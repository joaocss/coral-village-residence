-- Coral Village Residence — Documentos técnicos: arquivo original (download) +
-- localização do trecho (página) + bucket de Storage privado.
-- Rode no SQL Editor DEPOIS de manutencao-docs.sql.
--
-- Agora além de vetorizar o TEXTO, guardamos o ARQUIVO ORIGINAL (para download e
-- para exibir a imagem do trecho/página) e a PÁGINA de cada trecho, para a IA
-- citar exatamente onde a informação está (planta baixa, manual do proprietário, etc.).

alter table manutencao_docs        add column if not exists arquivo_caminho text;   -- caminho no bucket manutencao-docs
alter table manutencao_docs        add column if not exists mime           text;
alter table manutencao_docs        add column if not exists resumo         text;    -- resumo gerado pela IA
alter table manutencao_docs        add column if not exists campos         jsonb;   -- campos-chave extraídos pela IA [{rotulo,valor}]
alter table manutencao_doc_trechos add column if not exists pagina         int;     -- página/folha de origem do trecho

-- Acrescenta 'planta' (planta baixa) aos tipos aceitos.
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'manutencao_docs'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%tipo%'
  loop
    execute 'alter table manutencao_docs drop constraint ' || quote_ident(c.conname);
  end loop;
  alter table manutencao_docs add constraint manutencao_docs_tipo_check
    check (tipo in ('contrato','licenca','manual','laudo','planta','outro'));
end $$;

-- Busca vetorial agora devolve página + metadados do documento (para citar e baixar).
-- A função já existe (manutencao-docs.sql) com outro retorno; é preciso dropar antes.
drop function if exists buscar_manutencao_docs(vector, int, float);
create or replace function buscar_manutencao_docs(
  consulta_embedding vector(1536), qtd int default 5, limite float default 0.2
) returns table (doc_id bigint, titulo text, conteudo text, pagina int, tipo text, arquivo_caminho text, mime text, similaridade float)
language sql stable as $$
  select t.doc_id, t.titulo, t.conteudo, t.pagina, d.tipo, d.arquivo_caminho, d.mime,
         1 - (t.embedding <=> consulta_embedding) as similaridade
  from manutencao_doc_trechos t
  join manutencao_docs d on d.id = t.doc_id
  where 1 - (t.embedding <=> consulta_embedding) > limite
  order by t.embedding <=> consulta_embedding
  limit qtd;
$$;

-- Bucket privado dos documentos técnicos (download só por quem gerencia manutenção).
insert into storage.buckets (id, name, public) values ('manutencao-docs', 'manutencao-docs', false)
  on conflict (id) do nothing;

-- Helper de permissão (mesma regra das tabelas: superadmin ou papel na config de manutenção).
-- Aplicado às políticas de storage abaixo.
drop policy if exists manut_docs_stor_sel on storage.objects;
create policy manut_docs_stor_sel on storage.objects for select to authenticated
  using (bucket_id = 'manutencao-docs' and (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao))));

drop policy if exists manut_docs_stor_ins on storage.objects;
create policy manut_docs_stor_ins on storage.objects for insert to authenticated
  with check (bucket_id = 'manutencao-docs' and (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao))));

drop policy if exists manut_docs_stor_upd on storage.objects;
create policy manut_docs_stor_upd on storage.objects for update to authenticated
  using (bucket_id = 'manutencao-docs' and (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao))));

drop policy if exists manut_docs_stor_del on storage.objects;
create policy manut_docs_stor_del on storage.objects for delete to authenticated
  using (bucket_id = 'manutencao-docs' and (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao))));
