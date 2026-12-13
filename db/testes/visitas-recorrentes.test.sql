-- Testes de db/visitas-recorrentes.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(44);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.r@teste.local'),
  ('00000000-0000-0000-0000-0000000000e3', 'sindico.r@teste.local'),
  ('00000000-0000-0000-0000-0000000000e4', 'morador1.r@teste.local'),
  ('00000000-0000-0000-0000-0000000000e5', 'morador2.r@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.r@teste.local', 'Porteiro R', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000e3', 'sindico.r@teste.local', 'Sindico R', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000e4', 'morador1.r@teste.local', 'Moradora R', 'morador', 1, true),
  ('00000000-0000-0000-0000-0000000000e5', 'morador2.r@teste.local', 'Morador Dois R', 'morador', 2, true);
insert into moradores (id, unidade_id, tipo, nome) values
  (9801, 1, 'proprietario', 'Moradora R'), (9802, 2, 'proprietario', 'Morador Dois R');

create temp table marca (chave text primary key, valor text);
grant all on marca to authenticated, anon, service_role;
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000e' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000e' || n, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.sair() returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true);
$$;
create function pg_temp.hoje() returns date language sql as $$ select (now() at time zone 'America/Maceio')::date $$;

-- PORTARIA cadastra as pessoas.
select pg_temp.entrar('1');
set local role authenticated;
insert into marca values ('f1', reservar_foto_visitante()), ('f2', reservar_foto_visitante());
insert into pessoas_visitantes (id, nome, foto_caminho, documento_tipo, documento_numero)
  select 9851, 'Dora Diarista', valor, 'cpf', '11122233344' from marca where chave = 'f1';
insert into pessoas_visitantes (id, nome, foto_caminho) select 9852, 'Rui', valor from marca where chave = 'f2';
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (9853, 'Sergio Sem Foto', 'recusou');
insert into pessoas_visitantes (id, nome, menor) values (9854, 'Crianca R', true);

-- CADASTRO do recorrente.
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9853, 1, 'Moradora R', 'interfone', pg_temp.hoje() + 30) $$, 'P0001', null, 'sem foto nao vira recorrente');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9854, 1, 'Moradora R', 'interfone', pg_temp.hoje() + 30) $$, 'P0001', null, 'menor nao vira recorrente');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, tipo, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9852, 1, 'prestador', 'Moradora R', 'interfone', pg_temp.hoje() + 30) $$, 'P0001', null, 'prestador recorrente exige documento e nome completo');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9851, 1, 'Moradora R', 'interfone', pg_temp.hoje() + 91) $$, 'P0001', null, 'validade acima de 90 dias e recusada');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9851, 1, 'Moradora R', 'interfone', pg_temp.hoje() - 1) $$, 'P0001', null, 'validade no passado e recusada');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizado_por_morador_id, autorizacao_meio, valido_ate)
  values (9851, 1, 'Morador Dois R', 9802, 'interfone', pg_temp.hoje() + 30) $$, 'P0001', null, 'morador de outra unidade nao autoriza');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, tipo, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9851, 1, 'entrega', 'Moradora R', 'interfone', pg_temp.hoje() + 30) $$, '23514', null, 'entregador nunca e recorrente');
select lives_ok($$ insert into visitantes_recorrentes (id, pessoa_id, unidade_id, tipo, autorizado_por_nome, autorizado_por_morador_id,
    autorizacao_meio, valido_ate, criado_por, criado_por_nome, encerrado_em)
  values (9901, 9851, 1, 'prestador', '  Moradora   R ', 9801, 'interfone', pg_temp.hoje() + 30,
    '00000000-0000-0000-0000-0000000000e3', 'Falso', now()) $$, 'portaria cadastra o recorrente');
select is((select criado_por_nome || '|' || autorizado_por_nome || '|' || coalesce(encerrado_em::text, 'ativo') from visitantes_recorrentes where id = 9901),
  'Porteiro R|Moradora R|ativo', 'autor vem do login e nasce ativo');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9851, 1, 'Moradora R', 'telefone', pg_temp.hoje() + 10) $$, '23505', null, 'um recorrente ativo por pessoa e unidade');
select lives_ok($$ insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9902, 9851, 2, 'Morador Dois R', 'whatsapp', pg_temp.hoje() + 90) $$, 'a mesma pessoa pode ser recorrente em outra unidade');

-- ENTRADA: os dados vem do cadastro, nao do que o painel mandou.
insert into visitas (id, pessoa_id, recorrente_id, unidade_id, tipo, liberado_por_nome, liberacao_meio)
  values (9951, 9851, 9901, 2, 'visitante', 'Inventado', 'interfone');
select is((select unidade_id || '|' || tipo || '|' || liberado_por_nome || '|' || liberacao_meio || '|' || liberado_por_morador_id from visitas where id = 9951),
  '1|prestador|Moradora R|recorrente|9801', 'unidade, tipo e quem liberou vem do recorrente');
select is((select registrado_por_nome || '|' || coalesce(saida_em::text, 'dentro') from visitas where id = 9951),
  'Porteiro R|dentro', 'porteiro e horario continuam vindo do banco');
select throws_ok($$ insert into visitas (pessoa_id, recorrente_id, unidade_id, liberado_por_nome, liberacao_meio)
  values (9852, 9901, 1, 'Moradora R', 'recorrente') $$, 'P0001', null, 'recorrente de outra pessoa e recusado');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio)
  values (9851, 1, 'Moradora R', 'recorrente') $$, 'P0001', null, 'meio recorrente sem o cadastro e recusado');
update visitas set recorrente_id = 9902, observacao = 'ok' where id = 9951;
select is((select recorrente_id from visitas where id = 9951), 9901::bigint, 'o vinculo com o recorrente nao e trocado depois');
update visitas set saida_em = now() where id = 9951;
select is((select saida_registrada_por_nome from visitas where id = 9951), 'Porteiro R', 'saida em um toque, com o nome do porteiro');

-- RENOVAR.
select lives_ok($$ update visitantes_recorrentes set valido_ate = pg_temp.hoje() + 60, autorizacao_meio = 'telefone' where id = 9901 $$,
  'portaria renova com nova confirmacao');
select throws_ok($$ update visitantes_recorrentes set valido_ate = pg_temp.hoje() + 120 where id = 9901 $$, 'P0001', null, 'renovacao acima de 90 dias e recusada');
update visitantes_recorrentes set pessoa_id = 9852, unidade_id = 2, criado_por_nome = 'Outro' where id = 9901;
select is((select pessoa_id || '|' || unidade_id || '|' || criado_por_nome from visitantes_recorrentes where id = 9901),
  '9851|1|Porteiro R', 'pessoa, unidade e autor nao mudam');
select throws_ok($$ delete from visitantes_recorrentes where id = 9901 $$, '42501', null, 'ninguem apaga recorrente pelo painel');
reset role;

-- VENCIDO (a data e ajustada fora do painel).
select pg_temp.sair();
update visitantes_recorrentes set valido_ate = pg_temp.hoje() - 1 where id = 9902;
select pg_temp.entrar('1');
set local role authenticated;
select throws_ok($$ insert into visitas (pessoa_id, recorrente_id, liberado_por_nome, liberacao_meio)
  values (9851, 9902, 'x', 'recorrente') $$, 'P0001', null, 'recorrente vencido nao libera a entrada rapida');
update visitantes_recorrentes set valido_ate = pg_temp.hoje() + 10 where id = 9902;
insert into visitas (id, pessoa_id, recorrente_id, liberado_por_nome, liberacao_meio) values (9952, 9851, 9902, 'xx', 'recorrente');
select is((select unidade_id || '|' || tipo from visitas where id = 9952), '2|visitante', 'renovado volta a liberar');

-- ENCERRAR.
update visitantes_recorrentes set encerrado_em = '2000-01-01', autorizado_por_nome = 'Outro Nome', encerrado_por_nome = 'Falso' where id = 9902;
select is((select encerrado_por_nome || '|' || autorizado_por_nome || '|' || (encerrado_em > now() - interval '1 minute')::text from visitantes_recorrentes where id = 9902),
  'Porteiro R|Morador Dois R|true', 'encerrar grava autor e hora do banco e nao reescreve o resto');
select throws_ok($$ update visitantes_recorrentes set valido_ate = pg_temp.hoje() + 5 where id = 9902 $$, 'P0001', null, 'encerrado nao e reaberto');
select throws_ok($$ insert into visitas (pessoa_id, recorrente_id, liberado_por_nome, liberacao_meio)
  values (9851, 9902, 'xx', 'recorrente') $$, 'P0001', null, 'recorrente encerrado nao libera');
select lives_ok($$ insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9903, 9851, 2, 'Morador Dois R', 'presencial', pg_temp.hoje() + 15) $$, 'depois de encerrado, pode cadastrar de novo');

-- Sem foto, a conferencia rapida nao vale.
update pessoas_visitantes set foto_caminho = null, sem_foto_motivo = 'outro' where id = 9851;
select throws_ok($$ insert into visitas (pessoa_id, recorrente_id, liberado_por_nome, liberacao_meio)
  values (9851, 9903, 'xx', 'recorrente') $$, 'P0001', null, 'recorrente que ficou sem foto volta para o formulario');
reset role;

-- AUDITORIA e historico.
select is((select count(*) from auditoria where entidade = 'visitante_recorrente' and ator_nome = 'Porteiro R'
            and descricao !~* '(dora|diarista|moradora)')::int, 6, 'cadastro, renovacao e encerramento auditados sem nome');
select is((select string_agg(acao, ',' order by id) from auditoria where entidade = 'visitante_recorrente'),
  'registrar,registrar,atualizar,atualizar,cancelar,registrar', 'cada acao com o seu tipo');
select is((select count(*) from auditoria where entidade = 'visita' and descricao like 'Entrada de recorrente:%')::int, 2, 'entrada de recorrente e auditada como visita');
select is((select count(*) from visitantes_correcoes where pessoa_id = 9851 and campo = 'recorrente')::int, 7, 'historico guarda antes e depois');
select is((select count(*) from visitantes_correcoes where pessoa_id = 9851 and campo = 'recorrente' and depois = 'encerrado' and antes like '%Morador Dois R%')::int,
  1, 'encerramento guarda o que valia antes');

-- MORADOR: ve os recorrentes da propria unidade, sem foto e sem documento.
select pg_temp.entrar('4');
set local role authenticated;
select is((select string_agg(nome || '|' || tipo, ',') from recorrentes_da_minha_unidade()), 'Dora Diarista|prestador', 'morador ve o recorrente da unidade');
select is((select count(*) from visitantes_recorrentes)::int, 0, 'morador nao le a tabela');
select throws_ok($$ insert into visitantes_recorrentes (pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate)
  values (9852, 1, 'Moradora R', 'presencial', pg_temp.hoje() + 5) $$, '42501', null, 'morador nao cadastra recorrente');
select is((select count(*) from visitas_da_minha_unidade() where liberacao_meio = 'recorrente')::int, 1, 'a entrada do recorrente aparece para o morador');
reset role;
select pg_temp.entrar('5');
set local role authenticated;
select is((select count(*) from recorrentes_da_minha_unidade())::int, 1, 'outra unidade ve so o seu, sem o encerrado');
reset role;
select pg_temp.sair();
set local role anon;
select throws_ok($$ select * from recorrentes_da_minha_unidade() $$, '42501', null, 'anonimo nao consulta');
reset role;
select pg_temp.entrar('3');
set local role authenticated;
select is((select count(*) from visitantes_recorrentes)::int, 3, 'sindico ve todos, inclusive o encerrado');
reset role;
select pg_temp.sair();

-- RETENCAO: recorrente ativo segura a pessoa; vencido ou encerrado nao.
insert into pessoas_visitantes (id, nome, sem_foto_motivo, criado_em) values
  (9861, 'Antiga Ativa', 'outro', now() - interval '200 days'),
  (9862, 'Antiga Vencida', 'outro', now() - interval '200 days'),
  (9863, 'Vencida Ha Pouco', 'outro', now() - interval '200 days'),
  (9864, 'Encerrada Que Voltou', 'outro', now() - interval '200 days');
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, entrada_em) values
  (9961, 9861, 1, 'Moradora R', 'interfone', now() - interval '100 days'),
  (9964, 9864, 1, 'Moradora R', 'interfone', now() - interval '10 days');
insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate, encerrado_em) values
  (9911, 9861, 1, 'Moradora R', 'interfone', pg_temp.hoje() + 5, null),
  (9912, 9862, 1, 'Moradora R', 'interfone', pg_temp.hoje() - 100, null),
  (9913, 9863, 1, 'Moradora R', 'interfone', pg_temp.hoje() - 10, null),
  (9914, 9864, 1, 'Moradora R', 'interfone', pg_temp.hoje() + 5, now() - interval '100 days');
set local role service_role;
select is(visitas_aplicar_retencao(90) - 'eventos', '{"visitas": 1, "pessoas": 2, "recorrentes": 2, "autorizacoes": 0}'::jsonb, 'retencao conta o que apagou');
reset role;
select is((select string_agg(id::text, ',' order by id) from pessoas_visitantes where id between 9861 and 9864), '9861,9864',
  'fica quem tem recorrente ativo e quem voltou ha pouco');
select is((select string_agg(id::text, ',' order by id) from visitantes_recorrentes where id between 9911 and 9914), '9911',
  'recorrente vencido ou encerrado ha mais de 90 dias sai');
select is((select count(*) from visitas where id = 9961)::int, 0, 'a visita antiga do recorrente ativo sai do mesmo jeito');

select * from finish();
rollback;
