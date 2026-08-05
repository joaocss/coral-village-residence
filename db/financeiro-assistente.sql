-- Coral Village Residence — Módulo Financeiro (assistente em linguagem natural).
-- Rode DEPOIS de modulos-e-papeis.sql.
--
-- O assistente responde perguntas sobre os dados financeiros que já existem no
-- sistema (servidos pelo Worker em /api/financeiro). Não cria tabelas — só liga
-- o módulo no liga/desliga do superadmin. A cobrança/boletos vem na onda 6.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('financeiro', 'Financeiro', 'Consulta e assistente financeiro em linguagem natural', 45, true)
on conflict (chave) do nothing;
