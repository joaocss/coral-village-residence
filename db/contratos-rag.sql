-- Coral Village Residence — RAG dos contratos (IA que responde só à gestão).
-- Rode DEPOIS de rag/schema.sql e db/contratos-licencas.sql.
--
-- Os trechos dos contratos vão para a MESMA tabela `documentos` do Coral Assist,
-- mas com nivel_acesso = 'contrato'. O chat público (/api/chat) busca só
-- niveis=['publico'] e NUNCA recebe esses trechos. Só o endpoint gated
-- /api/contratos/chat (síndico/gestão) busca niveis=['contrato'].

-- 1) Liga contrato -> trechos (permite reingestão/remoção por contrato e apaga
--    os trechos automaticamente quando o contrato é excluído).
alter table documentos add column if not exists contrato_id bigint
  references contratos(id) on delete cascade;
create index if not exists documentos_contrato_idx on documentos(contrato_id);

-- 2) TRAVA CRÍTICA: a tabela de vetores não pode ser lida pelo cliente (anon/
--    authenticated). Todo acesso legítimo passa pelo Worker com a SERVICE KEY,
--    que ignora RLS. Ligar RLS sem policy permissiva = nenhum acesso direto do
--    navegador. Sem isso, com o texto dos contratos aqui, a chave publishable
--    poderia ler tudo via /rest/v1/documentos. O Coral Assist público não quebra
--    (ele chama /api/chat no Worker, não a tabela).
alter table documentos enable row level security;
-- (propositalmente sem create policy: só a service key enxerga.)
