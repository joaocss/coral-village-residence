-- Coral Assist — schema do banco de vetores (Supabase / Postgres + pgvector).
-- Rode este script uma vez no SQL Editor do Supabase.
-- Dimensão 1536 = modelo OpenAI text-embedding-3-small.

create extension if not exists vector;

create table if not exists documentos (
  id          bigserial primary key,
  conteudo    text        not null,          -- o trecho de texto indexado
  fonte       text        not null,          -- rótulo citável, ex: "Regimento Interno · Art. 262"
  documento   text,                          -- arquivo de origem, ex: "regimento-interno-2025-11-25.pdf"
  criado_em   timestamptz not null default now(),
  embedding   vector(1536) not null
);

-- Índice de similaridade por cosseno.
create index if not exists documentos_embedding_idx
  on documentos using ivfflat (embedding vector_cosine_ops) with (lists = 100);

-- Função consultada pelo backend: retorna os trechos mais próximos da pergunta.
create or replace function buscar_documentos(
  consulta_embedding vector(1536),
  qtd int default 5,
  limite_similaridade float default 0.0
)
returns table (
  id bigint,
  conteudo text,
  fonte text,
  documento text,
  similaridade float
)
language sql stable
as $$
  select
    d.id,
    d.conteudo,
    d.fonte,
    d.documento,
    1 - (d.embedding <=> consulta_embedding) as similaridade
  from documentos d
  where 1 - (d.embedding <=> consulta_embedding) > limite_similaridade
  order by d.embedding <=> consulta_embedding
  limit qtd;
$$;
