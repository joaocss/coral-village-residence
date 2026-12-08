-- Testes de db/visitas-plantao.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(32);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000f1', 'portaria.p@teste.local'),
  ('00000000-0000-0000-0000-0000000000f3', 'sindico.p@teste.local'),
  ('00000000-0000-0000-0000-0000000000f4', 'morador.p@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000f1', 'portaria.p@teste.local', 'Porteiro P', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000f3', 'sindico.p@teste.local', 'Sindico P', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000f4', 'morador.p@teste.local', 'Morador P', 'morador', 1, true);
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000f' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000f' || n, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.sair() returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true);
$$;

-- ESCALA: 6h e 18h de Aracaju, abrindo 30 minutos antes.
select is(plantao_da_conferencia('2026-12-08 05:29-03'), '2026-12-07 18:00-03'::timestamptz, '5h29 ainda e o plantao da noite');
select is(plantao_da_conferencia('2026-12-08 05:30-03'), '2026-12-08 06:00-03'::timestamptz, '5h30 abre a conferencia das 6h');
select is(plantao_da_conferencia('2026-12-08 12:00-03'), '2026-12-08 06:00-03'::timestamptz, 'meio-dia e o plantao das 6h');
select is(plantao_da_conferencia('2026-12-08 17:29-03'), '2026-12-08 06:00-03'::timestamptz, '17h29 ainda e o plantao do dia');
select is(plantao_da_conferencia('2026-12-08 17:30-03'), '2026-12-08 18:00-03'::timestamptz, '17h30 abre a conferencia das 18h');
select is(plantao_da_conferencia('2026-12-08 23:50-03'), '2026-12-08 18:00-03'::timestamptz, 'perto da meia-noite nao vira o dia');
select is(plantao_da_conferencia('2026-12-09 00:10-03'), '2026-12-08 18:00-03'::timestamptz, 'depois da meia-noite segue o plantao das 18h');

-- PENDENCIAS, com datas fixas.
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (9681, 'Gisele Prado', 'recusou'), (9682, 'Hugo Reis', 'recusou');
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, entrada_em, saida_em) values
  (9781, 9681, 1, 'Morador P', 'interfone', '2026-12-08 10:00-03', null),
  (9782, 9681, 1, 'Morador P', 'interfone', '2026-12-08 10:00-03', '2026-12-08 11:00-03'),
  (9783, 9682, null, 'Sindico P', 'administracao', '2026-12-08 17:45-03', null);
select is(visitas_a_conferir('2026-12-08 12:00-03') -> 'visitas', '[]'::jsonb, 'quem entrou neste plantao nao esta pendente');
select is(visitas_a_conferir('2026-12-08 17:50-03') -> 'visitas', '[9781]'::jsonb, 'antes da troca: so quem ja estava dentro');
select is(visitas_a_conferir('2026-12-08 18:01-03') -> 'visitas', '[9781, 9783]'::jsonb, 'depois da troca: todos que entraram antes');
select is((visitas_a_conferir('2026-12-08 18:01-03') ->> 'plantao_em')::timestamptz, '2026-12-08 18:00-03'::timestamptz, 'informa o plantao');
insert into visitas_conferencias (visita_id, plantao_em, resultado) values (9781, '2026-12-08 18:00-03', 'dentro');
select is(visitas_a_conferir('2026-12-08 18:01-03') -> 'visitas', '[9783]'::jsonb, 'conferida sai da lista');
select is(visitas_a_conferir('2026-12-09 06:01-03') -> 'visitas', '[9781, 9783]'::jsonb, 'no plantao seguinte volta para a lista');
delete from visitas_conferencias;

-- CONFERIR, com a hora de agora.
update visitas set entrada_em = now() - interval '2 days' where id in (9781, 9783);
delete from visitantes_correcoes;
select pg_temp.entrar('1');
set local role authenticated;
select is(jsonb_array_length(visitas_a_conferir() -> 'visitas'), 2, 'portaria ve as pendencias');
select is(conferir_visita(9781, 'dentro'), 'ok', 'portaria confirma que continua dentro');
select is(conferir_visita(9781, 'dentro'), 'ja_conferida', 'segundo toque nao duplica');
select is((select conferido_por_nome || '|' || resultado from visitas_conferencias where visita_id = 9781), 'Porteiro P|dentro', 'autor vem do login');
select is((select saida_em from visitas where id = 9781), null, 'continuar dentro nao mexe na saida');
select is(conferir_visita(9783, 'saiu'), 'ok', 'portaria registra que ja tinha saido');
select is((select saida_registrada_por_nome from visitas where id = 9783), 'Porteiro P', 'saida leva o nome do porteiro');
select ok((select v.saida_em = c.conferido_em from visitas v join visitas_conferencias c on c.visita_id = v.id where v.id = 9783), 'saida tem a hora da conferencia');
select is(conferir_visita(9783, 'saiu'), 'ja_saiu', 'quem ja saiu nao e conferido de novo');
select is(visitas_a_conferir() -> 'visitas', '[]'::jsonb, 'nada mais pendente');
select throws_ok($$ select conferir_visita(9781, 'talvez') $$, 'P0001', null, 'resultado invalido e recusado');
select throws_ok($$ insert into visitas_conferencias (visita_id, plantao_em, resultado) values (9781, now(), 'dentro') $$, '42501', null, 'portaria nao grava direto');
select throws_ok($$ delete from visitas_conferencias $$, '42501', null, 'portaria nao apaga conferencia');
reset role;
select is((select count(*) from visitantes_correcoes)::int, 0, 'conferencia nao vira correcao');
select is((select count(*) from auditoria where entidade = 'visita' and acao = 'confirmar' and ator_nome = 'Porteiro P'
            and descricao !~* '(gisele|hugo)')::int, 2, 'conferencias auditadas sem o nome do visitante');

select pg_temp.entrar('4');
set local role authenticated;
select is((select count(*) from visitas_conferencias)::int + jsonb_array_length(visitas_a_conferir() -> 'visitas'), 0, 'morador nao ve conferencia');
select throws_ok($$ select conferir_visita(9781, 'saiu') $$, '42501', null, 'morador nao confere');
reset role;
select pg_temp.sair();
set local role anon;
select throws_ok($$ select visitas_a_conferir() $$, '42501', null, 'anonimo nao consulta');
reset role;
set local role service_role;
select lives_ok($$ select visitas_a_conferir() $$, 'Worker consulta as pendencias');
reset role;

select * from finish();
rollback;
