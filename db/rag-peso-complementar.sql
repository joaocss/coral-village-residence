-- Coral Village Residence — Coral Assist com peso para arquivos complementares.
-- Rode DEPOIS de rag/schema.sql, db/contratos-rag.sql, db/base-conhecimento-ia.sql,
-- db/manutencao-docs.sql e db/seguranca-lote3.sql.
--
-- Complementar = tudo o que entrou depois dos documentos-base (Convenção,
-- Regimento, manuais, cartilha, legislação): fatos curados, comunicados,
-- arquivos da Base de Conhecimento (IA) e documentos de manutenção. Esses
-- arquivos corrigem ou atualizam os documentos-base, então ganham um bônus de
-- similaridade na busca e o prompt manda preferi-los quando houver conflito.

-- 1) Marca de complementar no acervo ingerido por script ---------------------
alter table documentos add column if not exists complementar boolean not null default false;

update documentos
   set complementar = true
 where contrato_id is null
   and documento is not null
   and documento !~ '^(convencao|regimento|manual-|cartilha|legislacao-|tabela-de-garantias)';

-- 2) Nível de acesso nas bases que a gestão alimenta pelo painel --------------
-- Padrão 'gestao': o que já foi subido continua invisível para moradores até a
-- gestão liberar. Moradores só veem o que estiver como 'morador' ou 'publico'.
alter table ia_documentos add column if not exists nivel_acesso text not null default 'gestao';
alter table ia_documentos drop constraint if exists ia_documentos_nivel_check;
alter table ia_documentos add constraint ia_documentos_nivel_check
  check (nivel_acesso in ('publico', 'morador', 'gestao'));

alter table manutencao_docs add column if not exists nivel_acesso text not null default 'gestao';
alter table manutencao_docs drop constraint if exists manutencao_docs_nivel_check;
alter table manutencao_docs add constraint manutencao_docs_nivel_check
  check (nivel_acesso in ('publico', 'morador', 'gestao'));

-- 3) Busca única do Coral Assist ------------------------------------------------
-- Junta acervo, Base de Conhecimento (só a versão ativa, sem excluídos) e
-- documentos de manutenção, filtrando cada um pelo nível de quem pergunta.
-- O corte por similaridade usa o valor real; o bônus só mexe na ordem.
create or replace function buscar_trechos_chat(
  consulta_embedding  vector(1536),
  qtd                 int default 6,
  limite_similaridade float default 0.25,
  niveis              text[] default array['publico'],
  bonus_complementar  float default 0.08
)
returns table (
  fonte        text,
  conteudo     text,
  origem       text,
  complementar boolean,
  similaridade float,
  pontuacao    float
)
language sql stable
set search_path = public, extensions
as $$
  with candidatos as (
    select d.fonte, d.conteudo, 'acervo'::text as origem, d.complementar,
           1 - (d.embedding <=> consulta_embedding) as similaridade
      from documentos d
     where d.nivel_acesso = any(niveis)
    union all
    select t.fonte, t.conteudo, 'base_ia', true,
           1 - (t.embedding <=> consulta_embedding)
      from ia_trechos t
      join ia_documentos x on x.id = t.documento_id
     where t.versao_id = x.id_versao_ativa
       and x.excluido_em is null
       and x.nivel_acesso = any(niveis)
    union all
    select coalesce(t.titulo, m.titulo), t.conteudo, 'manutencao', true,
           1 - (t.embedding <=> consulta_embedding)
      from manutencao_doc_trechos t
      join manutencao_docs m on m.id = t.doc_id
     where m.nivel_acesso = any(niveis)
  )
  select c.fonte, c.conteudo, c.origem, c.complementar, c.similaridade,
         c.similaridade + case when c.complementar then bonus_complementar else 0 end
    from candidatos c
   where c.similaridade > limite_similaridade
   order by 6 desc
   limit qtd;
$$;

-- Só o Worker (service key) chama a busca, como as demais funções de RAG.
revoke execute on function buscar_trechos_chat(vector, int, float, text[], float) from public, anon, authenticated;
grant execute on function buscar_trechos_chat(vector, int, float, text[], float) to service_role;
