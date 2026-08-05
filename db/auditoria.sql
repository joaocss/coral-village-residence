-- Coral Village Residence — Auditoria (quem registrou e quem deu baixa em quê).
-- Rode DEPOIS de cadastro.sql, politicas.sql e modulos-e-papeis.sql.
--
-- Log leve de ações-chave (registrar, dar baixa, confirmar/recusar, resolver...).
-- Qualquer autenticado grava o PRÓPRIO evento (fire-and-forget do painel);
-- só o síndico/subsíndico leem. Guarda o NOME do ator para leitura direta.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('auditoria', 'Auditoria', 'Registro de quem cadastrou e quem deu baixa em cada item', 130, true)
on conflict (chave) do nothing;

create table if not exists auditoria (
  id          bigserial primary key,
  acao        text not null,            -- registrar | baixar | confirmar | recusar | cancelar | resolver | atualizar
  entidade    text not null,            -- encomenda | reserva | chamado | cobranca | advertencia | visitante ...
  entidade_id bigint,
  descricao   text,                     -- resumo legível do que foi feito
  ator_id     uuid,
  ator_nome   text,
  papel       text,
  criado_em   timestamptz not null default now()
);
create index if not exists auditoria_criado_idx on auditoria(criado_em desc);
create index if not exists auditoria_entidade_idx on auditoria(entidade);

alter table auditoria enable row level security;
-- Todo autenticado grava o próprio evento; só a sindicância lê.
drop policy if exists auditoria_inserir on auditoria;
create policy auditoria_inserir on auditoria for insert to authenticated
  with check (ator_id = auth.uid());
drop policy if exists auditoria_ler on auditoria;
create policy auditoria_ler on auditoria for select to authenticated
  using (meu_papel() in ('sindico','subsindico'));
