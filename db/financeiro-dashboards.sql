-- Coral Village Residence — Financeiro estruturado + dashboards comparativos.
-- Rode no SQL Editor do Supabase, DEPOIS de cadastro.sql / politicas.sql.
--
-- Alimenta os dashboards de comparação mês a mês (gastos FIXOS: energia, água,
-- gás... vs EXTRAS: manutenção corretiva e outros), item a item, pro síndico ver
-- onde gastou mais ou economizou. Os números entram como LANÇAMENTOS (manual pela
-- gestão e/ou a partir do balancete). O balancete em si (PDF/planilha) é anexado
-- à Base de Conhecimento (IA) para a IA analisar/responder — reusa o pipeline ia_*.
--
-- VISIBILIDADE: por padrão só a gestão vê. O síndico pode liberar dashboards para
-- os moradores — todos (financeiro_config.dashboards_publicos) ou por categoria
-- (financeiro_categorias.visivel_morador). Conselho fiscal (papel 'gestao') vê por
-- padrão; supervisor NÃO vê financeiro por padrão.

-- Categorias de despesa, com segmento e visibilidade para o morador.
create table if not exists financeiro_categorias (
  chave           text primary key,          -- energia, agua, gas, manutencao_corretiva, ...
  rotulo          text not null,             -- rótulo amigável exibido
  segmento        text not null check (segmento in ('fixo','extra')),
  visivel_morador boolean not null default false,   -- síndico libera esta categoria ao morador
  ordem           int not null default 100,
  criado_em       timestamptz not null default now()
);

-- Lançamentos mensais (a fonte dos gráficos).
create table if not exists financeiro_lancamentos (
  id           bigint generated always as identity primary key,
  competencia  date not null,               -- 1º dia do mês de referência (ex.: 2026-04-01)
  segmento     text not null check (segmento in ('fixo','extra')),
  categoria    text not null references financeiro_categorias(chave),
  item         text,                        -- detalhe (fornecedor/descrição do gasto)
  valor        numeric(12,2) not null,
  observacao   text,
  criado_por   uuid,
  criado_em    timestamptz not null default now()
);
create index if not exists fin_lanc_comp_idx on financeiro_lancamentos (competencia);
create index if not exists fin_lanc_cat_idx  on financeiro_lancamentos (categoria);

-- Config única de visibilidade global dos dashboards.
create table if not exists financeiro_config (
  id                  int primary key default 1,
  dashboards_publicos boolean not null default false,  -- libera TODOS os dashboards ao morador
  atualizado_em       timestamptz not null default now()
);
insert into financeiro_config (id) values (1) on conflict (id) do nothing;

-- Seed das categorias mais comuns (fixos + um extra). O síndico edita/inclui depois.
insert into financeiro_categorias (chave, rotulo, segmento, ordem) values
  ('energia',             'Energia elétrica',     'fixo',  10),
  ('agua',                'Água',                 'fixo',  20),
  ('gas',                 'Gás',                  'fixo',  30),
  ('mao_de_obra',         'Mão de obra',          'fixo',  40),
  ('limpeza_conservacao', 'Limpeza e conservação','fixo',  50),
  ('seguranca',           'Segurança / CFTV',     'fixo',  60),
  ('administradora',      'Administradora',       'fixo',  70),
  ('manutencao_corretiva','Manutenção corretiva', 'extra', 110),
  ('obras_melhorias',     'Obras e melhorias',    'extra', 120),
  ('juridico_extra',      'Jurídico / extras',    'extra', 130),
  ('outros_extras',       'Outros gastos extras', 'extra', 140)
on conflict (chave) do nothing;

-- RLS ----------------------------------------------------------------
alter table financeiro_categorias  enable row level security;
alter table financeiro_lancamentos enable row level security;
alter table financeiro_config      enable row level security;

-- Papéis de gestão financeira: síndico, subsíndico, superadmin e conselho fiscal
-- ('gestao'). Escritas passam pelo painel (token do usuário) — daí policies FOR ALL.
drop policy if exists fin_cat_gestao on financeiro_categorias;
create policy fin_cat_gestao on financeiro_categorias for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin','gestao'))
  with check (meu_papel() in ('sindico','subsindico','superadmin','gestao'));

drop policy if exists fin_lanc_gestao on financeiro_lancamentos;
create policy fin_lanc_gestao on financeiro_lancamentos for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin','gestao'))
  with check (meu_papel() in ('sindico','subsindico','superadmin','gestao'));

drop policy if exists fin_cfg_gestao on financeiro_config;
create policy fin_cfg_gestao on financeiro_config for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin','gestao'))
  with check (meu_papel() in ('sindico','subsindico','superadmin','gestao'));

-- MORADOR: lê categorias/config sempre (para saber o que está liberado) e os
-- lançamentos SÓ das categorias liberadas (globalmente ou por categoria).
drop policy if exists fin_cat_morador_ler on financeiro_categorias;
create policy fin_cat_morador_ler on financeiro_categorias for select to authenticated
  using (meu_papel() = 'morador');

drop policy if exists fin_cfg_morador_ler on financeiro_config;
create policy fin_cfg_morador_ler on financeiro_config for select to authenticated
  using (meu_papel() = 'morador');

drop policy if exists fin_lanc_morador_ler on financeiro_lancamentos;
create policy fin_lanc_morador_ler on financeiro_lancamentos for select to authenticated
  using (
    meu_papel() = 'morador' and (
      exists (select 1 from financeiro_config c where c.id = 1 and c.dashboards_publicos)
      or categoria in (select chave from financeiro_categorias fc where fc.visivel_morador)
    )
  );
