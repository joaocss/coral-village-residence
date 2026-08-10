-- Coral Village Residence — Assistente financeiro de IA (permissão por papel).
-- Rode no SQL Editor do Supabase, DEPOIS de financeiro-dashboards.sql.
--
-- Quem pode CONVERSAR com o assistente financeiro (respostas com gráficos/tabelas
-- sobre os lançamentos). O síndico controla: por padrão a gestão financeira; ele
-- pode acrescentar outros papéis (ex.: 'gestao' = conselho fiscal, ou até 'morador').

alter table financeiro_config
  add column if not exists assistente_papeis text[]
  not null default array['sindico','subsindico','superadmin','gestao','administradora'];

-- garante a linha única de config (id=1) com o default
insert into financeiro_config (id) values (1) on conflict (id) do nothing;
