-- Coral Village Residence — Portaria: encomendas + visitantes/pré-autorização.
-- Rode DEPOIS de cadastro.sql, politicas.sql, ocorrencias.sql e modulos-e-papeis.sql.
--
-- Encomendas: a portaria registra a chegada e o morador é avisado; controle de
-- retirada. Visitantes: o morador pré-autoriza (gera um código) e a portaria
-- consulta na entrada. Papéis: portaria + gestão gerenciam; o morador vê as
-- próprias encomendas e cadastra/cancela as próprias autorizações.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('encomendas', 'Encomendas e visitantes', 'Controle de encomendas e pré-autorização de visitantes na portaria', 15, true)
on conflict (chave) do nothing;

-- ------------------------------------------------------------------
-- ENCOMENDAS
-- ------------------------------------------------------------------
create table if not exists encomendas (
  id             bigserial primary key,
  unidade_id     bigint references unidades(id) on delete set null,
  morador_id     bigint references moradores(id) on delete set null,
  descricao      text,                          -- ex.: caixa média, envelope
  transportadora text,                          -- Correios, Mercado Livre...
  status         text not null default 'aguardando'
                 check (status in ('aguardando','retirada')),
  recebida_em    timestamptz not null default now(),
  retirada_em    timestamptz,
  retirado_por   text,                          -- nome de quem retirou
  registrado_por uuid,
  criado_em      timestamptz not null default now()
);
create index if not exists encomendas_unidade_idx on encomendas(unidade_id);
create index if not exists encomendas_status_idx on encomendas(status);

alter table encomendas enable row level security;
drop policy if exists encomendas_morador_ler on encomendas;
create policy encomendas_morador_ler on encomendas for select to authenticated
  using (unidade_id = minha_unidade());
drop policy if exists encomendas_gestao on encomendas;
create policy encomendas_gestao on encomendas for all to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- ------------------------------------------------------------------
-- VISITANTES / PRÉ-AUTORIZAÇÃO
-- ------------------------------------------------------------------
create table if not exists visitantes (
  id            bigserial primary key,
  unidade_id    bigint references unidades(id) on delete set null,
  morador_id    bigint references moradores(id) on delete set null,
  nome          text not null,
  documento     text,
  tipo          text not null default 'visitante'
                check (tipo in ('visitante','prestador','entrega')),
  validade_inicio date,
  validade_fim    date,
  codigo        text,                           -- código curto p/ a portaria conferir
  observacao    text,
  status        text not null default 'autorizado'
                check (status in ('autorizado','utilizado','cancelado')),
  criado_por    uuid,
  criado_em     timestamptz not null default now()
);
create index if not exists visitantes_unidade_idx on visitantes(unidade_id);
create index if not exists visitantes_codigo_idx on visitantes(codigo);

alter table visitantes enable row level security;
-- Morador vê/cadastra os da própria unidade; portaria/gestão veem todos e conferem.
drop policy if exists visitantes_morador_ler on visitantes;
create policy visitantes_morador_ler on visitantes for select to authenticated
  using (unidade_id = minha_unidade());
drop policy if exists visitantes_portaria_ler on visitantes;
create policy visitantes_portaria_ler on visitantes for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'));
drop policy if exists visitantes_morador_criar on visitantes;
create policy visitantes_morador_criar on visitantes for insert to authenticated
  with check (unidade_id = minha_unidade() or meu_papel() in ('portaria','supervisor','sindico','subsindico'));
drop policy if exists visitantes_morador_upd on visitantes;
create policy visitantes_morador_upd on visitantes for update to authenticated
  using (unidade_id = minha_unidade())
  with check (unidade_id = minha_unidade());
drop policy if exists visitantes_gestao on visitantes;
create policy visitantes_gestao on visitantes for all to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));
