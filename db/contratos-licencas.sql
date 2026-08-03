-- Coral Village Residence — Contratos e Licenças (acesso restrito à gestão).
-- Rode DEPOIS de cadastro.sql e politicas.sql.
--
-- Acesso: SÓ síndico, subsíndico e gestão (conselho). Supervisor, portaria e
-- morador NÃO enxergam nada disto (LGPD/sigilo contratual). A trava é RLS +
-- bucket privado com política por papel.

-- ------------------------------------------------------------------
-- 1) CONTRATOS
-- ------------------------------------------------------------------
create table if not exists contratos (
  id              bigserial primary key,
  titulo          text not null,
  fornecedor      text,
  categoria       text not null default 'servico'
                  check (categoria in ('servico','manutencao','seguro','fornecimento','obra','juridico','outro')),
  objeto          text,                 -- do que se trata / escopo
  valor           numeric(12,2),
  periodicidade   text,                 -- mensal | anual | unico | outro
  vigencia_inicio date,
  vigencia_fim    date,
  reajuste_indice text,                 -- IGPM | IPCA | ...
  status          text not null default 'vigente'
                  check (status in ('vigente','encerrado','suspenso')),
  caminho         text,                 -- arquivo no bucket privado 'contratos'
  criado_em       timestamptz not null default now()
);
create index if not exists contratos_venc_idx on contratos(vigencia_fim);

-- ------------------------------------------------------------------
-- 2) LICENÇAS (AVCB, alvará, potabilidade, etc.) com vencimento.
-- ------------------------------------------------------------------
create table if not exists licencas (
  id          bigserial primary key,
  nome        text not null,
  orgao       text,                     -- Corpo de Bombeiros, Prefeitura, Vigilância...
  numero      text,
  emissao     date,
  vencimento  date,
  status      text not null default 'vigente'
              check (status in ('vigente','vencida','em_renovacao','dispensada')),
  caminho     text,                     -- arquivo no bucket privado 'contratos'
  observacao  text,
  criado_em   timestamptz not null default now()
);
create index if not exists licencas_venc_idx on licencas(vencimento);

-- ------------------------------------------------------------------
-- 3) RLS — só gestão (síndico/subsíndico/gestao).
-- ------------------------------------------------------------------
alter table contratos enable row level security;
alter table licencas  enable row level security;

drop policy if exists contratos_gestao on contratos;
create policy contratos_gestao on contratos for all to authenticated
  using (meu_papel() in ('sindico','subsindico','gestao'))
  with check (meu_papel() in ('sindico','subsindico','gestao'));

drop policy if exists licencas_gestao on licencas;
create policy licencas_gestao on licencas for all to authenticated
  using (meu_papel() in ('sindico','subsindico','gestao'))
  with check (meu_papel() in ('sindico','subsindico','gestao'));

-- ------------------------------------------------------------------
-- 4) STORAGE — bucket privado 'contratos' (guarda contratos e licenças).
-- ------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('contratos', 'contratos', false)
  on conflict (id) do nothing;

drop policy if exists storage_contratos on storage.objects;
create policy storage_contratos on storage.objects for all to authenticated
  using (bucket_id = 'contratos' and meu_papel() in ('sindico','subsindico','gestao'))
  with check (bucket_id = 'contratos' and meu_papel() in ('sindico','subsindico','gestao'));
