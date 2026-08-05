-- Coral Village Residence — Chamados dos moradores + manutenção preventiva.
-- Rode DEPOIS de cadastro.sql, politicas.sql e modulos-e-papeis.sql.
--
-- O morador abre um chamado; a IA faz a triagem (categoria + prioridade + resumo)
-- e a gestão (supervisor/síndico) acompanha e responde. Manutenção preventiva é
-- gerida pela gestão, com data da próxima execução (badge de vencimento no painel).

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('chamados', 'Chamados e manutenção', 'Chamados dos moradores (triagem por IA) e manutenção preventiva', 35, true)
on conflict (chave) do nothing;

-- ------------------------------------------------------------------
-- CHAMADOS
-- ------------------------------------------------------------------
create table if not exists chamados (
  id            bigserial primary key,
  unidade_id    bigint references unidades(id) on delete set null,
  aberto_por    uuid,
  titulo        text not null,
  descricao     text,
  categoria     text not null default 'outro'
                check (categoria in ('manutencao','limpeza','seguranca','barulho','area_comum','financeiro','outro')),
  prioridade    text not null default 'media'
                check (prioridade in ('baixa','media','alta','urgente')),
  status        text not null default 'aberto'
                check (status in ('aberto','em_andamento','resolvido','cancelado')),
  resposta      text,
  triagem_ia    text,                         -- resumo/sugestão gerada pela IA
  criado_em     timestamptz not null default now(),
  atualizado_em timestamptz not null default now()
);
create index if not exists chamados_status_idx on chamados(status);
create index if not exists chamados_unidade_idx on chamados(unidade_id);

alter table chamados enable row level security;
-- Morador vê/abre os da própria unidade; gestão (supervisor/síndico) gerencia todos.
drop policy if exists chamados_morador_ler on chamados;
create policy chamados_morador_ler on chamados for select to authenticated
  using (unidade_id = minha_unidade());
drop policy if exists chamados_gestao_ler on chamados;
create policy chamados_gestao_ler on chamados for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico','gestao'));
drop policy if exists chamados_morador_criar on chamados;
create policy chamados_morador_criar on chamados for insert to authenticated
  with check (unidade_id = minha_unidade() or meu_papel() in ('supervisor','sindico','subsindico'));
-- Morador atualiza a própria só para cancelar (não muda status para resolvido).
drop policy if exists chamados_morador_upd on chamados;
create policy chamados_morador_upd on chamados for update to authenticated
  using (unidade_id = minha_unidade())
  with check (unidade_id = minha_unidade() and status in ('aberto','cancelado'));
drop policy if exists chamados_gestao_gerir on chamados;
create policy chamados_gestao_gerir on chamados for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

-- ------------------------------------------------------------------
-- MANUTENÇÃO PREVENTIVA
-- ------------------------------------------------------------------
create table if not exists manutencao_preventiva (
  id               bigserial primary key,
  item             text not null,             -- ex.: Bomba d'água, Elevador, Extintores
  descricao        text,
  periodicidade_dias int,                     -- repete a cada N dias
  proxima_data     date,
  ultima_execucao  date,
  responsavel      text,
  ativo            boolean not null default true,
  criado_em        timestamptz not null default now()
);
create index if not exists manutencao_proxima_idx on manutencao_preventiva(proxima_data);

alter table manutencao_preventiva enable row level security;
drop policy if exists manut_gerir on manutencao_preventiva;
create policy manut_gerir on manutencao_preventiva for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));
drop policy if exists manut_ler on manutencao_preventiva;
create policy manut_ler on manutencao_preventiva for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico','gestao'));
