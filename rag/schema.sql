-- Coral Assist — schema do banco de vetores (Supabase / Postgres + pgvector).
-- Rode este script uma vez no SQL Editor do Supabase.
-- Dimensão 1536 = modelo OpenAI text-embedding-3-small.

create extension if not exists vector;

create table if not exists documentos (
  id            bigserial primary key,
  conteudo      text        not null,          -- o trecho de texto indexado
  fonte         text        not null,          -- rótulo citável, ex: "Regimento Interno · Art. 262"
  documento     text,                          -- arquivo de origem, ex: "regimento-interno-2025-11-25.pdf"
  nivel_acesso  text        not null default 'publico',  -- publico | morador | gestao | sindico
  criado_em     timestamptz not null default now(),
  embedding     vector(1536) not null
);

-- Busca EXATA (sem índice ANN). Para um corpus pequeno (~800 trechos) a busca
-- exata é instantânea e precisa. O índice ivfflat é aproximado e, com poucas
-- linhas, "erra" (retorna vazio em perguntas válidas). Se o corpus crescer para
-- dezenas de milhares de trechos, reavaliar um índice HNSW.
drop index if exists documentos_embedding_idx;

-- Função consultada pelo backend: retorna os trechos mais próximos da pergunta,
-- restritos aos níveis de acesso que o usuário pode ver. Público (sem login)
-- passa array['publico']; morador/gestão/síndico recebem também os seus níveis.
create or replace function buscar_documentos(
  consulta_embedding vector(1536),
  qtd int default 5,
  limite_similaridade float default 0.0,
  niveis text[] default array['publico']
)
returns table (
  id bigint,
  conteudo text,
  fonte text,
  documento text,
  nivel_acesso text,
  similaridade float
)
language sql stable
as $$
  select
    d.id,
    d.conteudo,
    d.fonte,
    d.documento,
    d.nivel_acesso,
    1 - (d.embedding <=> consulta_embedding) as similaridade
  from documentos d
  where d.nivel_acesso = any(niveis)
    and 1 - (d.embedding <=> consulta_embedding) > limite_similaridade
  order by d.embedding <=> consulta_embedding
  limit qtd;
$$;
