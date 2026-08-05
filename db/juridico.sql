-- Coral Village Residence — Perfil jurídico.
-- Rode DEPOIS de cadastro.sql, politicas.sql, advertencias.sql e modulos-e-papeis.sql
-- (o papel 'juridico' entra em modulos-e-papeis.sql).
--
-- O síndico ENCAMINHA ao jurídico as notificações de multa (a partir de uma
-- advertência/multa registrada). O jurídico recebe a solicitação, acompanha o
-- andamento e registra a resposta.

create table if not exists juridico_solicitacoes (
  id             bigserial primary key,
  advertencia_id bigint references advertencias(id) on delete set null,
  unidade_id     bigint references unidades(id) on delete set null,
  morador_nome   text,
  titulo         text not null,
  descricao      text,
  valor          numeric(10,2),
  status         text not null default 'nova'
                 check (status in ('nova','em_andamento','concluida','arquivada')),
  resposta       text,                         -- retorno/parecer do jurídico
  solicitado_por uuid,
  criado_em      timestamptz not null default now(),
  atualizado_em  timestamptz not null default now()
);
create index if not exists juridico_status_idx on juridico_solicitacoes(status);

alter table juridico_solicitacoes enable row level security;

-- Síndico/subsíndico criam e acompanham; o jurídico lê e atualiza (status/resposta).
drop policy if exists juridico_criar on juridico_solicitacoes;
create policy juridico_criar on juridico_solicitacoes for insert to authenticated
  with check (meu_papel() in ('sindico','subsindico'));
drop policy if exists juridico_ler on juridico_solicitacoes;
create policy juridico_ler on juridico_solicitacoes for select to authenticated
  using (meu_papel() in ('sindico','subsindico','juridico'));
drop policy if exists juridico_atualizar on juridico_solicitacoes;
create policy juridico_atualizar on juridico_solicitacoes for update to authenticated
  using (meu_papel() in ('sindico','subsindico','juridico'))
  with check (meu_papel() in ('sindico','subsindico','juridico'));
