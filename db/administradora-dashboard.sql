-- Coral Village Residence — Administradora: leitura p/ dashboard de gerenciamento.
-- Rode DEPOIS de administradora.sql, areas-reservas.sql, chamados.sql, cobrancas.sql.
--
-- A administradora (gestora do condomínio) passa a LER (somente leitura) os dados
-- operacionais para um painel de indicadores: moradores, reservas, chamados e
-- cobranças. Ela NÃO ganha escrita nessas tabelas (segue gerenciando só comunicados
-- e documentos). Atenção LGPD: a administradora é OPERADORA — este acesso deve
-- constar do contrato de operador (ver auditoria/LGPD).

drop policy if exists moradores_administradora_ler on moradores;
create policy moradores_administradora_ler on moradores for select to authenticated
  using (meu_papel() = 'administradora');

drop policy if exists reservas_administradora_ler on reservas;
create policy reservas_administradora_ler on reservas for select to authenticated
  using (meu_papel() = 'administradora');

drop policy if exists chamados_administradora_ler on chamados;
create policy chamados_administradora_ler on chamados for select to authenticated
  using (meu_papel() = 'administradora');

drop policy if exists cobrancas_administradora_ler on cobrancas;
create policy cobrancas_administradora_ler on cobrancas for select to authenticated
  using (meu_papel() = 'administradora');
