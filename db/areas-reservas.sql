-- Coral Village Residence — Áreas comuns + reservas (agendamento).
-- Rode DEPOIS de cadastro.sql e politicas.sql (usa meu_papel()/minha_unidade()).
--
-- A gestão cadastra as ÁREAS COMUNS (salão, churrasqueira, quadra...). Cada área
-- pode ter (ou não) um valor de reserva, e pode exigir horário/duração — isso é
-- customizado por área. O MORADOR agenda uma reserva; a reserva fica visível e é
-- gerida pelos perfis síndico/subsíndico, portaria e supervisor.

-- ------------------------------------------------------------------
-- ÁREAS COMUNS
-- ------------------------------------------------------------------
create table if not exists areas_comuns (
  id            bigserial primary key,
  nome          text not null,
  descricao     text,
  capacidade    int,
  valor_reserva numeric(10,2),                 -- null/0 = reserva gratuita
  exige_horario boolean not null default true, -- false = reserva o dia inteiro
  duracao_min   int,                           -- duração padrão em minutos (quando exige_horario); null = livre
  hora_abertura time,                          -- janela de funcionamento (opcional)
  hora_fim      time,
  antecedencia_max_dias int not null default 60,
  regras        text,
  ativo         boolean not null default true,
  criado_em     timestamptz not null default now()
);

alter table areas_comuns enable row level security;
-- Todo autenticado LÊ (o morador precisa ver as áreas para reservar);
-- supervisor/síndico gerenciam o cadastro.
drop policy if exists areas_ler on areas_comuns;
create policy areas_ler on areas_comuns for select to authenticated using (true);
drop policy if exists areas_gerir on areas_comuns;
create policy areas_gerir on areas_comuns for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

-- ------------------------------------------------------------------
-- RESERVAS (agendamentos)
-- ------------------------------------------------------------------
create table if not exists reservas (
  id             bigserial primary key,
  area_id        bigint not null references areas_comuns(id) on delete cascade,
  unidade_id     bigint references unidades(id) on delete set null,
  morador_id     bigint references moradores(id) on delete set null,
  data           date not null,
  hora_inicio    time,                          -- preenchido quando a área exige horário
  hora_fim       time,
  status         text not null default 'solicitada'
                 check (status in ('solicitada','confirmada','recusada','cancelada')),
  valor          numeric(10,2),                 -- copiado da área no momento da reserva
  observacao     text,
  motivo_resposta text,                         -- justificativa da gestão ao recusar/cancelar
  solicitado_por uuid,                          -- auth.uid de quem reservou
  criado_em      timestamptz not null default now()
);
create index if not exists reservas_area_data_idx on reservas(area_id, data);
create index if not exists reservas_unidade_idx on reservas(unidade_id);

alter table reservas enable row level security;

-- Morador vê as reservas da PRÓPRIA unidade; síndico/subsíndico, portaria e
-- supervisor veem e gerenciam TODAS.
drop policy if exists reservas_ler_propria on reservas;
create policy reservas_ler_propria on reservas for select to authenticated
  using (unidade_id = minha_unidade());
drop policy if exists reservas_ler_gestao on reservas;
create policy reservas_ler_gestao on reservas for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- Morador cria a reserva da própria unidade; a gestão também pode criar por ele.
drop policy if exists reservas_inserir on reservas;
create policy reservas_inserir on reservas for insert to authenticated
  with check (unidade_id = minha_unidade()
              or meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- Morador atualiza a própria APENAS para cancelar (não pode se autoconfirmar):
-- o with check trava o novo status em 'solicitada'/'cancelada'. A gestão gerencia
-- todas (confirmar/recusar/cancelar) pela política abaixo.
drop policy if exists reservas_atualizar_propria on reservas;
create policy reservas_atualizar_propria on reservas for update to authenticated
  using (unidade_id = minha_unidade())
  with check (unidade_id = minha_unidade() and status in ('solicitada','cancelada'));
drop policy if exists reservas_gerir_gestao on reservas;
create policy reservas_gerir_gestao on reservas for all to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- O morador precisa enxergar os moradores da própria unidade para vincular a
-- reserva a um deles (unidades já são legíveis por todo autenticado).
drop policy if exists moradores_propria_ler on moradores;
create policy moradores_propria_ler on moradores for select to authenticated
  using (unidade_id = minha_unidade());
