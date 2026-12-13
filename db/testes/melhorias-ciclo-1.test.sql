-- Testes de db/melhorias-ciclo-1.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();
-- O Supabase so deixa apagar em storage com esta marca, que a API de Storage liga.
select set_config('storage.allow_delete_query', 'true', true);

insert into auth.users (id, email) select ('00000000-0000-0000-0000-000000000c' || lpad(n::text, 2, '0'))::uuid, 'mc' || n || '@teste.local' from generate_series(1,13) n;
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-000000000c01', 'mc1@teste.local', 'Porteiro M', 'portaria', null, true),
  ('00000000-0000-0000-0000-000000000c02', 'mc2@teste.local', 'Sindico M', 'sindico', null, true),
  ('00000000-0000-0000-0000-000000000c03', 'mc3@teste.local', 'Moradora M', 'morador', 1, true),
  ('00000000-0000-0000-0000-000000000c04', 'mc4@teste.local', 'Vizinho M', 'morador', 2, true),
  ('00000000-0000-0000-0000-000000000c05', 'mc5@teste.local', 'Supervisor M', 'supervisor', null, true),
  ('00000000-0000-0000-0000-000000000c06', 'mc6@teste.local', 'Juridico M', 'juridico', null, true),
  ('00000000-0000-0000-0000-000000000c07', 'mc7@teste.local', 'Superadmin M', 'superadmin', null, true),
  ('00000000-0000-0000-0000-000000000c08', 'mc8@teste.local', 'Engenheira M', 'engenheiro', null, true),
  ('00000000-0000-0000-0000-000000000c09', 'mc9@teste.local', 'Conselheiro M', 'gestao', null, true),
  ('00000000-0000-0000-0000-000000000c10', 'mc10@teste.local', 'Subsindico M', 'subsindico', null, true),
  ('00000000-0000-0000-0000-000000000c11', 'mc11@teste.local', 'Administradora M', 'administradora', null, true),
  ('00000000-0000-0000-0000-000000000c12', 'mc12@teste.local', 'Inativo M', 'morador', 1, false),
  ('00000000-0000-0000-0000-000000000c13', 'mc13@teste.local', 'Parente M', 'morador', 1, true);
insert into moradores (id, unidade_id, tipo, nome) values
  (99001, 1, 'proprietario', 'Moradora M'), (99002, 1, 'inquilino', 'Inquilino M'), (99003, 1, 'dependente', 'Filha M');

create temp table marca (chave text primary key, id bigint);
grant all on marca to authenticated, anon, service_role;
create function pg_temp.id(c text) returns bigint language sql as $$ select id from marca where chave = c $$;
-- Entra com o login indicado; '00' e a service_role do Worker, sem usuario.
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n = '00' then '' else '00000000-0000-0000-0000-000000000c' || n end, true),
         set_config('request.jwt.claims', case when n = '00' then '' else
           json_build_object('sub', '00000000-0000-0000-0000-000000000c' || n, 'role', 'authenticated')::text end, true);
$$;
create function pg_temp.hoje() returns date language sql as $$ select (now() at time zone 'America/Maceio')::date $$;
-- Quantas linhas o comando alcancou: a RLS esconde a linha em vez de dar erro.
create function pg_temp.linhas(comando text) returns int language plpgsql as $$
declare n int; begin execute comando; get diagnostics n = row_count; return n; end $$;
create function pg_temp.ultima(p_entidade text, p_num bigint) returns text language sql security definer as $$
  select acao || '|' || descricao || '|' || coalesce(ator_nome, '-') from public.auditoria
   where entidade = p_entidade and entidade_id is not distinct from p_num order by id desc limit 1 $$;
create function pg_temp.registros(p_entidade text, p_num bigint) returns int language sql security definer as $$
  select count(*)::int from public.auditoria where entidade = p_entidade and entidade_id is not distinct from p_num $$;
create function pg_temp.uni(n bigint) returns text language sql security definer as $$ select identificador from public.unidades where id = n $$;

-- MANUTENCAO (19)
insert into manutencao_itens (sistema, acao, periodicidade_dias) values ('Teste M', 'Inspecionar', 30);
select pg_temp.entrar('08'); set local role authenticated;
select ok((select count(*) from manutencao_itens) > 0, 'engenheiro le os itens de manutencao');
select lives_ok($$ insert into manutencao_corretivas (sistema, descricao, data) values ('Bomba T', 'Reparo', pg_temp.hoje()) $$, 'engenheiro registra corretiva');
select is(pg_temp.linhas($$ update manutencao_config set papeis_gestao = '{engenheiro}' $$), 0, 'engenheiro nao muda a configuracao');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select ok((select count(*) from manutencao_itens) > 0, 'supervisor le os itens de manutencao');
reset role; select pg_temp.entrar('09'); set local role authenticated;
select ok((select count(*) from manutencao_itens) > 0, 'conselho le os itens de manutencao');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select is((select count(*) from manutencao_itens)::int + (select count(*) from manutencao_config)::int, 0, 'portaria segue sem ver manutencao');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from manutencao_itens)::int + (select count(*) from manutencao_config)::int, 0, 'morador segue sem ver manutencao');
reset role;

-- RESERVAS (5, 25 e 46)
insert into areas_comuns (id, nome, conflito, valor_reserva) values
  (99101, 'Salao M', 'dia', 100), (99102, 'Quadra M', 'horario', null), (99103, 'Piscina M', 'livre', null);
insert into areas_comuns (id, nome) values (99104, 'Nova M');
select is((select conflito from areas_comuns where id = 99104), 'horario', 'area nova nasce com conflito por horario');
select throws_ok($$ update areas_comuns set conflito = 'outro' where id = 99104 $$, '23514', null, 'conflito so aceita os tres valores');

select pg_temp.entrar('03'); set local role authenticated;
insert into reservas (id, area_id, unidade_id, data, hora_inicio, hora_fim, status, avisos_enviados)
  values (99201, 99101, 1, pg_temp.hoje() + 5, '10:00', '14:00', 'confirmada', '{solicitada}');
select is((select status || '/' || avisos_enviados::text from reservas where id = 99201), 'solicitada/{}', 'pedido do morador entra sem confirmar e sem aviso marcado');
select throws_ok($$ update reservas set avisos_enviados = '{confirmada}' where id = 99201 $$, 'P0001', 'O morador só pode cancelar a reserva.', 'morador nao grava os avisos enviados');
select lives_ok($$ insert into reservas (area_id, unidade_id, data) values (99104, 1, pg_temp.hoje()) $$, 'morador reserva para hoje, pela data de Aracaju');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (99104, 1, pg_temp.hoje() - 1) $$, 'P0001', 'A data da reserva já passou.', 'ontem em Aracaju e recusado');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (99104, 1, pg_temp.hoje() + 61) $$, 'P0001', null, 'a antecedencia conta de hoje em Aracaju');
reset role; select pg_temp.entrar('04'); set local role authenticated;
insert into reservas (id, area_id, unidade_id, data, hora_inicio, hora_fim) values
  (99202, 99101, 2, pg_temp.hoje() + 5, '18:00', '22:00'), (99203, 99101, 2, pg_temp.hoje() + 6, '18:00', '22:00');
select is((select count(*) from reservas_ocupadas(99101, pg_temp.hoje(), pg_temp.hoje() + 30))::int, 0, 'pedido sem confirmacao nao ocupa a data');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select lives_ok($$ update reservas set status = 'confirmada' where id = 99201 $$, 'sindico confirma a primeira');
select throws_ok($$ update reservas set status = 'confirmada' where id = 99202 $$, 'P0001', 'Já existe reserva confirmada para esta área nesta data ou horário.', 'area de um evento por dia recusa a segunda, em outro horario');
select lives_ok($$ update reservas set status = 'confirmada' where id = 99203 $$, 'outro dia passa');
select throws_ok($$ update reservas set data = pg_temp.hoje() + 5 where id = 99203 $$, 'P0001', null, 'mudar a data de uma confirmada para um dia ocupado e recusado');
select throws_ok($$ insert into reservas (area_id, unidade_id, data, status) values (99101, 1, pg_temp.hoje() + 6, 'confirmada') $$, 'P0001', null, 'inserir ja confirmada em dia ocupado e recusado');
select lives_ok($$ update reservas set observacao = 'ok', avisos_enviados = '{confirmada}' where id = 99201 $$, 'mexer em outro campo da confirmada passa');
select lives_ok($$ update reservas set status = 'recusada' where id = 99202 $$, 'recusar a conflitante passa');
select lives_ok($$ insert into reservas (id, area_id, unidade_id, data, hora_inicio, hora_fim, status) values
  (99211, 99102, 1, pg_temp.hoje() + 5, '10:00', '12:00', 'confirmada'), (99212, 99102, 2, pg_temp.hoje() + 5, '12:00', '13:00', 'confirmada') $$, 'horarios seguidos na quadra passam');
select throws_ok($$ insert into reservas (area_id, unidade_id, data, hora_inicio, hora_fim, status) values (99102, 2, pg_temp.hoje() + 5, '11:59', '12:30', 'confirmada') $$, 'P0001', null, 'horario sobreposto e recusado');
select throws_ok($$ insert into reservas (area_id, unidade_id, data, status) values (99102, 2, pg_temp.hoje() + 5, 'confirmada') $$, 'P0001', null, 'reserva sem hora conta como dia inteiro');
select lives_ok($$ insert into reservas (id, area_id, unidade_id, data, hora_inicio, hora_fim, status) values (99213, 99102, 1, pg_temp.hoje() + 6, '22:00', '01:00', 'confirmada') $$, 'horario que passa da meia-noite');
select throws_ok($$ insert into reservas (area_id, unidade_id, data, hora_inicio, hora_fim, status) values (99102, 2, pg_temp.hoje() + 7, '00:30', '02:00', 'confirmada') $$, 'P0001', null, 'a madrugada seguinte ja esta ocupada');
select throws_ok($$ update reservas set area_id = 99101 where id = 99211 $$, 'P0001', null, 'trocar a area de uma confirmada para a ocupada e recusado');
select lives_ok($$ insert into reservas (area_id, unidade_id, data, status) values (99103, 1, pg_temp.hoje() + 5, 'confirmada'), (99103, 2, pg_temp.hoje() + 5, 'confirmada') $$, 'area de uso livre aceita duas');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select lives_ok($$ insert into reservas (id, area_id, unidade_id, data) values (99214, 99101, 2, pg_temp.hoje() + 5) $$, 'portaria registra pedido em dia ocupado');
select throws_ok($$ update reservas set status = 'confirmada' where id = 99214 $$, 'P0001', null, 'portaria tambem nao confirma em cima');
-- O sindico cancela a primeira e a segunda passa.
reset role; select pg_temp.entrar('02'); set local role authenticated;
update reservas set status = 'cancelada' where id = 99201;
select lives_ok($$ update reservas set status = 'confirmada' where id = 99214 $$, 'cancelada a primeira, a segunda pode ser confirmada');
reset role;
-- Reserva repetida de antes da regra: continua editavel e cancelavel.
alter table reservas disable trigger reservas_sem_conflito;
insert into reservas (id, area_id, unidade_id, data, status) values (99215, 99101, 1, pg_temp.hoje() + 5, 'confirmada');
alter table reservas enable trigger reservas_sem_conflito;
select pg_temp.entrar('02'); set local role authenticated;
select lives_ok($$ update reservas set observacao = 'antiga' where id = 99215 $$, 'reserva repetida antiga aceita edicao');
select lives_ok($$ update reservas set status = 'cancelada' where id = 99215 $$, 'reserva repetida antiga aceita cancelamento');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select string_agg((data - pg_temp.hoje())::text || coalesce(' ' || hora_inicio, ''), ', ') from reservas_ocupadas(99101, pg_temp.hoje(), pg_temp.hoje() + 30)),
  '5, 6 18:00:00', 'morador ve as datas ocupadas, inclusive das outras unidades');
select is((select count(*) from reservas where unidade_id = 2)::int, 0, 'e continua sem ver a reserva da outra unidade');
select is((select count(*) from reservas_ocupadas(99101, pg_temp.hoje() + 7, pg_temp.hoje() + 30))::int, 0, 'o periodo pedido e respeitado');
reset role; select pg_temp.entrar('12'); set local role authenticated;
select is((select count(*) from reservas_ocupadas(99101, pg_temp.hoje(), pg_temp.hoje() + 30))::int, 0, 'login desativado nao ve datas ocupadas');
reset role; select pg_temp.entrar('00'); set local role anon;
select throws_ok($$ select * from reservas_ocupadas(99101, current_date, current_date) $$, '42501', null, 'anonimo nao chama reservas_ocupadas');
reset role;

-- MULTAS E PROVAS (20) E AUDITORIA DELAS (15 e 3)
insert into storage.objects (bucket_id, name) values ('provas', 'm/prova.jpg'), ('docs-morador', 'm/contrato.pdf'), ('ocorrencias', 'm/ronda.jpg');
select pg_temp.entrar('02'); set local role authenticated;
insert into advertencias (id, unidade_id, morador_id, tipo, titulo, descricao, valor) values (99301, 1, 99001, 'multa', 'Titulo sigiloso', 'Relato sigiloso', 700);
insert into advertencia_provas (id, advertencia_id, caminho) values (99311, 99301, 'm/prova.jpg'), (99312, 99301, 'm/outra.jpg');
select is((select data_ocorrencia from advertencias where id = 99301), pg_temp.hoje(), 'a data da advertencia e a de Aracaju');
select is((select count(*) from storage.objects where name = 'm/prova.jpg')::int, 1, 'sindico le o arquivo da prova');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select is((select count(*) from advertencias)::int + (select count(*) from advertencia_provas)::int, 0, 'supervisor nao le multa nem prova');
select throws_ok($$ insert into advertencias (unidade_id, titulo) values (1, 'x') $$, '42501', null, 'supervisor nao cria multa');
select is(pg_temp.linhas($$ update advertencias set valor = 1 where id = 99301 $$) + pg_temp.linhas($$ delete from advertencias where id = 99301 $$)
  + pg_temp.linhas($$ delete from advertencia_provas where id = 99311 $$), 0, 'supervisor nao altera nem apaga multa e prova');
select is((select string_agg(name, ',') from storage.objects where bucket_id in ('provas','docs-morador') and name like 'm/%'), 'm/contrato.pdf', 'supervisor segue com docs-morador e perde provas');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('provas', 'm/x.jpg') $$, '42501', null, 'supervisor nao envia prova');
reset role; select pg_temp.entrar('06'); set local role authenticated;
select is((select count(*) from advertencia_provas where id = 99311)::int + (select count(*) from storage.objects where name = 'm/prova.jpg')::int, 2, 'juridico segue vendo a prova');
reset role; select pg_temp.entrar('07'); set local role authenticated;
select is((select count(*) from advertencias where id = 99301)::int, 1, 'superadmin como antes');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from advertencias where id = 99301)::int, 1, 'morador segue vendo a da propria unidade');
reset role; select pg_temp.entrar('10'); set local role authenticated;
update advertencias set valor = 300, status = 'encerrada', descricao = 'Outro relato', morador_id = 99002 where id = 99301;
select is(pg_temp.ultima('advertencia', 99301),
  'atualizar|Multa nº 99301, ' || pg_temp.uni(1) || ': valor de R$ 700,00 para R$ 300,00; situação de aberta para encerrada; mudou descrição, morador|Subsindico M',
  'mudanca na multa grava antes e depois, sem texto livre');
delete from advertencia_provas where id = 99311;
select is(pg_temp.ultima('advertencia', 99301), 'excluir|Prova nº 99311 da multa nº 99301, ' || pg_temp.uni(1) || ', excluída|Subsindico M', 'exclusao de prova fica registrada');
reset role; select pg_temp.entrar('00'); set local role service_role;
update advertencias set notificado_em = now() where id = 99301;
select is(pg_temp.registros('advertencia', 99301), 3, 'notificar registra a entrega e o prazo do recurso');
update advertencias set notificado_em = now() + interval '1 minute' where id = 99301;
select is(pg_temp.registros('advertencia', 99301), 3, 'marcar de novo o e-mail enviado nao enche a auditoria');
-- So o superadmin apaga desde db/ciclo-2-depois.sql.
reset role; select pg_temp.entrar('07'); set local role authenticated;
delete from advertencias where id = 99301;
select is(pg_temp.ultima('advertencia', 99301), 'excluir|Multa nº 99301, ' || pg_temp.uni(1) || ', excluída: valor R$ 300,00, situação encerrada|Superadmin M', 'exclusao da multa fica registrada');
select is(pg_temp.registros('advertencia', 99301), 4, 'a prova que vai junto com a multa nao vira linha propria');
insert into auditoria (acao, entidade, entidade_id, descricao, ator_id) values ('excluir', 'advertencia', 99301, 'do painel', auth.uid());
select is(pg_temp.registros('advertencia', 99301), 4, 'o registro do painel para a mesma acao nao repete a linha');
insert into auditoria (acao, entidade, entidade_id, descricao, ator_id) values ('registrar', 'advertencia', 99301, 'do painel', auth.uid());
select is(pg_temp.registros('advertencia', 99301), 5, 'outra acao do painel entra');
reset role; select pg_temp.entrar('02'); set local role authenticated;

-- COBRANCAS E ENCOMENDAS (15)
insert into cobrancas (id, unidade_id, descricao, valor, vencimento) values (99401, 1, 'Taxa', 1395.5, '2026-12-10');
insert into encomendas (id, unidade_id, morador_id, destinatario) values (99501, 1, 99002, 'Nome Sigiloso'), (99502, 1, null, 'Nome Sigiloso'), (99503, 1, 99003, 'Nome Sigiloso');
delete from moradores where id = 99003;
select is((select morador_id from encomendas where id = 99503), null, 'excluir o morador esvazia a referencia');
select is(pg_temp.registros('encomenda', 99503), 0, 'e nao vira mudanca na encomenda');
reset role; select pg_temp.entrar('05'); set local role authenticated;
update cobrancas set valor = 1, vencimento = '2027-01-10' where id = 99401;
select is(pg_temp.ultima('cobranca', 99401), 'atualizar|Cobrança nº 99401, ' || pg_temp.uni(1)
  || ': vencimento de 10/12/2026 para 10/01/2027; valor de R$ 1.395,50 para R$ 1,00|Supervisor M', 'mudanca na cobranca grava valor e vencimento');
update cobrancas set status = 'paga', pago_em = now() where id = 99401;
select is(split_part(pg_temp.ultima('cobranca', 99401), '|', 1), 'baixar', 'marcar como paga entra como baixa');
insert into auditoria (acao, entidade, entidade_id, descricao, ator_id) values ('baixar', 'cobranca', 99401, 'do painel', auth.uid());
select is(pg_temp.registros('cobranca', 99401), 2, 'a baixa feita na tela nao sai em dobro');
update cobrancas set status = 'paga' where id = 99401;
select is(pg_temp.registros('cobranca', 99401), 2, 'gravar sem mudar nada nao registra');
delete from cobrancas where id = 99401;
select is(pg_temp.ultima('cobranca', 99401), 'excluir|Cobrança nº 99401, ' || pg_temp.uni(1) || ', excluída: valor R$ 1,00, situação paga|Supervisor M', 'exclusao da cobranca fica registrada');
reset role; select pg_temp.entrar('01'); set local role authenticated;
update encomendas set status = 'retirada', retirada_em = now(), retirado_por = 'Fulano Sigiloso' where id = 99501;
select is(pg_temp.ultima('encomenda', 99501), 'baixar|Encomenda nº 99501, ' || pg_temp.uni(1)
  || ': situação de aguardando para retirada; mudou hora da retirada, quem retirou|Porteiro M', 'baixa da encomenda sem o nome de quem retirou');
-- A portaria deixou de apagar em db/ciclo-2-depois.sql.
reset role; select pg_temp.entrar('05'); set local role authenticated;
delete from encomendas where id = 99502;
select is(pg_temp.ultima('encomenda', 99502), 'excluir|Encomenda nº 99502, ' || pg_temp.uni(1) || ', excluída: situação aguardando|Supervisor M', 'exclusao da encomenda fica registrada');
reset role;
select is((select count(*) from auditoria where descricao ~* 'sigilos')::int, 0, 'nenhum nome nem texto livre foi para a auditoria');
delete from encomendas where id = 99501;
select ok(pg_temp.ultima('encomenda', 99501) like '%situação retirada|%', 'exclusao registrada com o mesmo formato');

-- OCORRENCIAS (13)
select pg_temp.entrar('01'); set local role authenticated;
insert into ocorrencias (id, unidade_id, titulo, registrado_por) values (99601, 1, 'Da portaria', auth.uid());
reset role; select pg_temp.entrar('05'); set local role authenticated;
select lives_ok($$ insert into ocorrencias (id, unidade_id, titulo, registrado_por) values (99602, 1, 'Da ronda', auth.uid()) $$, 'supervisor registra ocorrencia');
select lives_ok($$ insert into ocorrencia_anexos (ocorrencia_id, caminho) values (99602, 'm/a.jpg') $$, 'supervisor anexa arquivo');
select lives_ok($$ insert into storage.objects (bucket_id, name) values ('ocorrencias', 'm/a.jpg') $$, 'supervisor envia o arquivo');
select is((select count(*) from ocorrencias where id in (99601, 99602))::int + (select count(*) from ocorrencia_anexos where ocorrencia_id = 99602)::int
  + (select count(*) from storage.objects where bucket_id = 'ocorrencias' and name = 'm/ronda.jpg')::int, 4, 'supervisor le ocorrencias, anexos e arquivos');
select is(pg_temp.linhas($$ delete from ocorrencias where id = 99602 $$) + pg_temp.linhas($$ delete from ocorrencia_anexos where ocorrencia_id = 99602 $$)
  + pg_temp.linhas($$ delete from storage.objects where bucket_id = 'ocorrencias' $$) + pg_temp.linhas($$ update ocorrencias set titulo = 'x' $$), 0, 'supervisor nao exclui nem altera');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select is((select count(*) from ocorrencias where id in (99601, 99602))::int, 1, 'portaria segue vendo so as que registrou');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from ocorrencias)::int, 0, 'morador segue sem ver ocorrencias');
select throws_ok($$ insert into ocorrencias (unidade_id, titulo) values (1, 'x') $$, '42501', null, 'morador nao registra ocorrencia');

-- AUTORIZACOES DE VISITA (16)
insert into visitantes (id, unidade_id, nome, validade_fim) values
  (99701, 1, 'Maria M', pg_temp.hoje() + 30), (99702, 1, 'Jose M', pg_temp.hoje() + 30), (99703, 1, 'Rosa M', pg_temp.hoje() + 30), (99705, 1, 'Lia M', pg_temp.hoje() + 30);
insert into visitantes (id, unidade_id, nome, validade_fim, varias_entradas) values (99704, 1, 'Amigo M', pg_temp.hoje() + 60, true);
update visitantes set status = 'cancelado' where id = 99702;
reset role; select pg_temp.entrar('01'); set local role authenticated;
select throws_ok($$ update visitantes set nome = 'Joao' where id = 99701 $$, 'P0001', null, 'portaria nao troca o nome');
select throws_ok($$ update visitantes set status = 'autorizado' where id = 99702 $$, 'P0001', null, 'portaria nao reabre a cancelada');
select throws_ok($$ update visitantes set validade_fim = validade_fim + 10 where id = 99701 $$, 'P0001', null, 'portaria nao estende a validade');
select is(pg_temp.linhas($$ update visitantes set status = 'utilizado' where id = 99705 $$), 1, 'portaria da baixa na autorizacao (modulo de visitas desligado)');
select throws_ok($$ update visitantes set status = 'autorizado' where id = 99705 $$, 'P0001', null, 'e nao reabre depois de usada');
select is(pg_temp.linhas($$ update visitantes set status = 'cancelado' where id = 99703 $$), 1, 'portaria cancela a pedido do morador');
select is(pg_temp.linhas($$ delete from visitantes where id = 99703 $$), 0, 'portaria nao apaga autorizacao');
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (99751, 'Maria M', 'recusou'), (99752, 'Amigo M', 'recusou');
select lives_ok($$ insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values
  (99761, 99751, 1, 'x x', 'pre_autorizacao', 99701), (99762, 99752, 1, 'x x', 'pre_autorizacao', 99704) $$, 'portaria da entrada pela autorizacao do morador');
select is((select string_agg(id || ' ' || status, ', ' order by id) from visitantes where id in (99701, 99704)), '99701 utilizado, 99704 autorizado', 'a entrada muda a situacao como antes');
insert into visitantes (id, unidade_id, nome, validade_fim) values (99706, 1, 'Da portaria', pg_temp.hoje() + 5);
select is(pg_temp.linhas($$ update visitantes set nome = 'Corrigido' where id = 99706 $$), 1, 'portaria corrige a que ela mesma criou');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select throws_ok($$ update visitantes set nome = 'Joao' where id = 99704 $$, 'P0001', null, 'supervisor tambem nao troca o nome');
select is(pg_temp.linhas($$ delete from visitantes where id = 99703 $$), 0, 'supervisor nao apaga autorizacao');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is(pg_temp.linhas($$ delete from visitantes where id = 99703 $$), 0, 'morador nao apaga autorizacao');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select is(pg_temp.linhas($$ update visitantes set observacao = 'ok' where id = 99704 $$), 1, 'sindico altera');
select is(pg_temp.linhas($$ delete from visitantes where id = 99703 $$), 1, 'sindico apaga');
reset role; select pg_temp.entrar('07'); set local role authenticated;
select is(pg_temp.linhas($$ delete from visitantes where id = 99702 $$), 1, 'superadmin apaga, como antes');
reset role;

-- CONVIDADOS (22)
select pg_temp.entrar('03'); set local role authenticated;
insert into marca values ('festa', evento_salvar(null, 'Festa', null, null, now(), now() + interval '3 hours', array['Ana Lista'])),
  ('futura', evento_salvar(null, 'Futura', null, null, now() + interval '5 days', now() + interval '5 days 3 hours', array['Bia Lista']));
reset role; select pg_temp.entrar('01'); set local role authenticated;
insert into marca values ('extra', convidado_extra(pg_temp.id('festa'), 'Zeca Sigiloso', 'Moradora M'));
select is(pg_temp.ultima('evento', pg_temp.id('festa')), 'registrar|Evento nº ' || pg_temp.id('festa') || ': convidado nº ' || pg_temp.id('extra')
  || ' entrou fora da lista, ' || pg_temp.uni(1) || '|Porteiro M', 'convidado fora da lista fica registrado sem o nome');
select is(convidado_chegada(pg_temp.id('extra'), false), null, 'desfazer tira quem entrou na hora');
select is(pg_temp.ultima('evento', pg_temp.id('festa')), 'atualizar|Evento nº ' || pg_temp.id('festa') || ': chegada do convidado nº ' || pg_temp.id('extra')
  || ' desfeita (fora da lista), ' || pg_temp.uni(1) || '|Porteiro M', 'desfazer a chegada fica registrado');
insert into marca select 'ana', id from convidados where evento_id = pg_temp.id('festa') and nome = 'Ana Lista';
insert into marca values ('antes', pg_temp.registros('evento', pg_temp.id('festa')));
select is(convidado_chegada(pg_temp.id('ana'), false), null, 'desfazer sem ter chegado nao faz nada');
select is(pg_temp.registros('evento', pg_temp.id('festa')), pg_temp.id('antes')::int, 'e nao registra');
select isnt(convidado_chegada(pg_temp.id('ana')), null, 'chegada de quem esta na lista');
select is(convidado_chegada(pg_temp.id('ana'), false), null, 'desfaz a chegada de quem esta na lista');
select is(pg_temp.registros('evento', pg_temp.id('festa')), pg_temp.id('antes')::int + 1, 'so o desfazer registra');
select isnt(convidado_chegada(pg_temp.id('ana')), null, 'a convidada chega de novo');
reset role;

-- LOGIN DESATIVADO, TROCADO OU EXCLUIDO (17)
select pg_temp.entrar('13'); set local role authenticated;
insert into visitantes (id, unidade_id, nome, validade_fim) values (99711, 1, 'Do parente', pg_temp.hoje() + 30);
reset role; select pg_temp.entrar('04'); set local role authenticated;
insert into visitantes (id, unidade_id, nome, validade_fim) values (99712, 2, 'Do vizinho', pg_temp.hoje() + 30);
reset role; select pg_temp.entrar('00'); set local role service_role;
update perfis set nome = 'Moradora Nova', papel = 'morador', ativo = true where id = '00000000-0000-0000-0000-000000000c03';
update perfis set papel = 'gestao' where id = '00000000-0000-0000-0000-000000000c03';
update perfis set papel = 'morador' where id = '00000000-0000-0000-0000-000000000c03';
select is((select status from visitantes where id = 99704), 'autorizado', 'trocar nome ou papel nao cancela nada');
update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000c03';
select is((select string_agg(id || ' ' || status, ', ' order by id) from visitantes where id in (99701, 99704, 99706, 99711)),
  '99701 utilizado, 99704 cancelado, 99706 autorizado, 99711 autorizado', 'desativar cancela so as abertas daquele login');
select ok((select cancelado_em is not null from eventos where id = pg_temp.id('futura')), 'a festa futura e cancelada');
select ok((select cancelado_em is null from eventos where id = pg_temp.id('festa')), 'a festa com convidado la dentro segue ate o fim');
select is(pg_temp.ultima('login', null), 'cancelar|Login desativado, ' || pg_temp.uni(1)
  || ': autorizações de visita canceladas: 1, festas canceladas: 1|rotina do portal', 'a quantidade fica na auditoria');
insert into marca values ('logins', pg_temp.registros('login', null));
update perfis set ativo = true where id = '00000000-0000-0000-0000-000000000c03';
select is((select status from visitantes where id = 99704), 'cancelado', 'reativar o login nao reabre a autorizacao');
select is(pg_temp.registros('login', null), pg_temp.id('logins')::int, 'reativar nao registra cancelamento');
update perfis set unidade_id = 1 where id = '00000000-0000-0000-0000-000000000c04';
select is((select status from visitantes where id = 99712), 'cancelado', 'trocar de unidade cancela a da unidade antiga');
delete from perfis where id = '00000000-0000-0000-0000-000000000c13';
select is((select status from visitantes where id = 99711), 'cancelado', 'excluir o login cancela as dele');
update perfis set ativo = false where id = '00000000-0000-0000-0000-000000000c01';
select is((select status from visitantes where id = 99706), 'autorizado', 'a que a portaria criou para o morador continua valendo sem o porteiro');
update perfis set ativo = true where id = '00000000-0000-0000-0000-000000000c01';
reset role;

insert into fotos_a_apagar (caminho, apagar_apos, reservado_por) values ('pessoas/m1.jpg', now() + interval '1 hour', '00000000-0000-0000-0000-000000000c01');
select pg_temp.entrar('01'); set local role authenticated;
insert into pessoas_visitantes (id, nome, foto_caminho) values (99753, 'Dora Diarista', 'pessoas/m1.jpg');
insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizado_por_morador_id, autorizacao_meio, valido_ate)
  values (99801, 99753, 1, 'Inquilino M', 99002, 'interfone', pg_temp.hoje() + 30);
reset role; select pg_temp.entrar('05'); set local role authenticated;
update moradores set telefone = '79999990000', unidade_id = 1 where id = 99002;
select is((select encerrado_em from visitantes_recorrentes where id = 99801), null, 'editar o cadastro sem trocar de unidade nao encerra');
delete from moradores where id = 99002;
select is((select (encerrado_em is not null) || '|' || encerrado_por_nome from visitantes_recorrentes where id = 99801), 'true|Supervisor M', 'excluir o morador encerra o recorrente dele');
select is(pg_temp.ultima('morador', 99002), 'cancelar|Morador nº 99002 saiu do cadastro, ' || pg_temp.uni(1) || ': recorrentes encerrados: 1|Supervisor M', 'com a quantidade na auditoria');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, recorrente_id) values (99753, 1, 'x x', 'recorrente', 99801) $$, 'P0001', null, 'a portaria nao da mais entrada por ele');
insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizado_por_morador_id, autorizacao_meio, valido_ate)
  values (99802, 99753, 1, 'Moradora M', 99001, 'interfone', pg_temp.hoje() + 30);
reset role; select pg_temp.entrar('02'); set local role authenticated;
update moradores set unidade_id = 2 where id = 99001;
select isnt((select encerrado_em from visitantes_recorrentes where id = 99802), null, 'mudar de unidade encerra o recorrente da antiga');
reset role;

-- AUDITORIA (23)
select pg_temp.entrar('12'); set local role authenticated;
select throws_ok($$ insert into auditoria (acao, entidade, descricao, ator_id) values ('excluir', 'multa', 'falsa', auth.uid()) $$, '42501', null, 'login desativado nao grava na auditoria');
reset role; select pg_temp.entrar('04'); set local role authenticated;
select lives_ok($$ insert into auditoria (acao, entidade, entidade_id, descricao, ator_id) values ('registrar', 'teste', 99901, repeat('a', 100000), auth.uid()) $$, 'texto longo nao e recusado');
reset role;
select is((select char_length(descricao) || '|' || papel || '|' || ator_nome from auditoria where entidade_id = 99901), '300|morador|Vizinho M', 'o texto e cortado e o autor vem do login');
select pg_temp.entrar('00'); set local role service_role;
select lives_ok($$ insert into auditoria (acao, entidade, ator_id, ator_nome, papel) values ('registrar', 'login', '00000000-0000-0000-0000-000000000c02', 'Sindico M', 'sindico') $$, 'o Worker segue gravando');
reset role;

-- ENQUETES (27)
insert into enquetes (id, titulo) values (99951, 'Enquete M');
insert into enquete_opcoes (id, enquete_id, texto) values (99961, 99951, 'Sim'), (99962, 99951, 'Nao'), (99963, 99951, 'Talvez');
select pg_temp.entrar('04'); set local role authenticated;
insert into enquete_votos (enquete_id, opcao_id, usuario_id) values (99951, 99961, auth.uid());
reset role; select pg_temp.entrar('05'); set local role authenticated;
select throws_ok($$ update enquete_opcoes set texto = 'Nao quero' where id = 99961 $$, 'P0001', null, 'opcao votada nao muda de texto');
select is(pg_temp.linhas($$ update enquete_opcoes set texto = 'Não' where id = 99962 $$), 1, 'opcao sem voto ainda pode ser corrigida');
reset role; select pg_temp.entrar('11'); set local role authenticated;
select throws_ok($$ delete from enquete_opcoes where id = 99961 $$, 'P0001', null, 'opcao votada nao e excluida');
select is(pg_temp.linhas($$ delete from enquete_opcoes where id = 99963 $$), 1, 'opcao sem voto pode sair');
select is(pg_temp.linhas($$ delete from enquetes where id = 99951 $$), 1, 'excluir a enquete inteira continua funcionando');
reset role;
select is((select count(*) from enquete_votos where enquete_id = 99951)::int, 0, 'e leva os votos junto, como antes');

-- DOCUMENTO DIRIGIDO (28)
insert into documentos_portal (id, titulo, alcance, caminho) values (99971, 'Notificacao M', 'selecionados', 'm/doc.pdf');
insert into documento_portal_alvos (documento_id, unidade_id) values (99971, 2);
insert into storage.objects (bucket_id, name) values ('documentos-portal', 'm/doc.pdf');
update perfis set unidade_id = 2 where id = '00000000-0000-0000-0000-000000000c04';
select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from documento_portal_alvos where documento_id = 99971)::int, 0, 'outro morador nao descobre quem recebeu o documento');
reset role; select pg_temp.entrar('04'); set local role authenticated;
select is((select count(*) from documento_portal_alvos where documento_id = 99971)::int + (select count(*) from documentos_portal where id = 99971)::int
  + (select count(*) from storage.objects where name = 'm/doc.pdf')::int, 3, 'a unidade certa segue vendo o documento e o arquivo');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select is((select count(*) from documento_portal_alvos where documento_id = 99971)::int, 1, 'supervisor ve os alvos');
reset role;

select * from finish();
rollback;
