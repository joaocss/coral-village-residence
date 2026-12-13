-- Testes de db/eventos-convidados.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();

insert into auth.users (id, email) select ('00000000-0000-0000-0000-0000000000f' || n)::uuid, 'ev' || n || '@teste.local' from generate_series(1,6) n;
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000f1', 'ev1@teste.local', 'Porteiro E', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000f2', 'ev2@teste.local', 'Sindico E', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000f3', 'ev3@teste.local', 'Moradora E', 'morador', 1, true),
  ('00000000-0000-0000-0000-0000000000f4', 'ev4@teste.local', 'Vizinho E', 'morador', 2, true),
  ('00000000-0000-0000-0000-0000000000f5', 'ev5@teste.local', 'Advogado E', 'juridico', null, true),
  ('00000000-0000-0000-0000-0000000000f6', 'ev6@teste.local', 'Inativo E', 'morador', 1, false);
insert into areas_comuns (id, nome, max_convidados) values (9701, 'Churrasqueira T', 3), (9702, 'Piscina T', 0), (9703, 'Salao T', null);
insert into reservas (id, area_id, unidade_id, data, status) values
  (9711, 9701, 1, (now() at time zone 'America/Maceio')::date, 'confirmada'),
  (9712, 9701, 2, (now() at time zone 'America/Maceio')::date, 'solicitada'),
  (9713, 9701, 1, (now() at time zone 'America/Maceio')::date, 'recusada');

create temp table marca (chave text primary key, id bigint);
grant all on marca to authenticated, anon, service_role;
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000f' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000f' || n, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.id(c text) returns bigint language sql as $$ select id from marca where chave = c $$;
create function pg_temp.salvar(p_id bigint, p_nomes text[], p_area bigint default null, p_res bigint default null,
  p_uni bigint default null, p_resp text default null, p_ini timestamptz default now(), p_fim timestamptz default now() + interval '3 hours')
returns bigint language sql as $$ select evento_salvar(p_id, 'Aniversario', p_area, p_res, p_ini, p_fim, p_nomes, p_uni, p_resp) $$;

-- MORADORA
select pg_temp.entrar('3'); set local role authenticated;
insert into marca values ('festa', pg_temp.salvar(null, array['  Ana   Souza ', 'ANA SOUZA', 'João Lima']));
select is((select count(*)::int from convidados where evento_id = pg_temp.id('festa')), 2, 'nome repetido entra uma vez');
select is((select nome from convidados where evento_id = pg_temp.id('festa') and nome_chave = 'ana souza'), 'Ana Souza', 'o nome e limpo');
select is((select local_nome || '|' || unidade_id || '|' || responsavel_nome from eventos where id = pg_temp.id('festa')), 'Apartamento|1|Moradora E', 'unidade e responsavel vem do login');
insert into marca values ('vazio', pg_temp.salvar(null, '{}', p_uni => 2, p_resp => 'Outro'));
select is((select unidade_id from eventos where id = pg_temp.id('vazio')), 1::bigint, 'morador nao escolhe outra unidade');
select throws_ok($$ select pg_temp.salvar(null, array['Aa','Bb','Cc','Dd'], 9701) $$, 'P0001', null, 'lista acima do limite da area e recusada');
select lives_ok($$ select evento_cancelar(pg_temp.salvar(null, array['Aa','Bb','Cc'], 9701)) $$, 'no limite passa');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], 9702) $$, 'P0001', null, 'area com limite zero nao recebe evento');
select lives_ok($$ insert into marca values ('reserva', pg_temp.salvar(null, array['Aa'], null, 9711)) $$, 'evento na propria reserva');
select is((select local_nome || limite from eventos where id = pg_temp.id('reserva')), 'Churrasqueira T3', 'area e limite vem da reserva');
select throws_ok($$ select pg_temp.salvar(null, array['Bb'], null, 9711) $$, 'P0001', null, 'segundo evento na mesma reserva e recusado');
select throws_ok($$ select pg_temp.salvar(null, array['Bb'], 9701, p_ini => now() + interval '1 hour') $$, 'P0001', null, 'mesma area com horario sobreposto e recusada');
select lives_ok($$ select pg_temp.salvar(pg_temp.id('reserva'), array['Aa','Bb'], null, 9711) $$, 'alterar o proprio evento nao conta como sobreposto');
select lives_ok($$ select evento_salvar(pg_temp.id('reserva'), 'Aniversario', null, 9711, now(), now() + interval '3 hours', array['Aa','Cc'], null, null, array['Aa']) $$, 'salvar a partir de uma lista antiga');
select is((select string_agg(nome, ',' order by nome) from convidados where evento_id = pg_temp.id('reserva')), 'Aa,Bb,Cc', 'nome incluido por outra pessoa nesse meio-tempo fica');
select throws_ok($$ select pg_temp.salvar(pg_temp.id('reserva'), null, null, 9711) $$, 'P0001', null, 'lista nula nao apaga os nomes');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], null, 9712) $$, '42501', null, 'reserva de outra unidade e recusada');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], null, 9713) $$, 'P0001', null, 'reserva recusada nao serve');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], null, 9711, p_ini => now() + interval '2 days', p_fim => now() + interval '2 days 3 hours') $$, 'P0001', null, 'data diferente da reserva e recusada');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_fim => now() + interval '17 hours') $$, 'P0001', null, 'evento longo demais');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_ini => now() - interval '3 days', p_fim => now() - interval '3 days' + interval '2 hours') $$, 'P0001', null, 'data passada');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_ini => now() + interval '95 days', p_fim => now() + interval '95 days 2 hours') $$, 'P0001', null, 'antecedencia acima de 90 dias');
select throws_ok($$ select pg_temp.salvar(null, array['A']) $$, 'P0001', null, 'nome curto demais');
select lives_ok($$ insert into marca values ('futuro', pg_temp.salvar(null, array['Rita'], p_ini => now() + interval '10 days', p_fim => now() + interval '10 days 4 hours')) $$, 'evento futuro');
select throws_ok($$ insert into eventos (unidade_id, titulo, local_nome, inicio, fim, limite, responsavel_nome) values (1, 'Direto', 'x', now(), now() + interval '1 hour', 5, 'Eu') $$, '42501', null, 'gravar direto em eventos e negado');
select throws_ok($$ insert into convidados (evento_id, nome, nome_chave) values (pg_temp.id('festa'), 'Intruso', 'intruso') $$, '42501', null, 'gravar direto em convidados e negado');
select throws_ok($$ update convidados set chegou_em = now() $$, '42501', null, 'alterar direto e negado');
select throws_ok($$ delete from convidados $$, '42501', null, 'apagar direto e negado');
select throws_ok($$ select convidado_chegada((select min(id) from convidados where evento_id = pg_temp.id('festa'))) $$, '42501', null, 'morador nao marca chegada');
select throws_ok($$ select convidado_extra(pg_temp.id('festa'), 'Zeca', 'Moradora') $$, '42501', null, 'morador nao inclui na portaria');
select throws_ok($$ select evento_encerrar(pg_temp.id('festa')) $$, '42501', null, 'morador nao encerra');
select throws_ok($$ select evento_na_portaria(pg_temp.id('festa')) $$, '42501', null, 'funcao interna nao fica exposta');
select throws_ok($$ select evento_auditar('x', 1, 'x') $$, '42501', null, 'auditoria interna nao fica exposta');

-- VIZINHO, JURIDICO, INATIVO e ANONIMO
reset role; select pg_temp.entrar('4'); set local role authenticated;
select is((select count(*)::int from eventos), 0, 'vizinho nao ve o evento');
select is((select count(*)::int from convidados), 0, 'vizinho nao ve os convidados');
select throws_ok($$ select pg_temp.salvar(pg_temp.id('festa'), array['Intruso']) $$, '42501', null, 'vizinho nao altera');
select throws_ok($$ select evento_cancelar(pg_temp.id('festa')) $$, '42501', null, 'vizinho nao cancela');
reset role; select pg_temp.entrar('5'); set local role authenticated;
select is((select count(*)::int from eventos), 0, 'juridico nao ve eventos');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_uni => 1, p_resp => 'Eu mesmo') $$, '42501', null, 'juridico nao cria');
reset role; select pg_temp.entrar('6'); set local role authenticated;
select is((select count(*)::int from convidados), 0, 'login inativo nao ve convidados');
select throws_ok($$ select pg_temp.salvar(null, array['Aa']) $$, '42501', null, 'login inativo nao cria');
reset role; set local role anon;
select throws_ok($$ select * from convidados $$, '42501', null, 'anonimo nao le');
select throws_ok($$ select evento_cancelar(1) $$, '42501', null, 'anonimo nao executa');

-- PORTARIA
reset role; select pg_temp.entrar('1'); set local role authenticated;
select ok((select count(*) from eventos) >= 4, 'portaria ve os eventos');
insert into marca select 'ana', id from convidados where evento_id = pg_temp.id('festa') and nome_chave = 'ana souza';
select ok(convidado_chegada(pg_temp.id('ana')) is not null, 'marca a chegada');
select is(convidado_chegada(pg_temp.id('ana')), (select chegou_em from convidados where id = pg_temp.id('ana')), 'segundo toque guarda o primeiro horario');
select is((select registrado_por_nome from convidados where id = pg_temp.id('ana')), 'Porteiro E', 'fica quem registrou');
select ok(convidado_chegada(pg_temp.id('ana'), false) is null, 'desfaz a chegada');
select ok(convidado_chegada(pg_temp.id('ana')) is not null, 'marca de novo');
select lives_ok($$ insert into marca values ('zeca', convidado_extra(pg_temp.id('festa'), 'Zeca Extra', 'Moradora E')) $$, 'inclui fora da lista com quem liberou');
select throws_ok($$ select convidado_extra(pg_temp.id('festa'), 'Outro', '') $$, 'P0001', null, 'fora da lista exige quem liberou');
select throws_ok($$ select convidado_extra(pg_temp.id('festa'), 'zeca  EXTRA', 'Moradora E') $$, 'P0001', null, 'repetido na portaria e recusado');
select throws_ok($$ select convidado_chegada((select id from convidados where evento_id = pg_temp.id('futuro'))) $$, 'P0001', null, 'evento de outro dia nao recebe chegada');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_uni => 2) $$, 'P0001', null, 'a equipe informa quem pediu');
select throws_ok($$ select pg_temp.salvar(null, array['Aa'], p_resp => 'Vizinho') $$, 'P0001', null, 'a equipe informa a unidade');
select lives_ok($$ insert into marca values ('engano', convidado_extra(pg_temp.id('festa'), 'Engano', 'Moradora E')) $$, 'inclui por engano');
select ok(convidado_chegada(pg_temp.id('engano'), false) is null, 'desfaz o engano');
select is((select count(*)::int from convidados where id = pg_temp.id('engano')), 0, 'quem estava fora da lista sai ao desfazer');
select throws_ok($$ select convidado_chegada(pg_temp.id('ana'), null) $$, 'P0001', null, 'chegada nula e recusada');
select throws_ok($$ select evento_encerrar(pg_temp.id('futuro')) $$, 'P0001', null, 'nao encerra evento que nao comecou');
select lives_ok($$ insert into marca values ('equipe', pg_temp.salvar(null, array['Aa','Bb'], 9701, p_uni => 2, p_resp => 'Vizinho E')) $$, 'a equipe cadastra a pedido do morador');
select lives_ok($$ select convidado_extra(pg_temp.id('equipe'), 'Cc', 'Vizinho E') $$, 'extra ate o limite');
select throws_ok($$ select convidado_extra(pg_temp.id('equipe'), 'Dd', 'Vizinho E') $$, 'P0001', null, 'extra acima do limite e recusado');

-- MORADORA altera a lista com gente ja dentro
reset role; select pg_temp.entrar('3'); set local role authenticated;
select lives_ok($$ select pg_temp.salvar(pg_temp.id('festa'), array['Carla Nova']) $$, 'altera a lista');
select is((select string_agg(nome, ',' order by nome) from convidados where evento_id = pg_temp.id('festa')), 'Ana Souza,Carla Nova,Zeca Extra', 'quem chegou e quem foi liberado na hora ficam');
select throws_ok($$ select evento_cancelar(pg_temp.id('festa')) $$, 'P0001', null, 'nao cancela com convidado dentro');
select throws_ok($$ select pg_temp.salvar(pg_temp.id('festa'), array['Carla Nova'], 9703) $$, 'P0001', null, 'com gente dentro o local nao muda');
select throws_ok($$ select pg_temp.salvar(pg_temp.id('festa'), array['Carla Nova'], p_ini => now() + interval '1 day', p_fim => now() + interval '26 hours') $$, 'P0001', null, 'com gente dentro a data nao muda');
select lives_ok($$ select pg_temp.salvar(pg_temp.id('festa'), array['Carla Nova'], p_fim => now() + interval '5 hours') $$, 'o termino pode mudar');
select lives_ok($$ select evento_cancelar(pg_temp.id('futuro')) $$, 'cancela o futuro');
select throws_ok($$ select pg_temp.salvar(pg_temp.id('futuro'), array['Rita']) $$, 'P0001', null, 'cancelado nao se altera');

reset role; select pg_temp.entrar('1'); set local role authenticated;
select lives_ok($$ select evento_encerrar(pg_temp.id('festa')) $$, 'a portaria encerra');
select throws_ok($$ select convidado_chegada(pg_temp.id('ana')) $$, 'P0001', null, 'encerrado nao recebe chegada');

-- AUTORIZACAO com periodo
reset role; select pg_temp.entrar('3'); set local role authenticated;
insert into visitantes (id, unidade_id, nome, validade_inicio, validade_fim, varias_entradas, codigo, criado_por) values
  (9721, 1, ' Tia   Lu ', (now() at time zone 'America/Maceio')::date, (now() at time zone 'America/Maceio')::date + 3, true, 'AAA111', auth.uid()),
  (9722, 1, 'Primo Beto', null, null, false, 'AAA222', auth.uid());
select is((select validade_fim from visitantes where id = 9722), (now() at time zone 'America/Maceio')::date + 30, 'sem data final vale 30 dias, nao para sempre');
select is((select nome from visitantes where id = 9721), 'Tia Lu', 'nome da autorizacao e limpo');
select throws_ok($$ insert into visitantes (unidade_id, nome, validade_inicio, validade_fim, criado_por) values (1, 'Invertida', (now() at time zone 'America/Maceio')::date + 5, (now() at time zone 'America/Maceio')::date + 2, auth.uid()) $$, 'P0001', null, 'periodo invertido e recusado');
insert into visitantes (id, unidade_id, nome, validade_inicio, criado_em, criado_por) values (9723, 1, 'Longe', (now() at time zone 'America/Maceio')::date + 70, '2099-01-01', auth.uid());
select is((select validade_fim - (now() at time zone 'America/Maceio')::date from visitantes where id = 9723), 90, 'inicio distante sem fim para no teto de 90 dias');
select is((select criado_em from visitantes where id = 9723), now(), 'a data de criacao vem do banco');
select throws_ok($$ update visitantes set varias_entradas = true where id = 9722 $$, 'P0001', null, 'depois de criada o morador so cancela');
reset role; select pg_temp.entrar('1'); set local role authenticated;
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (9731, 'Tia Lu', 'recusou'), (9732, 'Primo Beto', 'recusou');
insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9731, 1, 'x1', 'pre_autorizacao', 9721), (9732, 1, 'x1', 'pre_autorizacao', 9722);
select is((select string_agg(status, ',' order by id) from visitantes where id in (9721, 9722)), 'autorizado,utilizado', 'so a de uma entrada vira utilizada');
select lives_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9731, 1, 'x1', 'pre_autorizacao', 9721) $$, 'segunda entrada no periodo passa');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9732, 1, 'x1', 'pre_autorizacao', 9721) $$, 'P0001', null, 'a autorizacao nao serve para outra pessoa');
select throws_ok($$ insert into visitantes (unidade_id, nome, varias_entradas) values (1, 'Eterna', true) $$, '23514', null, 'nem a equipe cria varias entradas sem data final');
insert into visitantes (id, unidade_id, nome, criado_por_nome, validade_fim) values (9724, 1, 'Da equipe', 'Moradora E', (now() at time zone 'America/Maceio')::date);
select is((select criado_por_nome from visitantes where id = 9724), 'Porteiro E', 'a equipe nao assina pelo morador');
update visitantes set criado_por_nome = 'Moradora E', criado_em = '2099-01-01' where id = 9724;
select is((select criado_por_nome || (criado_em = now()) from visitantes where id = 9724), 'Porteiro Etrue', 'autor e data nao mudam depois');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9732, 1, 'x1', 'pre_autorizacao', 9722) $$, 'P0001', null, 'a de uma entrada nao serve duas vezes');
reset role; select pg_temp.entrar('3'); set local role authenticated;
update visitantes set status = 'cancelado' where id = 9721;
reset role; select pg_temp.entrar('1'); set local role authenticated;
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9731, 1, 'x1', 'pre_autorizacao', 9721) $$, 'P0001', null, 'cancelada pelo morador deixa de valer');

-- AUDITORIA sem nomes e RETENCAO
reset role;
select is((select count(*)::int from auditoria where entidade = 'evento' and descricao ~* 'ana|zeca|carla|aniversario'), 0, 'a auditoria nao leva titulo nem convidado');
select ok((select count(*) from auditoria where entidade = 'evento' and ator_id is not null) >= 5, 'a auditoria tem autor');
update eventos set inicio = now() - interval '100 days', fim = now() - interval '100 days' + interval '2 hours' where id = pg_temp.id('festa');
select pg_temp.entrar('3'); set local role authenticated;
select is((select count(*)::int from eventos where id = pg_temp.id('festa')), 0, 'evento antigo sai da tela do morador');
reset role; select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true); set local role service_role;
select is((visitas_aplicar_retencao(90) ->> 'eventos')::int, 1, 'a retencao apaga o evento antigo');
reset role;
select is((select count(*)::int from convidados where evento_id = pg_temp.id('festa')), 0, 'os convidados saem junto');
select ok(exists (select 1 from eventos where id = pg_temp.id('equipe')), 'o evento recente fica');

select * from finish();
rollback;
