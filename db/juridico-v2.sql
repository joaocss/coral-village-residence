-- Coral Village Residence — Jurídico v2 (fluxo ida-e-volta).
-- Rode DEPOIS de juridico.sql.
--
-- Fluxo: síndico ENCAMINHA (advertência ou multa) -> jurídico RECEBE, edita ou
-- cria nova, e DEVOLVE ao síndico -> o SÍNDICO dispara ao morador e imprime.
-- Novo status 'retornada' (jurídico devolveu). Colunas para tipo, morador e disparo.

alter table juridico_solicitacoes add column if not exists tipo text not null default 'multa';
alter table juridico_solicitacoes drop constraint if exists juridico_solicitacoes_tipo_check;
alter table juridico_solicitacoes add constraint juridico_solicitacoes_tipo_check
  check (tipo in ('advertencia','multa'));
alter table juridico_solicitacoes add column if not exists morador_id bigint references moradores(id) on delete set null;
alter table juridico_solicitacoes add column if not exists disparado_em timestamptz;

-- Amplia o status para incluir 'retornada' (jurídico devolveu ao síndico).
alter table juridico_solicitacoes drop constraint if exists juridico_solicitacoes_status_check;
alter table juridico_solicitacoes add constraint juridico_solicitacoes_status_check
  check (status in ('nova','em_andamento','retornada','concluida','arquivada'));

-- O jurídico também CRIA solicitações (antes só o síndico inseria).
drop policy if exists juridico_criar on juridico_solicitacoes;
create policy juridico_criar on juridico_solicitacoes for insert to authenticated
  with check (meu_papel() in ('sindico','subsindico','juridico'));

-- O jurídico precisa ler moradores/unidades vinculados para dar contexto ao caso.
drop policy if exists moradores_juridico_ler on moradores;
create policy moradores_juridico_ler on moradores for select to authenticated
  using (meu_papel() = 'juridico');
