-- Testes do lote 3 de seguranca: o que o morador pode gravar em reservas, chamados,
-- visitantes, familia e enquetes; auditoria e consentimento como prova; RPCs da IA.
-- Roda dentro de uma transacao desfeita no fim; ver db/testes/rodar.sh.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(29);

-- Pessoas: A (proprietario da unidade 1), D (dependente com login na unidade 1),
-- I (inquilino com login na unidade 1), B (unidade 2), S (sindico), X (superadmin).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-00000000000a', 'a@teste.local'),
  ('00000000-0000-0000-0000-00000000000d', 'd@teste.local'),
  ('00000000-0000-0000-0000-00000000000b', 'b@teste.local'),
  ('00000000-0000-0000-0000-00000000000e', 'i@teste.local'),
  ('00000000-0000-0000-0000-00000000000c', 's@teste.local'),
  ('00000000-0000-0000-0000-0000000000ff', 'x@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-00000000000a', 'a@teste.local', 'Ana', 'morador', 1, true),
  ('00000000-0000-0000-0000-00000000000d', 'd@teste.local', 'Davi', 'morador', 1, true),
  ('00000000-0000-0000-0000-00000000000b', 'b@teste.local', 'Bia', 'morador', 2, true),
  ('00000000-0000-0000-0000-00000000000e', 'i@teste.local', 'Ivo', 'morador', 1, true),
  ('00000000-0000-0000-0000-00000000000c', 's@teste.local', 'Sergio', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000ff', 'x@teste.local', 'Vendedor', 'superadmin', null, true);
insert into moradores (id, unidade_id, tipo, nome, telefone, user_id) values
  (8001, 1, 'proprietario', 'Ana', null, '00000000-0000-0000-0000-00000000000a'),
  (8002, 1, 'dependente', 'Davi', null, '00000000-0000-0000-0000-00000000000d'),
  (8003, 1, 'inquilino', 'Ivo', null, '00000000-0000-0000-0000-00000000000e'),
  (8004, 1, 'dependente', 'Familiar sem login', null, null);

insert into areas_comuns (id, nome, valor_reserva, criterio_reserva) values
  (7001, 'Salao', 150, 'uma_bloqueia');
insert into enquetes (id, titulo, encerrada) values (6001, 'Aberta', false), (6002, 'Encerrada', true);
insert into enquete_opcoes (id, enquete_id, texto) values (6101, 6001, 'Sim'), (6102, 6002, 'Sim');
insert into consentimentos (id, morador_id, unidade_id, finalidade) overriding system value values
  (5001, 8001, 1, 'imagem_identificacao');

create function pg_temp.entrar(uid text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', uid, true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;

-- RESERVAS
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
insert into reservas (id, area_id, unidade_id, data, status, valor)
  values (4001, 7001, 1, current_date + 10, 'confirmada', 0);
select is((select status || '/' || valor from reservas where id = 4001), 'solicitada/150.00',
  'reserva do morador entra como solicitada e com o valor da area');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (7001, 1, current_date - 1) $$,
  'P0001', 'A data da reserva já passou.', 'morador nao reserva data passada');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (7001, 1, current_date + 20) $$,
  'P0001', null, 'area de uma reserva por vez bloqueia a segunda');
select throws_ok($$ update reservas set status = 'confirmada' where id = 4001 $$,
  'P0001', 'O morador só pode cancelar a reserva.', 'morador nao confirma a propria reserva');
select throws_ok($$ update reservas set data = current_date + 30 where id = 4001 $$,
  'P0001', 'O morador só pode cancelar a reserva.', 'morador nao muda a data da reserva');
update reservas set status = 'cancelada' where id = 4001;
select is((select status from reservas where id = 4001), 'cancelada', 'morador cancela a propria reserva');
reset role;
select pg_temp.entrar('00000000-0000-0000-0000-00000000000c');
set local role authenticated;
update reservas set status = 'confirmada' where id = 4001;
select is((select status from reservas where id = 4001), 'confirmada', 'sindico confirma a reserva');
reset role;

-- CHAMADOS
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
insert into chamados (id, unidade_id, titulo, status, resposta) values (3001, 1, 'Vazamento', 'resolvido', 'feito');
select is((select status || '/' || coalesce(resposta, '-') from chamados where id = 3001), 'aberto/-',
  'chamado do morador entra aberto e sem resposta');
select throws_ok($$ update chamados set status = 'resolvido' where id = 3001 $$,
  'P0001', 'O morador só pode cancelar o chamado.', 'morador nao resolve o proprio chamado');
update chamados set status = 'cancelado', atualizado_em = now() where id = 3001;
select is((select status from chamados where id = 3001), 'cancelado', 'morador cancela o proprio chamado');

-- VISITANTES
insert into visitantes (id, unidade_id, nome, status) values (2001, 1, 'Visita', 'utilizado');
select is((select status from visitantes where id = 2001), 'autorizado', 'autorizacao do morador entra como autorizada');
select throws_ok($$ update visitantes set validade_fim = current_date + 365 where id = 2001 $$,
  'P0001', 'O morador só pode cancelar a autorização.', 'morador nao estende a validade');
update visitantes set status = 'cancelado' where id = 2001;
select is((select status from visitantes where id = 2001), 'cancelado', 'morador cancela a autorizacao');
reset role;

-- FAMILIA (sessao do dependente D)
select pg_temp.entrar('00000000-0000-0000-0000-00000000000d');
set local role authenticated;
select throws_ok($$ insert into moradores (unidade_id, tipo, nome, user_id)
  values (1, 'dependente', 'Intruso', '00000000-0000-0000-0000-00000000000b') $$,
  'P0001', 'O vínculo com login é feito pela gestão.', 'morador nao cria cadastro ja ligado a um login');
update moradores set cpf = '00000000000' where id = 8001;
select is((select cpf from moradores where id = 8001), null, 'dependente nao altera o proprietario');
select throws_ok($$ update moradores set cpf = '00000000000' where id = 8003 $$,
  'P0001', null, 'dependente nao altera o inquilino que tem login');
select throws_ok($$ delete from moradores where id = 8003 $$,
  'P0001', null, 'dependente nao apaga o inquilino que tem login');
update moradores set telefone = '79999990000' where id = 8002;
select is((select telefone from moradores where id = 8002), '79999990000', 'morador edita o proprio cadastro');
update moradores set telefone = '79988880000' where id = 8004;
select is((select telefone from moradores where id = 8004), '79988880000', 'morador edita familiar sem login');
reset role;

-- ENQUETES (sessao de A)
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select throws_ok($$ insert into enquete_votos (enquete_id, opcao_id, usuario_id)
  values (6002, 6102, '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'nao vota em enquete encerrada');
select throws_ok($$ insert into enquete_votos (enquete_id, opcao_id, usuario_id)
  values (6001, 6102, '00000000-0000-0000-0000-00000000000a') $$,
  '42501', null, 'nao vota com opcao de outra enquete');
select lives_ok($$ insert into enquete_votos (enquete_id, opcao_id, usuario_id)
  values (6001, 6101, '00000000-0000-0000-0000-00000000000a') $$, 'voto valido em enquete aberta');

-- AUDITORIA
insert into auditoria (acao, entidade, ator_id, ator_nome, papel)
  values ('registrar', 'teste', '00000000-0000-0000-0000-00000000000a', 'Sindico Falso', 'sindico');
reset role;
select is((select papel || '/' || ator_nome from auditoria where entidade = 'teste'), 'morador/Ana',
  'auditoria grava papel e nome reais de quem fez');
select pg_temp.entrar('00000000-0000-0000-0000-0000000000ff');
set local role authenticated;
select throws_ok($$ delete from auditoria $$, '42501', null, 'nem o superadmin apaga a auditoria');
select throws_ok($$ update auditoria set descricao = 'x' $$, '42501', null, 'nem o superadmin altera a auditoria');
reset role;

-- CONSENTIMENTOS
select pg_temp.entrar('00000000-0000-0000-0000-00000000000c');
set local role authenticated;
select throws_ok($$ delete from consentimentos where id = 5001 $$, '42501', null, 'gestao nao apaga a prova de consentimento');
select throws_ok($$ update consentimentos set finalidade = 'biometria_facial' where id = 5001 $$,
  'P0001', 'O consentimento registrado só pode ser revogado.', 'gestao nao reescreve o consentimento');
reset role;
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
update consentimentos set concedido = false where id = 5001;
reset role;
select ok((select not concedido and revogado_em is not null from consentimentos where id = 5001),
  'titular revoga o proprio consentimento e a data fica registrada');

-- RPCs da IA fechadas para a chave publishable
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select throws_ok($$ select * from buscar_documentos(array_fill(0, array[1536])::vector, 5, 0.0, array['contrato']) $$,
  '42501', null, 'usuario logado nao chama buscar_documentos direto');
reset role;

select * from finish();
rollback;
