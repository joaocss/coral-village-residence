-- Coral Village Residence — Documentos técnicos de engenharia (RAG) + corretivas.
-- Rode no SQL Editor DEPOIS de manutencao-preventiva.sql e engenheiro-manutencao.sql.
--
-- Guarda e VETORIZA os documentos que o engenheiro anexa (contratos, licenças,
-- manuais de equipamento, laudos técnicos de preventiva/corretiva). A IA de
-- manutenção busca nesses trechos para responder sobre manuais, laudos, etc.
-- Acesso: engenheiro + síndico/subsíndico + supervisor.

create extension if not exists vector;

-- Documento anexado (metadados). O binário não é guardado; só o texto vetorizado.
create table if not exists manutencao_docs (
  id          bigint generated always as identity primary key,
  tipo        text not null check (tipo in ('contrato','licenca','manual','laudo','outro')),
  titulo      text not null,
  sistema     text,                          -- ex.: "Elevadores"
  item_id     bigint references manutencao_itens(id) on delete set null,
  corretiva_id bigint,                        -- vínculo opcional com uma corretiva
  criado_por  uuid,
  criado_em   timestamptz not null default now()
);
create index if not exists manut_docs_item_idx on manutencao_docs (item_id);

-- Trechos vetorizados dos documentos (dimensão 1536 = text-embedding-3-small).
create table if not exists manutencao_doc_trechos (
  id         bigint generated always as identity primary key,
  doc_id     bigint not null references manutencao_docs(id) on delete cascade,
  titulo     text,                            -- rótulo citável (título + tipo)
  conteudo   text not null,
  embedding  vector(1536) not null
);
create index if not exists manut_trechos_doc_idx on manutencao_doc_trechos (doc_id);

-- Manutenções CORRETIVAS (reparo pontual, não agendado).
create table if not exists manutencao_corretivas (
  id          bigint generated always as identity primary key,
  sistema     text not null,
  descricao   text not null,                  -- o problema / o que foi feito
  data        date not null,
  empresa     text,
  custo       numeric(12,2),
  lancou_financeiro boolean not null default false,
  criado_por  uuid,
  criado_em   timestamptz not null default now()
);
create index if not exists manut_corr_data_idx on manutencao_corretivas (data desc);

-- Busca vetorial nos documentos de engenharia (usada pelo Worker/service key).
create or replace function buscar_manutencao_docs(
  consulta_embedding vector(1536), qtd int default 5, limite float default 0.2
) returns table (doc_id bigint, titulo text, conteudo text, similaridade float)
language sql stable as $$
  select t.doc_id, t.titulo, t.conteudo, 1 - (t.embedding <=> consulta_embedding) as similaridade
  from manutencao_doc_trechos t
  where 1 - (t.embedding <=> consulta_embedding) > limite
  order by t.embedding <=> consulta_embedding
  limit qtd;
$$;

-- RLS: gestão de manutenção (config) + engenheiro. Escritas via Worker (service key).
alter table manutencao_docs        enable row level security;
alter table manutencao_doc_trechos enable row level security;
alter table manutencao_corretivas  enable row level security;

drop policy if exists manut_docs_gestao on manutencao_docs;
create policy manut_docs_gestao on manutencao_docs for all to authenticated
  using (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)))
  with check (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)));

drop policy if exists manut_trechos_gestao on manutencao_doc_trechos;
create policy manut_trechos_gestao on manutencao_doc_trechos for select to authenticated
  using (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)));

drop policy if exists manut_corr_gestao on manutencao_corretivas;
create policy manut_corr_gestao on manutencao_corretivas for all to authenticated
  using (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)))
  with check (meu_papel() = 'superadmin' or exists (select 1 from manutencao_config c where c.id = 1 and meu_papel() = any(c.papeis_gestao)));
