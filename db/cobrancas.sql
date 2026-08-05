-- Coral Village Residence — Cobrança e inadimplência (estrutura semipronta).
-- Rode DEPOIS de cadastro.sql, politicas.sql e modulos-e-papeis.sql.
--
-- Estrutura pronta para operar manualmente já e para CONECTAR um banco/PSP depois
-- (Asaas, Gerencianet, Banco Inter, etc.) sem refazer nada — a credencial entra
-- como secret no Worker e o endpoint /api/cobranca/sincronizar passa a puxar
-- saldo/baixas. Enquanto não conectar, a cobrança é lançada manualmente.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('cobranca', 'Cobrança e inadimplência', 'Cobranças por unidade, 2ª via e régua de cobrança (IA); conecta banco/PSP depois', 46, true)
on conflict (chave) do nothing;

-- ------------------------------------------------------------------
-- COBRANÇAS
-- ------------------------------------------------------------------
create table if not exists cobrancas (
  id             bigserial primary key,
  unidade_id     bigint references unidades(id) on delete set null,
  competencia    text,                          -- '2026-08'
  descricao      text,                          -- ex.: Taxa condominial ordinária
  valor          numeric(10,2) not null,
  vencimento     date,
  status         text not null default 'aberta'
                 check (status in ('aberta','paga','cancelada')),
  linha_digitavel text,                         -- boleto (2ª via)
  pix_copia_cola  text,                         -- PIX copia-e-cola (2ª via)
  pago_em        timestamptz,
  origem         text not null default 'manual',-- manual | banco (quando integrar)
  id_externo     text,                          -- id no PSP/banco (para conciliação futura)
  criado_em      timestamptz not null default now()
);
create index if not exists cobrancas_unidade_idx on cobrancas(unidade_id);
create index if not exists cobrancas_status_idx on cobrancas(status);

alter table cobrancas enable row level security;
-- Morador vê as cobranças da própria unidade; gestão gerencia todas.
drop policy if exists cobrancas_morador_ler on cobrancas;
create policy cobrancas_morador_ler on cobrancas for select to authenticated
  using (unidade_id = minha_unidade());
drop policy if exists cobrancas_gestao on cobrancas;
create policy cobrancas_gestao on cobrancas for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

-- ------------------------------------------------------------------
-- INTEGRAÇÃO FINANCEIRA (config do provedor — semipronta)
-- A CREDENCIAL fica em secret no Worker, nunca aqui. Esta tabela guarda só qual
-- provedor está selecionado e se está ativo.
-- ------------------------------------------------------------------
create table if not exists integracao_financeira (
  id            int primary key default 1,
  provedor      text not null default 'nenhum', -- nenhum | asaas | gerencianet | inter | outro
  ambiente      text not null default 'homologacao' check (ambiente in ('homologacao','producao')),
  ativo         boolean not null default false,
  observacao    text,
  atualizado_em timestamptz not null default now(),
  constraint integracao_singleton check (id = 1)
);
insert into integracao_financeira (id, provedor, ativo) values (1, 'nenhum', false)
  on conflict (id) do nothing;

alter table integracao_financeira enable row level security;
drop policy if exists integracao_ler on integracao_financeira;
create policy integracao_ler on integracao_financeira for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico','superadmin'));
drop policy if exists integracao_gerir on integracao_financeira;
create policy integracao_gerir on integracao_financeira for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'))
  with check (meu_papel() in ('sindico','subsindico','superadmin'));
