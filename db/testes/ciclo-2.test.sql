-- Testes de db/ciclo-2-antes.sql e db/ciclo-2-depois.sql. Roda dentro de uma transacao
-- desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select no_plan();
select set_config('storage.allow_delete_query', 'true', true);

insert into auth.users (id, email) select ('00000000-0000-0000-0000-000000000d' || lpad(n::text, 2, '0'))::uuid, 'cd' || n || '@teste.local' from generate_series(1,18) n;
-- Unidade 1: dono que mora. Unidade 2: alugada. Unidade 3: inquilino, com o dono sem a marca.
insert into perfis (id, email, nome, papel, unidade_id, ativo)
select ('00000000-0000-0000-0000-000000000d' || n)::uuid, 'cd' || n || '@teste.local', nome, papel, uni, ativo from (values
  ('01', 'Porteiro D', 'portaria', null::bigint, true), ('02', 'Sindica D', 'sindico', null, true),
  ('03', 'Dona Comum', 'morador', 1, true), ('04', 'Dono Fora', 'morador', 2, true),
  ('05', 'Inquilino D', 'morador', 2, true), ('06', 'Esposa D', 'morador', 2, true),
  ('07', 'Superadmin D', 'superadmin', null, true), ('08', 'Juridico D', 'juridico', null, true),
  ('09', 'Conselheiro D', 'gestao', null, true), ('10', 'Subsindico D', 'subsindico', null, true),
  ('11', 'Administradora D', 'administradora', null, true), ('12', 'Inativa D', 'morador', 1, false),
  ('13', 'Supervisor D', 'supervisor', null, true), ('14', 'Sem Cadastro', 'morador', 2, true),
  ('15', 'Dona Que Mora', 'morador', 2, true), ('16', 'Dono Com 2FA', 'morador', 2, true),
  ('17', 'Inquilino Comum', 'morador', 3, true), ('18', 'Engenheira D', 'engenheiro', null, true)) t(n, nome, papel, uni, ativo);
insert into auth.mfa_factors (user_id, status) values ('00000000-0000-0000-0000-000000000d16', 'verified');

create function pg_temp.entrar(n text, aal text default 'aal1') returns void language sql as $$
  select set_config('request.jwt.claim.sub', case when n = '00' then '' else '00000000-0000-0000-0000-000000000d' || n end, true),
         set_config('request.jwt.claims', case when n = '00' then '' else
           json_build_object('sub', '00000000-0000-0000-0000-000000000d' || n, 'role', 'authenticated', 'aal', aal)::text end, true);
$$;
create function pg_temp.uid(n text) returns uuid language sql as $$ select ('00000000-0000-0000-0000-000000000d' || n)::uuid $$;
create function pg_temp.hoje() returns date language sql as $$ select (now() at time zone 'America/Maceio')::date $$;
create function pg_temp.linhas(comando text) returns int language plpgsql as $$
declare n int; begin execute comando; get diagnostics n = row_count; return n; end $$;
create function pg_temp.ultima(p_entidade text, p_num bigint) returns text language sql security definer as $$
  select acao || '|' || descricao || '|' || coalesce(ator_nome, '-') from public.auditoria
   where entidade = p_entidade and entidade_id is not distinct from p_num order by id desc limit 1 $$;
create function pg_temp.uni(n bigint) returns text language sql security definer as $$ select identificador from public.unidades where id = n $$;
create function pg_temp.adv(p_id bigint) returns advertencias language sql security definer as $$ select * from public.advertencias where id = p_id $$;
-- O que o morador enxerga em cada tabela, so das linhas deste teste.
create function pg_temp.ve() returns text language sql as $$
  select concat_ws(' ', 'enc', (select count(*) from encomendas where id between 88000 and 88999),
    'vis', (select count(*) from visitantes where id between 88000 and 88999), 'res', (select count(*) from reservas where id between 88000 and 88999),
    'eve', (select count(*) from eventos where id between 88000 and 88999), 'con', (select count(*) from convidados where id between 88000 and 88999),
    'vei', (select count(*) from veiculos where id between 88000 and 88999), 'cob', (select count(*) from cobrancas where id between 88000 and 88999),
    'adv', (select count(*) from advertencias where id between 88000 and 88999), 'cha', (select count(*) from chamados where id between 88000 and 88999),
    'mor', (select count(*) from moradores where id between 88000 and 88999), 'ent', (select count(*) from visitas_da_minha_unidade(90)),
    'rec', (select count(*) from recorrentes_da_minha_unidade()),
    'fot', (select count(*) from storage.objects where bucket_id in ('encomendas','moradores-fotos') and name like '%/d-%')) $$;

insert into moradores (id, unidade_id, tipo, nome, cpf, email, telefone, user_id, contrato_inicio, foto_url) values
  (88001, 1, 'proprietario', 'Dona Comum', '111', 'cd3@teste.local', '7991', pg_temp.uid('03'), null, '1/d-dona.jpg'),
  (88002, 1, 'dependente', 'Filho Comum', null, null, null, null, null, null),
  (88011, 2, 'proprietario', 'Dono Fora', '222', 'cd4@teste.local', '7992', pg_temp.uid('04'), null, '2/d-dono.jpg'),
  (88012, 2, 'inquilino', 'Inquilino D', '333', 'cd5@teste.local', '7993', pg_temp.uid('05'), pg_temp.hoje() - 10, '2/d-inquilino.jpg'),
  (88013, 2, 'dependente', 'Esposa D', null, 'cd6@teste.local', null, pg_temp.uid('06'), null, null),
  (88014, 2, 'proprietario', 'Dona Que Mora', null, null, null, pg_temp.uid('15'), null, null),
  (88015, 2, 'inquilino', 'Irmao D', null, null, null, null, null, null),
  (88016, 2, 'proprietario', 'Dono Com 2FA', null, null, null, pg_temp.uid('16'), null, null),
  (88021, 3, 'proprietario', 'Dono Tres', null, 'sem arroba', '7994', null, null, null),
  (88022, 3, 'inquilino', 'Inquilino Comum', null, null, null, pg_temp.uid('17'), pg_temp.hoje() - 10, null);

insert into areas_comuns (id, nome) values (88050, 'Quadra D');
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (88060, 'Visita D', 'recusou'), (88061, 'Diarista D', 'recusou');
-- Uma linha de 30 dias atras e uma de hoje por unidade.
insert into encomendas (id, unidade_id, recebida_em) select 88100 + u * 10 + i, u, now() - d * interval '1 day' from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into visitantes (id, unidade_id, nome, criado_em, validade_fim) select 88100 + u * 10 + i, u, 'V', now() - d * interval '1 day', pg_temp.hoje() + 5 from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into reservas (id, area_id, unidade_id, data, criado_em) select 88100 + u * 10 + i, 88050, u, pg_temp.hoje() + u * 5 + i, now() - d * interval '1 day' from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into eventos (id, unidade_id, titulo, local_nome, inicio, fim, limite, responsavel_nome, criado_em) select 88100 + u * 10 + i, u, 'Festa', 'Apartamento', now() + interval '1 day', now() + interval '25 hours', 10, 'Alguem', now() - d * interval '1 day' from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into convidados (id, evento_id, nome, nome_chave) select id, id, 'Convidado', 'convidado' from eventos where id between 88100 and 88199;
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, entrada_em) select 88100 + u * 10 + i, 88060, u, 'x x', 'interfone', now() - d * interval '1 day' from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, valido_ate) select 88100 + u, 88061, u, 'x x', 'interfone', pg_temp.hoje() + 30 from (values (1),(2),(3)) a(u);
insert into veiculos (id, unidade_id, placa) select 88100 + u, u, 'TST888' || u from (values (1),(2),(3)) a(u);
insert into cobrancas (id, unidade_id, valor) select 88100 + u, u, 395 from (values (1),(2),(3)) a(u);
insert into advertencias (id, unidade_id, titulo, data_ocorrencia) select 88100 + u * 10 + i, u, 'Barulho', pg_temp.hoje() - d from (values (1),(2),(3)) a(u), (values (0,30),(1,0)) b(i,d);
insert into chamados (id, unidade_id, titulo, aberto_por, criado_em) values
  (88110, 1, 'a', pg_temp.uid('03'), now() - interval '30 days'), (88111, 1, 'b', null, now()),
  (88120, 2, 'do dono', pg_temp.uid('04'), now()), (88121, 2, 'antigo', null, now() - interval '30 days'),
  (88122, 2, 'do inquilino', pg_temp.uid('05'), now()), (88123, 2, 'do inquilino antes do contrato', pg_temp.uid('05'), now() - interval '11 days'),
  (88130, 3, 'c', null, now() - interval '30 days'), (88131, 3, 'd', null, now());
insert into storage.objects (bucket_id, name, created_at) values ('encomendas', '1/d-velha.jpg', now() - interval '30 days'), ('encomendas', '1/d-nova.jpg', now()),
  ('encomendas', '2/d-velha.jpg', now() - interval '30 days'), ('encomendas', '2/d-nova.jpg', now()),
  ('moradores-fotos', '1/d-dona.jpg', now()), ('moradores-fotos', '1/d-sobra.jpg', now()), ('moradores-fotos', '2/d-dono.jpg', now()),
  ('moradores-fotos', '2/d-inquilino.jpg', now()), ('moradores-fotos', '2/d-sobra.jpg', now());

-- ANTES DA MARCA: ninguem muda de situacao, e cada um ve tudo da unidade.
select pg_temp.entrar('05'); set local role authenticated;
select is(minha_situacao() || ' ' || minha_moradia() || coalesce(' ' || morando_desde(), ''), 'comum 2', 'sem a marca, inquilino com contrato e comum');
select is(pg_temp.ve(), 'enc 2 vis 2 res 2 eve 2 con 2 vei 1 cob 1 adv 2 cha 4 mor 6 ent 2 rec 1 fot 5', 'e ve tudo da unidade');
reset role; select pg_temp.entrar('04'); set local role authenticated;
select is(pg_temp.ve(), 'enc 2 vis 2 res 2 eve 2 con 2 vei 1 cob 1 adv 2 cha 4 mor 6 ent 2 rec 1 fot 5', 'o dono tambem');

-- QUEM MARCA
select is(pg_temp.linhas($$ update moradores set nao_reside = true where id = 88011 $$), 0, 'o proprietario nao se marca');
select throws_ok($$ insert into moradores (unidade_id, tipo, nome, nao_reside) values (2, 'proprietario', 'x', true) $$, 'P0001', 'Só a gestão marca quem não mora na unidade.', 'nem cria cadastro ja marcado');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select is(pg_temp.linhas($$ update moradores set nao_reside = true where id = 88011 $$), 0, 'portaria nao marca');
reset role; select pg_temp.entrar('11'); set local role authenticated;
select is(pg_temp.linhas($$ update moradores set nao_reside = true where id = 88011 $$), 0, 'administradora nao marca');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select is(pg_temp.linhas($$ update moradores set nao_reside = true where id = 88011 $$), 1, 'sindica marca');
update moradores set nao_reside = true where id = 88012;
select is((select nao_reside from moradores where id = 88012), false, 'a marca nao pega em inquilino');
reset role; select pg_temp.entrar('13'); set local role authenticated;
select is(pg_temp.linhas($$ update moradores set nao_reside = true where id = 88016 $$), 1, 'supervisor marca');
reset role;

-- SITUACAO DE CADA LOGIN
create function pg_temp.sit(n text, aal text default 'aal1') returns text language plpgsql as $$
begin perform pg_temp.entrar(n, aal); return minha_situacao() || '/' || coalesce(minha_moradia()::text, '-') || '/' || coalesce((pg_temp.hoje() - morando_desde())::text, '-'); end $$;
select is(pg_temp.sit('04'), 'dono_fora/-/-', 'proprietario marcado');
select is(pg_temp.sit('05'), 'residente_alugado/2/10', 'inquilino, com a data do contrato');
select is(pg_temp.sit('06'), 'residente_alugado/2/10', 'dependente na alugada segue a data do contrato');
select is(pg_temp.sit('14'), 'comum/2/-', 'login sem cadastro ligado segue comum');
select is(pg_temp.sit('15'), 'comum/2/-', 'outra proprietaria, que mora, segue comum');
select is(pg_temp.sit('03'), 'comum/1/-', 'dona que mora');
select is(pg_temp.sit('17'), 'comum/3/-', 'inquilino de unidade sem a marca segue comum');
select is(pg_temp.sit('12'), 'comum/-/-', 'login desativado fica sem unidade');
select is(pg_temp.sit('16'), 'comum/-/-', '2FA pendente fica sem unidade');
select is(pg_temp.sit('16', 'aal2'), 'dono_fora/-/-', 'com o codigo do 2FA vale a situacao dele');
select is(pg_temp.sit('02'), 'comum/-/-', 'gestao sem unidade');

-- LEITURA
select pg_temp.entrar('03'); set local role authenticated;
select is(pg_temp.ve(), 'enc 2 vis 2 res 2 eve 2 con 2 vei 1 cob 1 adv 2 cha 2 mor 2 ent 2 rec 1 fot 4', 'dona comum ve tudo, inclusive foto sem cadastro');
reset role; select pg_temp.entrar('17'); set local role authenticated;
select is(pg_temp.ve(), 'enc 2 vis 2 res 2 eve 2 con 2 vei 1 cob 1 adv 2 cha 2 mor 2 ent 2 rec 1 fot 0', 'inquilino comum continua vendo o que e de antes do contrato');
reset role; select pg_temp.entrar('14'); set local role authenticated;
select is(pg_temp.ve(), 'enc 2 vis 2 res 2 eve 2 con 2 vei 1 cob 1 adv 2 cha 4 mor 6 ent 2 rec 1 fot 5', 'login sem cadastro ligado nao muda');
reset role; select pg_temp.entrar('04'); set local role authenticated;
select is(pg_temp.ve(), 'enc 0 vis 0 res 0 eve 0 con 0 vei 0 cob 1 adv 2 cha 1 mor 3 ent 0 rec 0 fot 2', 'dono fora so ve cobranca, advertencia, o chamado dele e o cadastro dele e dos inquilinos');
select is((select string_agg(id::text, ',' order by id) from moradores where id between 88000 and 88999), '88011,88012,88015', 'sem dependentes');
select is((select string_agg(name, ',' order by name) from storage.objects where name like '%/d-%'), '2/d-dono.jpg,2/d-inquilino.jpg', 'e sem a foto das encomendas');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select is(pg_temp.ve(), 'enc 1 vis 1 res 1 eve 1 con 1 vei 1 cob 0 adv 1 cha 2 mor 3 ent 1 rec 1 fot 2', 'inquilino ve so o do tempo dele, sem cobranca e sem o proprietario');
select is((select string_agg(id::text, ',' order by id) from chamados where id between 88000 and 88999), '88122,88123', 'nao ve o chamado do dono nem o antigo, e ve o que ele mesmo abriu');
reset role; select pg_temp.entrar('06'); set local role authenticated;
select is((select count(*) from cobrancas where id between 88000 and 88999)::int + (select count(*) from moradores where tipo = 'proprietario')::int, 0, 'dependente da alugada nao ve cobranca nem proprietario');
reset role; select pg_temp.entrar('12'); set local role authenticated;
select is(pg_temp.ve(), 'enc 0 vis 0 res 0 eve 0 con 0 vei 0 cob 0 adv 0 cha 0 mor 0 ent 0 rec 0 fot 0', 'login desativado nao ve nada');
reset role; select pg_temp.entrar('16'); set local role authenticated;
select is(pg_temp.ve(), 'enc 0 vis 0 res 0 eve 0 con 0 vei 0 cob 0 adv 0 cha 0 mor 0 ent 0 rec 0 fot 0', '2FA pendente nao ve nada');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select is((select count(*) from encomendas where id between 88000 and 88999)::int + (select count(*) from chamados where id between 88000 and 88999)::int
  + (select count(*) from moradores where id between 88000 and 88999)::int, 24, 'sindica segue vendo tudo');
reset role;

-- GRAVACAO DE QUEM NAO MORA
update reservas set status = 'confirmada' where id = 88111;
select pg_temp.entrar('04'); set local role authenticated;
select throws_ok($$ insert into visitantes (unidade_id, nome) values (2, 'Fulano') $$, '42501', null, 'dono fora nao libera visita');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (88050, 2, pg_temp.hoje() + 3) $$, '42501', null, 'nao reserva');
select throws_ok($$ insert into veiculos (unidade_id, placa) values (2, 'TST8899') $$, '42501', null, 'nao cadastra veiculo');
select throws_ok($$ select evento_salvar(null, 'Festa', null, null, now(), now() + interval '2 hours', array['Ana Lista']) $$, '42501', 'Com a unidade alugada, só quem mora nela cadastra evento (Regimento, arts. 44, 138 e 221).', 'nao cria evento');
select throws_ok($$ select evento_salvar(88121, 'Festa', null, null, now(), now() + interval '2 hours', array['Ana Lista']) $$, '42501', null, 'nao altera evento');
select throws_ok($$ select evento_cancelar(88121) $$, '42501', null, 'nao cancela evento');
select throws_ok($$ select recorrente_encerrar_morador(88102) $$, '42501', null, 'nao encerra recorrente');
select is(pg_temp.linhas($$ update visitantes set status = 'cancelado' $$) + pg_temp.linhas($$ update reservas set status = 'cancelada' $$)
  + pg_temp.linhas($$ delete from veiculos $$), 0, 'nao altera visita, reserva nem veiculo');
select is((select count(*) from reservas_ocupadas(88050, pg_temp.hoje(), pg_temp.hoje() + 60))::int, 0, 'nao consulta datas de reserva');
select lives_ok($$ insert into chamados (id, unidade_id, titulo) values (88150, 2, 'Vazamento') $$, 'abre chamado');
select is((select count(*) from chamados where id = 88150)::int, 1, 'e ve o que abriu');
select is(pg_temp.linhas($$ update chamados set status = 'cancelado' where id = 88122 $$), 0, 'nao cancela o do inquilino');
select lives_ok($$ insert into moradores (id, unidade_id, tipo, nome, contrato_inicio) values (88031, 2, 'inquilino', 'Novo Inquilino', pg_temp.hoje()) $$, 'cadastra inquilino');
select is(pg_temp.linhas($$ update moradores set contrato_fim = pg_temp.hoje() + 365 where id = 88031 $$), 1, 'edita o inquilino sem login');
select throws_ok($$ update moradores set nome = 'x' where id = 88012 $$, 'P0001', null, 'nao edita o que tem login proprio, como antes');
select throws_ok($$ insert into moradores (unidade_id, tipo, nome) values (2, 'dependente', 'x') $$, '42501', null, 'nao cadastra dependente');
select throws_ok($$ update moradores set tipo = 'dependente' where id = 88031 $$, '42501', null, 'nem transforma em dependente');
select is(pg_temp.linhas($$ delete from moradores where id = 88013 $$), 0, 'nem apaga dependente');
select is(pg_temp.linhas($$ delete from moradores where id = 88031 $$), 1, 'apaga o inquilino sem login, como antes');

-- GRAVACAO DE QUEM MORA NA ALUGADA
reset role; select pg_temp.entrar('05'); set local role authenticated;
select lives_ok($$ insert into visitantes (id, unidade_id, nome) values (88160, 2, 'Amigo D') $$, 'inquilino libera visita');
select lives_ok($$ insert into reservas (id, area_id, unidade_id, data) values (88160, 88050, 2, pg_temp.hoje() + 3) $$, 'reserva');
select lives_ok($$ insert into veiculos (unidade_id, placa) values (2, 'TST8898') $$, 'cadastra veiculo');
select ok(evento_salvar(null, 'Aniversario', null, null, now(), now() + interval '2 hours', array['Ana Lista']) > 0, 'cria evento');
select is((select count(*) from reservas_ocupadas(88050, pg_temp.hoje(), pg_temp.hoje() + 60))::int, 1, 've as datas ocupadas');
select is(pg_temp.linhas($$ update chamados set status = 'cancelado' where id = 88120 $$), 0, 'nao cancela o chamado do dono');
select throws_ok($$ update moradores set contrato_inicio = null where id = 88012 $$, 'P0001', null, 'nao apaga a data do contrato');
select throws_ok($$ update moradores set tipo = 'dependente' where id = 88012 $$, 'P0001', null, 'nao troca o proprio tipo');
select throws_ok($$ delete from moradores where id = 88012 $$, 'P0001', null, 'nao apaga o proprio cadastro');
select is(pg_temp.linhas($$ update moradores set telefone = '7999' where id = 88012 $$), 1, 'mas atualiza o proprio telefone');
select is(pg_temp.linhas($$ update moradores set nao_reside = false $$ || ' where id = 88011'), 0, 'nao desmarca o proprietario');
select lives_ok($$ insert into moradores (unidade_id, tipo, nome) values (2, 'dependente', 'Bebe D') $$, 'cadastra dependente');
-- Contrato que ainda vai comecar: o que a pessoa cria continua aparecendo para ela.
reset role; update moradores set contrato_inicio = pg_temp.hoje() + 5 where id = 88012;
select pg_temp.entrar('05'); set local role authenticated;
select lives_ok($$ insert into visitantes (id, unidade_id, nome) values (88161, 2, 'Frete') returning id $$, 'antes do contrato, libera visita');
select is((select count(*) from visitantes where id = 88161)::int + (select count(*) from encomendas)::int, 1, 'e ve so o que criou');
reset role; update moradores set contrato_inicio = pg_temp.hoje() - 10 where id = 88012;
-- Comum: o proprio cadastro de inquilino continua editavel como antes.
select pg_temp.entrar('17'); set local role authenticated;
select is(pg_temp.linhas($$ update moradores set contrato_inicio = pg_temp.hoje() where id = 88022 $$), 1, 'inquilino comum edita o cadastro como antes');
select is(pg_temp.linhas($$ delete from moradores where id = 88022 $$), 1, 'e apaga como antes');
reset role;

-- RECORRENTE ENCERRADO PELO MORADOR
select pg_temp.entrar('03'); set local role authenticated;
select throws_ok($$ select recorrente_encerrar_morador(88102) $$, '42501', null, 'morador nao encerra o de outra unidade');
select lives_ok($$ select recorrente_encerrar_morador(88101) $$, 'encerra o da propria');
select lives_ok($$ select recorrente_encerrar_morador(88101) $$, 'repetir nao da erro');
select is((select count(*) from recorrentes_da_minha_unidade())::int, 0, 'e ele some da lista');
select is(pg_temp.linhas($$ update visitantes_recorrentes set observacao = 'x' $$), 0, 'a tabela continua fechada para o morador');
reset role;
select is((select encerrado_por_nome from visitantes_recorrentes where id = 88101), 'Dona Comum', 'fica o nome de quem encerrou');
select ok(pg_temp.ultima('visitante_recorrente', 88101) like 'cancelar|Recorrente encerrado%|Dona Comum', 'e vai para a auditoria');
select pg_temp.entrar('05'); set local role authenticated;
select lives_ok($$ select recorrente_encerrar_morador(88102) $$, 'inquilino encerra o da unidade onde mora');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select throws_ok($$ select recorrente_encerrar_morador(88103) $$, '42501', null, 'portaria usa o caminho dela');
reset role;

-- LISTA DE MORADORES
select pg_temp.entrar('01'); set local role authenticated;
select is((select row(nome, tipo, unidade_id, identificador, tem_email, telefone)::text from moradores_lista() where id = 88001),
  row('Dona Comum', 'proprietario', 1, pg_temp.uni(1), true, '7991')::text, 'portaria ve nome e telefone');
select is((select tem_email from moradores_lista() where id = 88021), false, 'e-mail torto nao conta');
select is((select count(*) from moradores_lista(2) where unidade_id <> 2)::int, 0, 'o filtro de unidade vale');
select is((select count(*) from moradores)::int, 0, 'portaria nao le mais a tabela');
reset role; select pg_temp.entrar('08'); set local role authenticated;
select is((select count(*) || '/' || count(telefone) from moradores_lista(1) where id in (88001, 88002)), '2/0', 'juridico ve sem telefone');
select is((select count(*) from moradores)::int, 0, 'e nao le a tabela');
reset role; select pg_temp.entrar('11'); set local role authenticated;
select is((select count(*) || '/' || count(telefone) from moradores_lista(1) where id in (88001, 88002)), '2/0', 'administradora ve sem telefone');
select is((select count(*) from moradores)::int, 0, 'e nao le a tabela');
reset role; select pg_temp.entrar('13'); set local role authenticated;
select is((select telefone from moradores_lista(1) where id = 88001) || (select cpf from moradores where id = 88001), '7991111', 'supervisor usa a lista e a tabela');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from moradores_lista())::int, 0, 'morador nao usa a lista');
select is(morador_da_unidade(88001, 1), false, 'nem confere cadastro');
reset role; select pg_temp.entrar('09'); set local role authenticated;
select is((select count(*) from moradores_lista())::int, 0, 'conselho segue sem ler moradores');
reset role; select pg_temp.entrar('18'); set local role authenticated;
select is((select count(*) from moradores_lista())::int, 0, 'engenheira segue sem ler moradores');
reset role; select pg_temp.entrar('00'); set local role anon;
select throws_ok($$ select * from moradores_lista() $$, '42501', null, 'anonimo nao chama');
reset role;

-- A portaria continua registrando com o morador escolhido, agora sem ler a tabela.
insert into fotos_a_apagar (caminho, apagar_apos, reservado_por) values ('pessoas/d1.jpg', now() + interval '1 hour', pg_temp.uid('01'));
select pg_temp.entrar('01'); set local role authenticated;
select lives_ok($$ insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, liberado_por_morador_id) values (88170, 88060, 1, 'Dona Comum', 'interfone', 88001) $$, 'entrada com o morador da unidade');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, liberado_por_morador_id) values (88060, 1, 'x x', 'interfone', 88012) $$, 'P0001', 'O morador que liberou não é desta unidade.', 'morador de outra unidade e recusado');
insert into pessoas_visitantes (id, nome, foto_caminho) values (88062, 'Baba D', 'pessoas/d1.jpg');
select lives_ok($$ insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizado_por_morador_id, autorizacao_meio, valido_ate) values (88171, 88062, 1, 'Dona Comum', 88001, 'interfone', pg_temp.hoje() + 30) $$, 'recorrente com o morador da unidade');
select throws_ok($$ update visitantes_recorrentes set autorizado_por_morador_id = 88012 where id = 88171 $$, 'P0001', 'O morador que autorizou não é desta unidade.', 'recorrente com morador de outra unidade e recusado');
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, recorrente_id) values (88172, 88062, 1, 'x x', 'recorrente', 88171);
select is((select liberado_por_morador_id from visitas where id = 88172), 88001::bigint, 'a entrada do recorrente segue ligada ao morador, que recebe o aviso');
reset role;

-- DIAS UTEIS
select is(somar_dias_uteis('2026-12-11', 5), '2026-12-18'::date, 'sexta mais 5 dias uteis');
select is(somar_dias_uteis('2026-12-24', 1), '2026-12-28'::date, 'pula o Natal e o fim de semana');
select is(somar_dias_uteis('2027-03-15', 2), '2027-03-18'::date, 'pula o 17 de marco');
select is(somar_dias_uteis('2027-06-23', 1), '2027-06-25'::date, 'pula o 24 de junho');
select is(somar_dias_uteis('2028-04-13', 1), '2028-04-17'::date, 'pula a Paixao de Cristo');
select is(somar_dias_uteis('2026-12-12', 0), '2026-12-12'::date, 'zero devolve o mesmo dia');
select throws_ok($$ select somar_dias_uteis('2026-12-12', 100000000) $$, 'P0001', null, 'quantidade absurda e recusada');
select pg_temp.entrar('03'); set local role authenticated;
select ok((select count(*) from feriados) >= 39 and (select valor from condominio_config where chave = 'cota') = 395, 'login ativo le feriados e a cota');
select throws_ok($$ insert into feriados values ('2026-12-14', 'x') $$, '42501', null, 'morador nao cria feriado');
select is(pg_temp.linhas($$ update condominio_config set valor = 1 $$), 0, 'nem muda a cota');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select is(pg_temp.linhas($$ update condominio_config set valor = 9999 $$), 0, 'sindica nao muda a cota que limita a multa dela');
reset role; select pg_temp.entrar('07'); set local role authenticated;
select is(pg_temp.linhas($$ update condominio_config set valor = 395 $$), 1, 'superadmin muda');
reset role;

-- LIMITE DA MULTA
select pg_temp.entrar('02'); set local role authenticated;
select throws_ok($$ insert into advertencias (unidade_id, tipo, titulo, valor) values (1, 'multa', 'x', 197.49) $$, 'P0001', 'A multa vai de R$ 197,50 a R$ 1.580,00 (Regimento, art. 270, III). Acima disso, até R$ 3.950,00 e só com a ata da assembleia.', 'abaixo de 50% da cota');
select throws_ok($$ insert into advertencias (unidade_id, tipo, titulo, valor) values (1, 'multa', 'x', 1580.01) $$, 'P0001', null, 'acima de 400%');
select lives_ok($$ insert into advertencias (id, unidade_id, tipo, titulo, valor) values (88201, 1, 'multa', 'Festa', 197.50), (88202, 1, 'multa', 'Obra', 1580) $$, 'os dois extremos passam');
select throws_ok($$ insert into advertencias (unidade_id, tipo, titulo, valor, excecao_ata) values (1, 'multa', 'x', 3950.01, 'Ata 3') $$, 'P0001', null, 'com ata, acima de 10 cotas');
select lives_ok($$ insert into advertencias (id, unidade_id, tipo, titulo, valor, excecao_ata) values (88203, 1, 'multa', 'Reiterada', 3950, 'Ata 3') $$, 'com ata, ate 10 cotas');
select throws_ok($$ update advertencias set excecao_ata = ' ' where id = 88203 $$, 'P0001', null, 'tirar a ata volta ao limite comum');
select throws_ok($$ update advertencias set valor = 5000 where id = 88201 $$, 'P0001', null, 'alterar tambem confere');
select lives_ok($$ insert into advertencias (id, unidade_id, tipo, titulo) values (88204, 1, 'multa', 'Sem valor') $$, 'multa sem valor informado continua aceita');
reset role; alter table advertencias disable trigger advertencias_regras;
insert into advertencias (id, unidade_id, tipo, titulo, valor) values (88205, 1, 'multa', 'Antiga', 50);
alter table advertencias enable trigger advertencias_regras;
select pg_temp.entrar('02'); set local role authenticated;
select lives_ok($$ update advertencias set descricao = 'ok', valor = 50 where id = 88205 $$, 'multa antiga fora da faixa continua editavel');
reset role; select pg_temp.entrar('00'); set local role service_role;
select lives_ok($$ update advertencias set notificado_em = now() where id = 88205 $$, 'e o Worker ainda marca o envio');
select throws_ok($$ insert into advertencias (unidade_id, tipo, titulo, valor) values (1, 'multa', 'x', 10) $$, 'P0001', null, 'o limite vale tambem fora do painel');
reset role;

-- DEFESA
select pg_temp.entrar('02'); set local role authenticated;
insert into advertencias (id, unidade_id, tipo, titulo, valor, defesa_ate, data_ocorrencia) values
  (88210, 2, 'multa', 'Som alto', 700, somar_dias_uteis(pg_temp.hoje(), 5), pg_temp.hoje() - 2),
  (88211, 2, 'multa', 'Prazo vencido', 700, pg_temp.hoje() - 1, pg_temp.hoje() - 5),
  (88212, 2, 'multa', 'Sem defesa aberta', 700, null, pg_temp.hoje()),
  (88213, 2, 'multa', 'Do inquilino anterior', 700, pg_temp.hoje() + 5, pg_temp.hoje() - 30);
insert into advertencia_provas (id, advertencia_id, caminho, visivel_morador) values (88310, 88210, 'd/mostra.jpg', true), (88311, 88210, 'd/esconde.jpg', false), (88312, 88212, 'd/rascunho.jpg', true);
insert into storage.objects (bucket_id, name) values ('provas', 'd/mostra.jpg'), ('provas', 'd/esconde.jpg'), ('provas', 'd/rascunho.jpg');
select throws_ok($$ update advertencias set defesa_texto = 'Confesso tudo', defesa_em = now() where id = 88210 $$, 'P0001', 'A defesa e o recurso são escritos pelo morador, no portal.', 'a gestao nao escreve a defesa do morador');
reset role; select pg_temp.entrar('05'); set local role authenticated;
select is((select string_agg(caminho, ',') from advertencia_provas), 'd/mostra.jpg', 'morador ve so a prova marcada da defesa aberta');
select is((select string_agg(name, ',') from storage.objects where bucket_id = 'provas'), 'd/mostra.jpg', 'e so o arquivo dela');
select is(pg_temp.linhas($$ update advertencia_provas set visivel_morador = true $$) + pg_temp.linhas($$ delete from advertencia_provas $$), 0, 'morador nao mexe nas provas');
select is(pg_temp.linhas($$ update advertencias set defesa_texto = 'x', decisao = 'cancelada', recurso_ate = pg_temp.hoje() + 90 $$), 0, 'nem na multa, por fora da funcao');
select throws_ok($$ select advertencia_manifestar(88210, '  curto  ') $$, 'P0001', 'Escreva de 10 a 5.000 letras.', 'texto curto');
select throws_ok($$ select advertencia_manifestar(88211, 'Texto da defesa sigilosa') $$, 'P0001', 'O prazo da defesa já terminou.', 'prazo da defesa vencido');
select throws_ok($$ select advertencia_manifestar(88212, 'Texto da defesa sigilosa') $$, '42501', null, 'multa ainda nao aberta para o morador');
select throws_ok($$ select advertencia_manifestar(88213, 'Texto da defesa sigilosa') $$, '42501', null, 'multa de antes do contrato nao e dele');
select is(advertencia_manifestar(88210, ' Texto da defesa sigilosa '), 'defesa', 'inquilino envia a defesa');
select throws_ok($$ select advertencia_manifestar(88210, 'Texto da defesa de novo') $$, 'P0001', 'A defesa já foi enviada.', 'uma vez so');
reset role;
select is((pg_temp.adv(88210)).defesa_texto, 'Texto da defesa sigilosa', 'o texto fica na multa');
select is(pg_temp.ultima('advertencia', 88210), 'atualizar|Multa nº 88210, ' || pg_temp.uni(2) || ': mudou defesa|Inquilino D', 'a auditoria diz que houve defesa, sem o texto');
select pg_temp.entrar('03'); set local role authenticated;
select throws_ok($$ select advertencia_manifestar(88210, 'Texto da defesa alheia') $$, '42501', null, 'outra unidade nao se manifesta');
select is((select count(*) from advertencia_provas)::int + (select count(*) from storage.objects where bucket_id = 'provas')::int, 0, 'nem ve a prova');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select throws_ok($$ select advertencia_manifestar(88210, 'Texto da defesa da gestao') $$, '42501', null, 'a gestao nao usa a funcao do morador');
reset role; select pg_temp.entrar('12'); set local role authenticated;
select throws_ok($$ select advertencia_manifestar(88201, 'Texto de login desativado') $$, '42501', null, 'login desativado tambem nao');
reset role; select pg_temp.entrar('08'); set local role authenticated;
select is((select count(*) from advertencia_provas where id between 88310 and 88312)::int + (select count(*) from storage.objects where name like 'd/%')::int, 6, 'juridico segue vendo todas as provas');
reset role;

-- NOTIFICACAO, RECURSO E DECISAO
select pg_temp.entrar('02'); set local role authenticated;
update advertencias set decisao = 'mantida', decisao_texto = 'Defesa nao afasta o fato', decisao_por = pg_temp.uid('03') where id = 88210;
select is((select row(decisao_por = auth.uid(), decisao_em is not null, status)::text from advertencias where id = 88210), '(t,t,aberta)', 'seguir com a multa registra quem decidiu');
select is(pg_temp.ultima('advertencia', 88210), 'atualizar|Multa nº 88210, ' || pg_temp.uni(2) || ': decisão de vazio para mantida; mudou texto da decisão|Sindica D', 'a decisao aparece na auditoria');
reset role; select pg_temp.entrar('00'); set local role service_role;
update advertencias set notificado_em = now() where id in (88210, 88201);
select is((select row(entrega_em, recurso_ate)::text from advertencias where id = 88210), row(pg_temp.hoje(), somar_dias_uteis(pg_temp.hoje(), 5))::text, 'notificar grava a entrega e o prazo do recurso');
update advertencias set notificado_em = now() + interval '9 days' where id = 88201;
select is((select recurso_ate from advertencias where id = 88201), somar_dias_uteis(pg_temp.hoje(), 5), 'reenviar nao estende o prazo');
reset role; select pg_temp.entrar('02'); set local role authenticated;
update advertencias set entrega_em = pg_temp.hoje() - 20, entrega_meio = 'em mãos', entrega_testemunhas = 'Ana e Bia' where id = 88202;
select is((select row(notificado_em is not null, recurso_ate)::text from advertencias where id = 88202), row(true, somar_dias_uteis(pg_temp.hoje() - 20, 5))::text, 'registrar a entrega em maos notifica e abre o prazo');
update advertencias set entrega_em = pg_temp.hoje() where id = 88202;
select is((select recurso_ate from advertencias where id = 88202), somar_dias_uteis(pg_temp.hoje(), 5), 'corrigir a entrega refaz o prazo');
update advertencias set recurso_ate = pg_temp.hoje() - 1 where id = 88202;
insert into advertencias (id, unidade_id, titulo, notificado_em) values (88220, 1, 'Advertencia', now());
select is((select recurso_ate from advertencias where id = 88220), null, 'advertencia nao tem o prazo da multa');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select throws_ok($$ select advertencia_manifestar(88202, 'Recurso fora do prazo') $$, 'P0001', 'O prazo do recurso já terminou.', 'recurso fora do prazo');
select throws_ok($$ select advertencia_manifestar(88220, 'Recurso de advertencia') $$, 'P0001', 'O prazo do recurso já terminou.', 'advertencia sem prazo aberto');
reset role; select pg_temp.entrar('04'); set local role authenticated;
select is(advertencia_manifestar(88210, 'Recurso com texto sigiloso'), 'recurso', 'dono fora recorre da multa da unidade dele');
select throws_ok($$ select advertencia_manifestar(88210, 'Recurso com texto novo') $$, 'P0001', 'O recurso já foi enviado.', 'uma vez so');
reset role;
select is((select row(status, decisao, defesa_resposta, parecer_ate)::text from pg_temp.adv(88210)), row('recorrida', null::text, 'Defesa nao afasta o fato', pg_temp.hoje() + 10)::text,
  'o recurso abre 10 dias, libera a decisao e guarda a resposta da defesa');
select pg_temp.entrar('02'); set local role authenticated;
update advertencias set recurso_papel_em = pg_temp.hoje() - 3 where id = 88201;
select is((select row(status, parecer_ate)::text from advertencias where id = 88201), row('recorrida', pg_temp.hoje() + 7)::text, 'recurso em papel conta da data de entrega');
select is(pg_temp.ultima('advertencia', 88201), 'atualizar|Multa nº 88201, ' || pg_temp.uni(1) || ': situação de aberta para recorrida; recurso em papel de vazio para '
  || to_char(pg_temp.hoje() - 3, 'DD/MM/YYYY') || '; prazo do parecer de vazio para ' || to_char(pg_temp.hoje() + 7, 'DD/MM/YYYY') || '|Sindica D', 'o recurso aparece na auditoria');
select throws_ok($$ update advertencias set decisao = 'reduzida', valor = 900 where id = 88210 $$, 'P0001', 'Informe o novo valor da multa, menor que o atual.', 'reduzir exige valor menor');
select lives_ok($$ update advertencias set decisao = 'reduzida', valor = 100, decisao_texto = 'Primeira vez' where id = 88210 $$, 'reduzida pode ficar abaixo de 50% da cota');
select is((select row(tipo, valor, valor_original, status)::text from advertencias where id = 88210), '(multa,100.00,700.00,encerrada)', 'e guarda o valor original');
update advertencias set decisao = 'convertida' where id = 88201;
select is((select row(tipo, valor, valor_original, status)::text from advertencias where id = 88201), '(advertencia,,197.50,encerrada)', 'convertida vira advertencia e guarda o valor');
select throws_ok($$ update advertencias set decisao = 'convertida' where id = 88220 $$, 'P0001', null, 'so multa se converte');
select throws_ok($$ update advertencias set decisao = 'cancelada' where id = 88202 $$, 'P0001', 'Informe o motivo do cancelamento.', 'cancelar exige motivo');
select lives_ok($$ update advertencias set decisao = 'cancelada', decisao_texto = 'Unidade errada' where id = 88202 $$, 'com motivo cancela');
select is(split_part(pg_temp.ultima('advertencia', 88202), '|', 1), 'cancelar', 'e entra na auditoria como cancelamento');
select throws_ok($$ update advertencias set decisao = 'perdoada' where id = 88203 $$, '23514', null, 'so as quatro decisoes');
reset role; update advertencias set recurso_ate = pg_temp.hoje() + 5 where id = 88202;
select pg_temp.entrar('03'); set local role authenticated;
select throws_ok($$ select advertencia_manifestar(88202, 'Recurso de cancelada') $$, 'P0001', 'Este registro já foi decidido.', 'cancelada nao recebe recurso');
reset role;
select is((select count(*) from auditoria where descricao ~* 'sigilos|afasta o fato|Primeira vez|Unidade errada|Ana e Bia')::int, 0, 'nenhum texto livre foi para a auditoria');
select pg_temp.entrar('02'); set local role authenticated;
update advertencia_provas set visivel_morador = true where id = 88311;
select is(pg_temp.ultima('advertencia', 88210), 'atualizar|Prova nº 88311 da multa nº 88210, ' || pg_temp.uni(2) || ': visível ao morador de não para sim|Sindica D', 'mostrar a prova fica registrado');

-- EXCLUSAO DE ADVERTENCIA E DE ENCOMENDA
select is(pg_temp.linhas($$ delete from advertencias where id = 88203 $$), 0, 'sindica nao apaga advertencia');
select is(pg_temp.linhas($$ delete from encomendas where id = 88111 $$), 1, 'sindica apaga encomenda');
reset role; select pg_temp.entrar('10'); set local role authenticated;
select is(pg_temp.linhas($$ delete from advertencias where id = 88203 $$), 0, 'subsindico tambem nao');
reset role; select pg_temp.entrar('07'); set local role authenticated;
select is(pg_temp.linhas($$ delete from advertencias where id = 88203 $$), 1, 'superadmin apaga');
reset role; select pg_temp.entrar('13'); set local role authenticated;
select is(pg_temp.linhas($$ delete from encomendas where id = 88110 $$), 1, 'supervisor apaga encomenda');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select is(pg_temp.linhas($$ delete from encomendas where id = 88121 $$), 0, 'portaria nao apaga encomenda');
select throws_ok($$ update encomendas set status = 'retirada', retirado_por = '  ' where id = 88121 $$, 'P0001', 'Informe o nome de quem retirou a encomenda.', 'a baixa exige o nome');
select lives_ok($$ update encomendas set status = 'retirada', retirado_por = 'Fulano' where id = 88121 $$, 'com nome, da baixa');
select lives_ok($$ insert into encomendas (unidade_id, descricao) values (1, 'caixa') $$, 'e registra encomenda');
reset role; select pg_temp.entrar('00'); set local role service_role;
update encomendas set lembrete_em = now() where id = 88131;
select is(pg_temp.ultima('encomenda', 88131), null, 'o lembrete do Worker nao enche a auditoria');
reset role;

-- FECHAMENTO DO MES
select pg_temp.entrar('11'); set local role authenticated;
select lives_ok($$ insert into financeiro_resumos (mes, saldo, receita) values ('2031-10-17', 1000, 500) $$, 'administradora grava');
select is((select row(mes, publicado, atualizado_por = auth.uid())::text from financeiro_resumos where mes >= '2031-01-01'), '(2031-10-01,f,t)', 'vale o primeiro dia do mes, sem publicar');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from financeiro_resumos where mes >= '2031-01-01')::int, 0, 'morador nao ve o rascunho');
select throws_ok($$ insert into financeiro_resumos (mes) values ('2031-11-01') $$, '42501', null, 'nem grava');
reset role; select pg_temp.entrar('13'); set local role authenticated;
select throws_ok($$ insert into financeiro_resumos (mes) values ('2031-11-01') $$, '42501', null, 'supervisor nao grava financeiro');
reset role; select pg_temp.entrar('10'); set local role authenticated;
select is(pg_temp.linhas($$ update financeiro_resumos set publicado = true where mes = '2031-10-01' $$), 1, 'subsindico publica');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select saldo from financeiro_resumos where mes = '2031-10-01'), 1000.00, 'publicado, o morador ve');
select is(pg_temp.linhas($$ update financeiro_resumos set saldo = 0 $$), 0, 'e nao altera');
reset role; select pg_temp.entrar('12'); set local role authenticated;
select is((select count(*) from financeiro_resumos)::int, 0, 'login desativado nao ve');
reset role;

-- SINALIZACAO DA IA
select pg_temp.entrar('00'); set local role service_role;
select lives_ok($$ insert into ia_sinalizacoes (pergunta, resposta, motivo) values ('p', 'r', 'm') $$, 'o Worker grava, mesmo sem login');
reset role; select pg_temp.entrar('02'); set local role authenticated;
select is((select count(*) from ia_sinalizacoes where pergunta = 'p')::int, 1, 'sindica le');
select throws_ok($$ insert into ia_sinalizacoes (pergunta) values ('x') $$, '42501', null, 'e nao grava direto');
reset role; select pg_temp.entrar('07'); set local role authenticated;
select is((select count(*) from ia_sinalizacoes where pergunta = 'p')::int, 1, 'superadmin le');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select count(*) from ia_sinalizacoes)::int, 0, 'morador nao le');
reset role; select pg_temp.entrar('00'); set local role anon;
select is((select count(*) from ia_sinalizacoes)::int, 0, 'anonimo nao le');
reset role;

-- PEDIDO DE EXCLUSAO DA CONTA
select pg_temp.entrar('03'); set local role authenticated;
select ok(pedir_exclusao('  Mudei de cidade  ') > 0, 'morador pede a exclusao');
select is(pedir_exclusao('de novo'), (select id from pedidos_exclusao where usuario_id = auth.uid()), 'repetir devolve o mesmo pedido');
select is((select row(nome, email, unidade_id, motivo, status)::text from pedidos_exclusao), '("Dona Comum",cd03@teste.local,1,"Mudei de cidade",aberto)', 've o proprio pedido, com os dados do login');
select is(pg_temp.linhas($$ update pedidos_exclusao set status = 'recusado' $$), 0, 'e nao resolve');
select throws_ok($$ insert into pedidos_exclusao (usuario_id) values (auth.uid()) $$, '42501', null, 'nem grava direto');
reset role; select pg_temp.entrar('01'); set local role authenticated;
select ok(pedir_exclusao() > 0, 'qualquer papel pede');
select is((select count(*) from pedidos_exclusao)::int, 1, 'e so ve o proprio');
reset role; select pg_temp.entrar('12'); set local role authenticated;
select throws_ok($$ select pedir_exclusao() $$, '42501', null, 'login desativado nao pede pelo portal');
reset role; select pg_temp.entrar('10'); set local role authenticated;
select is((select count(*) from pedidos_exclusao where status = 'aberto')::int, 2, 'subsindico ve os pedidos');
update pedidos_exclusao set status = 'atendido', nome = 'Trocado' where usuario_id = pg_temp.uid('03');
select is((select row(status, nome, resolvido_por = auth.uid(), resolvido_em is not null)::text from pedidos_exclusao where usuario_id = pg_temp.uid('03')), '(atendido,"Dona Comum",t,t)', 'resolve, e so a situacao muda');
select is(pg_temp.linhas($$ delete from pedidos_exclusao $$), 0, 'ninguem da gestao apaga o pedido') where has_table_privilege('authenticated', 'pedidos_exclusao', 'delete');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select ok(pedir_exclusao('outra vez') is not null, 'depois de resolvido cabe um pedido novo');
reset role;

-- FUNCOES NOVAS FECHADAS PARA QUEM NAO ENTROU
select is((select string_agg(p.proname, ', ' order by p.proname) from pg_proc p where p.pronamespace = 'public'::regnamespace
  and p.proname in ('moradores_lista','morador_da_unidade','minha_situacao','minha_moradia','morando_desde','chamado_visivel','somar_dias_uteis',
    'advertencia_manifestar','recorrente_encerrar_morador','pedir_exclusao','evento_salvar','evento_cancelar','visitas_da_minha_unidade',
    'recorrentes_da_minha_unidade','reservas_ocupadas','advertencias_regras') and has_function_privilege('anon', p.oid, 'execute')), null, 'anonimo nao executa nenhuma');

-- DEIXAR DE MORAR CANCELA AS LIBERACOES DO DONO, e so as dele
insert into moradores (id, unidade_id, tipo, nome, user_id) values (88031, 3, 'proprietario', 'Dono Que Vai Alugar', pg_temp.uid('03'));
insert into visitantes (id, unidade_id, nome, criado_por, validade_fim) values (88901, 3, 'Do dono', pg_temp.uid('03'), pg_temp.hoje() + 5),
  (88902, 3, 'Do inquilino', pg_temp.uid('17'), pg_temp.hoje() + 5);
insert into eventos (id, unidade_id, titulo, local_nome, inicio, fim, limite, responsavel_nome, criado_por) values
  (88901, 3, 'Festa do dono', 'Apartamento', now() + interval '20 days', now() + interval '20 days 4 hours', 10, 'Dono', pg_temp.uid('03')),
  (88902, 3, 'Festa do inquilino', 'Apartamento', now() + interval '25 days', now() + interval '25 days 4 hours', 10, 'Inquilino', pg_temp.uid('17'));
insert into pessoas_visitantes (id, nome, sem_foto_motivo) values (88903, 'Diarista do dono', 'recusou');
insert into visitantes_recorrentes (id, pessoa_id, unidade_id, autorizado_por_nome, autorizacao_meio, autorizado_por_morador_id, valido_ate)
  values (88901, 88903, 3, 'Dono Que Vai Alugar', 'interfone', 88031, pg_temp.hoje() + 30);
insert into reservas (id, area_id, unidade_id, data, status, solicitado_por) values
  (88901, 88050, 3, pg_temp.hoje() + 60, 'confirmada', pg_temp.uid('03')), (88902, 88050, 3, pg_temp.hoje() + 61, 'confirmada', pg_temp.uid('17')),
  (88903, 88050, 3, pg_temp.hoje(), 'confirmada', pg_temp.uid('03'));
select pg_temp.entrar('02'); set local role authenticated;
update moradores set nao_reside = true where id = 88031;
reset role;
select is((select string_agg(status, ' ' order by id) from visitantes where id in (88901, 88902)), 'cancelado autorizado', 'cai a liberacao do dono e fica a do inquilino');
select is((select string_agg((cancelado_em is not null)::text, ' ' order by id) from eventos where id in (88901, 88902)), 'true false', 'cai a festa do dono e fica a do inquilino');
select isnt((select encerrado_em from visitantes_recorrentes where id = 88901), null, 'encerra o recorrente que ele autorizou');
select is(pg_temp.ultima('morador', 88031), 'cancelar|Proprietário deixou de morar, ' || pg_temp.uni(3)
  || ': autorizações canceladas: 1, festas canceladas: 1, reservas canceladas: 1, recorrentes encerrados: 1|Sindica D', 'e fica na auditoria, sem nome');
select is((select string_agg(status, ' ' order by id) from reservas where id between 88901 and 88903), 'cancelada confirmada confirmada', 'cai a reserva futura do dono; a de hoje e a do inquilino ficam');

-- MARCA SEM LOGIN LIGADO: liga pelo e-mail quando ha um so na unidade
insert into auth.users (id, email) select ('00000000-0000-0000-0000-000000000d' || n)::uuid, 'cd' || n || '@teste.local' from generate_series(19, 20) n;
insert into perfis (id, email, nome, papel, unidade_id, ativo) values (pg_temp.uid('19'), 'cd19@teste.local', 'Dono Solto', 'morador', 4, true), (pg_temp.uid('20'), 'outro@teste.local', 'Dono Outro', 'morador', 5, true);
insert into moradores (id, unidade_id, tipo, nome, email) values (88041, 4, 'proprietario', 'Dono Solto', ' CD19@teste.local'), (88042, 5, 'proprietario', 'Dono Outro', 'cd20@teste.local');
insert into visitantes (id, unidade_id, nome, criado_por, validade_fim) values (88911, 4, 'a', pg_temp.uid('19'), pg_temp.hoje() + 5), (88912, 5, 'b', pg_temp.uid('20'), pg_temp.hoje() + 5);
update moradores set nao_reside = true where id in (88041, 88042);
select is((select string_agg(coalesce(user_id::text, '-'), ' ' order by id) from moradores where id in (88041, 88042)), pg_temp.uid('19') || ' -', 'liga so o login com o mesmo e-mail');
select is(pg_temp.sit('19') || ' ' || pg_temp.sit('20'), 'dono_fora/-/- comum/5/-', 'e a marca passa a valer para ele');
update moradores set user_id = pg_temp.uid('20') where id = 88042;
select is((select string_agg(status, ' ' order by id) from visitantes where id in (88911, 88912)), 'cancelado cancelado', 'ligar o login depois da marca tambem cancela');

-- DOCUMENTO E CONSENTIMENTO NA UNIDADE ALUGADA
insert into documentos_morador (morador_id, unidade_id, titulo, caminho) values (88011, 2, 'REV RG do dono', 'x'), (88012, 2, 'REV contrato', 'y'), (88001, 1, 'REV comum', 'z');
select pg_temp.entrar('05'); set local role authenticated;
select is((select string_agg(titulo, ',') from documentos_morador where titulo like 'REV%'), 'REV contrato', 'inquilino nao ve o titulo do documento do dono');
reset role; select pg_temp.entrar('03'); set local role authenticated;
select is((select string_agg(titulo, ',') from documentos_morador where titulo like 'REV%'), 'REV comum', 'morador comum segue vendo os da unidade');
reset role;

-- MULTA: a defesa nao lida segura a notificacao, e o prazo do Conselho conta do papel
insert into advertencias (id, unidade_id, tipo, titulo, valor, defesa_ate, defesa_em, defesa_texto) values (88921, 1, 'multa', 'm', 395, pg_temp.hoje(), now(), 'minha defesa');
select pg_temp.entrar('02'); set local role authenticated;
select throws_ok($$ update advertencias set entrega_em = pg_temp.hoje() where id = 88921 $$, 'P0001', 'O morador enviou uma defesa. Leia e responda antes de aplicar a multa.', 'entrega com defesa sem resposta e recusada');
select lives_ok($$ update advertencias set entrega_em = pg_temp.hoje() - 8, defesa_resposta = 'lida' where id = 88921 $$, 'respondida, segue');
reset role;
update advertencias set recurso_em = now() - interval '5 days' where id = 88921;
select is((select parecer_ate from advertencias where id = 88921), pg_temp.hoje() + 5, 'so pelo portal, conta do envio');
update advertencias set recurso_papel_em = pg_temp.hoje() - 1 where id = 88921;
select is((select parecer_ate from advertencias where id = 88921), pg_temp.hoje() + 9, 'chegou o assinado, conta dele');

-- COPIA DO E-MAIL NA RESERVA (so com o segundo arquivo)
update reservas set solicitante_email = 'a@teste.local' where id = 88902;
select is((select solicitante_email from reservas where id = 88902), case when exists (select 1 from pg_trigger where tgname = 'zz_reservas_sem_email') then null else 'a@teste.local' end, 'depois do segundo arquivo a reserva nao guarda e-mail');

select is(somar_dias_uteis('2026-12-07', 1), '2026-12-09'::date, 'pula o 8 de dezembro');
select is(somar_dias_uteis('2027-05-26', 1), '2027-05-28'::date, 'pula Corpus Christi');

select * from finish();
rollback;
