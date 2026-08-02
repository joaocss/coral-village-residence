-- Coral Village Residence — Cadastro (Fase 2: logins e papéis)
-- Rode no SQL Editor do Supabase (mesmo projeto do Coral Assist).
-- As tabelas nascem com RLS LIGADA e sem políticas = acessíveis apenas pela
-- service_role (seed e painel admin). As políticas por papel entram junto com
-- a construção da área logada, quando os padrões de acesso estiverem definidos.

-- ------------------------------------------------------------------
-- UNIDADES (apartamentos) — 192 no total
-- ------------------------------------------------------------------
create table if not exists unidades (
  id            bigserial primary key,
  bloco_num     int  not null,                 -- 1, 2, 3
  bloco_nome    text not null,                 -- Bali, Capri, Maldivas
  andar         int  not null,                 -- 0 = térreo ... 7
  numero        text not null,                 -- '001' .. '708'
  identificador text generated always as (bloco_nome || ' ' || numero) stored,
  -- códigos nos sistemas externos (preenchidos no futuro, p/ integração)
  codigo_dsc    text,
  codigo_gruvi  text,
  id_codify     text,
  criado_em     timestamptz not null default now(),
  unique (bloco_num, numero)
);

-- ------------------------------------------------------------------
-- MORADORES (proprietário ou inquilino ligado a uma unidade)
-- ------------------------------------------------------------------
create table if not exists moradores (
  id              bigserial primary key,
  unidade_id      bigint not null references unidades(id) on delete cascade,
  tipo            text not null check (tipo in ('proprietario','inquilino')),
  nome            text not null,
  cpf             text,
  email           text,
  telefone        text,
  principal       boolean not null default false,   -- proprietário principal
  contrato_inicio date,                             -- inquilino
  contrato_fim    date,                             -- inquilino
  user_id         uuid,                             -- login (auth.users), se tiver
  criado_em       timestamptz not null default now()
);
create index if not exists moradores_unidade_idx on moradores(unidade_id);

-- ------------------------------------------------------------------
-- FUNCIONÁRIOS (equipe própria e terceirizada)
-- ------------------------------------------------------------------
create table if not exists funcionarios (
  id         bigserial primary key,
  nome       text not null,
  cargo      text,
  vinculo    text check (vinculo in ('proprio','terceirizado')),
  empresa    text,                       -- Uniserv, Only Up, ...
  telefone   text,
  admissao   date,
  user_id    uuid,                       -- login (ex.: supervisor)
  criado_em  timestamptz not null default now()
);

-- ------------------------------------------------------------------
-- PERFIS (papel de cada login) — id = auth.users.id
-- ------------------------------------------------------------------
create table if not exists perfis (
  id         uuid primary key,
  nome       text,
  email      text,
  papel      text not null default 'morador'
             check (papel in ('morador','gestao','supervisor','subsindico','sindico')),
  unidade_id bigint references unidades(id),
  ativo      boolean not null default true,
  criado_em  timestamptz not null default now()
);
-- Se a tabela perfis já existia sem estas colunas:
alter table perfis add column if not exists email text;
alter table perfis add column if not exists ativo boolean not null default true;

-- RLS ligada (sem políticas ainda = só service_role acessa; protege os dados
-- pessoais dos moradores até a área logada definir as políticas por papel).
alter table unidades     enable row level security;
alter table moradores    enable row level security;
alter table funcionarios enable row level security;
alter table perfis       enable row level security;
