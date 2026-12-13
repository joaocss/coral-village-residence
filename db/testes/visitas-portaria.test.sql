-- Testes de db/visitas-portaria.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(97);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000d1', 'portaria.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d2', 'portaria2.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d3', 'sindico.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d4', 'morador1.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d5', 'morador2.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d6', 'conselho.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d7', 'juridico.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d8', 'semperfil.v@teste.local'),
  ('00000000-0000-0000-0000-0000000000d9', 'supervisor.v@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000d1', 'portaria.v@teste.local', 'Porteiro Um', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000d2', 'portaria2.v@teste.local', 'Porteiro Dois', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000d3', 'sindico.v@teste.local', 'Sindico V', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000d4', 'morador1.v@teste.local', 'Moradora Um', 'morador', 1, true),
  ('00000000-0000-0000-0000-0000000000d5', 'morador2.v@teste.local', 'Morador Dois', 'morador', 2, true),
  ('00000000-0000-0000-0000-0000000000d6', 'conselho.v@teste.local', 'Conselho V', 'gestao', null, true),
  ('00000000-0000-0000-0000-0000000000d7', 'juridico.v@teste.local', 'Juridico V', 'juridico', null, true),
  ('00000000-0000-0000-0000-0000000000d9', 'supervisor.v@teste.local', 'Supervisor V', 'supervisor', null, true);
insert into moradores (id, unidade_id, tipo, nome) values
  (9501, 1, 'proprietario', 'Moradora Um'), (9502, 2, 'proprietario', 'Morador Dois');

create temp table marca (chave text primary key, valor text);
grant all on marca to authenticated, anon, service_role;

-- Entra como o usuario d<n>.
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000d' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000d' || n, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.sair() returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true);
$$;

select is((select ativo from modulos where chave = 'visitas_portaria'), false, 'modulo nasce desligado');
select is((select public from storage.buckets where id = 'visitantes'), false, 'bucket de fotos e privado');

-- MORADOR cria autorizacoes: o nome vem do login.
select pg_temp.entrar('4');
set local role authenticated;
insert into visitantes (id, unidade_id, nome, tipo, codigo, criado_por_nome)
  values (6501, 1, 'Convidada Um', 'visitante', 'AAA1', 'Nome Falso'),
         (6502, 1, 'Entregador Um', 'entrega', 'AAA2', null),
         (6503, 1, 'Cancelada Um', 'visitante', 'AAA3', null);
select is((select criado_por_nome from visitantes where id = 6501), 'Moradora Um', 'nome de quem autorizou vem do perfil');
update visitantes set status = 'cancelado' where id = 6503;
select throws_ok($$ select reservar_foto_visitante() $$, '42501', null, 'morador nao reserva foto');
select throws_ok($$ insert into pessoas_visitantes (nome, sem_foto_motivo) values ('Intruso', 'outro') $$,
  '42501', null, 'morador nao cadastra pessoa');
reset role;
select pg_temp.sair();
insert into visitantes (id, unidade_id, nome, tipo, validade_inicio, validade_fim)
  values (6504, 1, 'Vencida Um', 'visitante', '2020-01-01', '2020-01-02');

-- PORTARIA: reserva de foto.
select pg_temp.entrar('1');
set local role authenticated;
insert into marca values ('foto1', reservar_foto_visitante()), ('foto_vencida', reservar_foto_visitante()),
  ('foto_solta', reservar_foto_visitante()), ('foto2', reservar_foto_visitante());
select matches((select valor from marca where chave = 'foto1'), '^pessoas/[0-9a-f-]{36}\.jpg$', 'reserva devolve caminho gerado no banco');
select throws_ok($$ select * from fotos_a_apagar $$, '42501', null, 'navegador nao le a fila de fotos');
select lives_ok($$ insert into storage.objects (bucket_id, name) select 'visitantes', valor from marca where chave in ('foto1','foto_solta','foto2','foto_vencida') $$,
  'portaria envia no caminho que reservou');
select throws_ok($$ insert into storage.objects (bucket_id, name) values ('visitantes', 'pessoas/inventado.jpg') $$,
  '42501', null, 'envio sem reserva e recusado');
reset role;
select ok((select apagar_apos between now() + interval '119 minutes' and now() + interval '121 minutes'
             from fotos_a_apagar where caminho = (select valor from marca where chave = 'foto1')), 'reserva vale 2 horas');
update fotos_a_apagar set apagar_apos = now() - interval '1 minute'
  where caminho = (select valor from marca where chave = 'foto_vencida');

select pg_temp.entrar('2');
set local role authenticated;
insert into marca values ('foto_outro', reservar_foto_visitante());
reset role;

select pg_temp.entrar('1');
set local role authenticated;
select throws_ok($$ insert into storage.objects (bucket_id, name) select 'visitantes', valor from marca where chave = 'foto_outro' $$,
  '42501', null, 'envio em caminho reservado por outro login e recusado');
select throws_ok($$ insert into pessoas_visitantes (nome, foto_caminho) select 'Ana Foto', valor from marca where chave = 'foto_outro' $$,
  'P0001', null, 'pessoa nao usa foto reservada por outro login');

-- PORTARIA: pessoa.
insert into pessoas_visitantes (id, nome, foto_caminho, documento_numero, criado_por, criado_por_nome, ultima_visita_em)
  select 9601, '  Ana   Visitante ', valor, '12.345-x', '00000000-0000-0000-0000-0000000000d3', 'Falso', '2099-01-01' from marca where chave = 'foto1';
select is((select nome || '|' || documento_tipo || '|' || documento_numero from pessoas_visitantes where id = 9601),
  'Ana Visitante|outro|12345X', 'nome e documento normalizados');
select is((select criado_por_nome || '|' || coalesce(ultima_visita_em::text, 'nula') from pessoas_visitantes where id = 9601),
  'Porteiro Um|nula', 'autor do cadastro vem do login');
insert into pessoas_visitantes (nome, sem_foto_motivo) values ('JOSÉ Conceição', 'outro');
select is((select count(*) from pessoas_visitantes where nome_busca ilike '%jose%conceicao%')::int, 1, 'busca por nome ignora acento');
select throws_ok($$ insert into pessoas_visitantes (nome) values ('Sem Foto') $$, '23514', null, 'sem foto e sem motivo e recusado');
select throws_ok($$ insert into pessoas_visitantes (nome, menor, documento_numero) values ('Crianca Um', true, '123') $$,
  '23514', null, 'menor com documento e recusado');
select throws_ok($$ insert into pessoas_visitantes (nome, menor, foto_caminho) select 'Crianca Um', true, valor from marca where chave = 'foto2' $$,
  '23514', null, 'menor com foto e recusado');
select throws_ok($$ insert into pessoas_visitantes (nome, foto_caminho) values ('Foto Inventada', 'pessoas/inventado.jpg') $$,
  'P0001', null, 'foto sem reserva e recusada');
select throws_ok($$ insert into pessoas_visitantes (nome, foto_caminho) select 'Foto Vencida', valor from marca where chave = 'foto_vencida' $$,
  'P0001', null, 'foto com reserva vencida e recusada');
select throws_ok($$ update pessoas_visitantes set preservar_ate = '2099-01-01' where id = 9601 $$,
  'P0001', null, 'portaria nao define preservacao');
insert into pessoas_visitantes (id, nome, sem_foto_motivo, documento_tipo, documento_numero) values
  (9602, 'Bruno', 'recusou', 'rg', '111'),
  (9603, 'Carla Sem Documento', 'sem_camera', null, null),
  (9604, 'Davi Prestador', 'sem_camera', 'cpf', '000.111.222-33');
insert into pessoas_visitantes (id, nome, menor) values (9605, 'Crianca Dois', true);
select is((select sem_foto_motivo from pessoas_visitantes where id = 9605), 'menor', 'menor recebe o motivo automaticamente');

-- PORTARIA: visita.
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, registrado_por, registrado_por_nome, entrada_em, saida_em, avisado_em)
  values (9701, 9601, 1, 'Moradora Um', 'interfone', '00000000-0000-0000-0000-0000000000d3', 'Falso', now() - interval '1 day', now(), now());
select ok((select registrado_por = '00000000-0000-0000-0000-0000000000d1' and registrado_por_nome = 'Porteiro Um'
             and entrada_em = now() and saida_em is null and avisado_em is null from visitas where id = 9701),
  'porteiro e horario vem do banco');
select ok((select ultima_visita_em = now() from pessoas_visitantes where id = 9601), 'ultima visita atualizada');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, registro_tardio, entrada_em)
  values (9601, 1, 'Moradora Um', 'interfone', true, now() - interval '72 hours') $$, 'P0001', null, 'registro tardio de 72 h e recusado');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, registro_tardio, entrada_em)
  values (9601, 1, 'Moradora Um', 'interfone', true, now() + interval '1 hour') $$, 'P0001', null, 'registro tardio no futuro e recusado');
select lives_ok($$ insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, registro_tardio, entrada_em, saida_em)
  values (9702, 9601, 2, 'Morador Dois', 'telefone', true, now() - interval '2 hours', now() - interval '1 hour') $$, 'registro tardio de 2 h passa');
select is((select entrada_em from visitas where id = 9702), now() - interval '2 hours', 'registro tardio guarda a hora informada');
select throws_ok($$ insert into visitas (pessoa_id, liberado_por_nome, liberacao_meio) values (9601, 'Alguem', 'interfone') $$,
  '23514', null, 'visita sem unidade e recusada');
select lives_ok($$ insert into visitas (pessoa_id, liberado_por_nome, liberacao_meio) values (9601, 'Sindico V', 'administracao') $$,
  'visita ao condominio liberada pela administracao passa');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberacao_meio) values (9601, 1, 'interfone') $$,
  '23502', null, 'quem liberou e obrigatorio');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, liberado_por_morador_id)
  values (9601, 1, 'Morador Dois', 'interfone', 9502) $$, 'P0001', null, 'morador de outra unidade nao libera');
select lives_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, liberado_por_morador_id)
  values (9601, 1, 'Moradora Um', 'interfone', 9501) $$, 'morador da unidade libera');

-- Autorizacao do morador.
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio) values (9601, 1, 'Moradora Um', 'pre_autorizacao') $$,
  'P0001', null, 'pre-autorizacao exige apontar a autorizacao');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9601, 1, 'Moradora Um', 'pre_autorizacao', 6504) $$,
  'P0001', 'A autorização está fora da validade.', 'autorizacao vencida e recusada');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9601, 1, 'Moradora Um', 'pre_autorizacao', 6503) $$,
  'P0001', 'Esta autorização não está mais válida.', 'autorizacao cancelada e recusada');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9601, 2, 'Moradora Um', 'pre_autorizacao', 6501) $$,
  'P0001', 'A autorização é de outra unidade.', 'autorizacao de outra unidade e recusada');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9601, 1, 'Moradora Um', 'pre_autorizacao', 6502) $$,
  'P0001', 'Entregador não entra com autorização do morador (Regimento, art. 13).', 'autorizacao de entrega nao vira visita comum');
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id)
  values (9703, 9603, 1, 'Nome Digitado', 'pre_autorizacao', 6501);
select is((select status from visitantes where id = 6501), 'utilizado', 'autorizacao usada fica utilizado');
select is((select liberado_por_nome from visitas where id = 9703), 'Moradora Um', 'quem liberou vem da autorizacao');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, autorizacao_id) values (9601, 1, 'Moradora Um', 'pre_autorizacao', 6501) $$,
  'P0001', null, 'autorizacao nao serve duas vezes');

-- Regimento: prestador e entrega.
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9603, 1, 'prestador', 'Moradora Um', 'interfone') $$,
  '%art. 11%', 'prestador sem documento e recusado');
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9602, 1, 'prestador', 'Moradora Um', 'interfone') $$,
  '%art. 11%', 'prestador com um nome so e recusado');
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9605, 1, 'prestador', 'Moradora Um', 'interfone') $$,
  '%art. 11%', 'prestador menor e recusado');
select lives_ok($$ insert into visitas (id, pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9704, 9604, 1, 'prestador', 'Moradora Um', 'interfone') $$,
  'prestador com nome completo e documento passa');
select lives_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, documento_conferido) values (9603, 1, 'Moradora Um', 'interfone', true), (9603, 1, 'Moradora Um', 'interfone', false) $$,
  'visitante comum passa sem documento');
select throws_like($$ update pessoas_visitantes set documento_numero = null where id = 9604 $$, '%art. 11%', 'documento de prestador nao se apaga');
select throws_like($$ update pessoas_visitantes set nome = 'Davi' where id = 9604 $$, '%art. 11%', 'nome completo de prestador nao se reduz');
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio, observacao) values (9604, 1, 'entrega', 'Moradora Um', 'interfone', 'geladeira grande') $$,
  '%art. 13%', 'entrega liberada por interfone e recusada');
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9604, 1, 'entrega', 'Sindico V', 'administracao') $$,
  '%art. 13%', 'entrega sem justificativa e recusada');
select lives_ok($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio, observacao) values (9604, 1, 'entrega', 'Sindico V', 'administracao', 'geladeira grande') $$,
  'entrega excepcional passa');

-- Saida.
update visitas set saida_em = now() + interval '3 days' where id = 9704;
select ok((select saida_em = now() and saida_registrada_por_nome = 'Porteiro Um' from visitas where id = 9704), 'saida usa a hora do banco e o login');
select throws_ok($$ update visitas set saida_em = null where id = 9704 $$, 'P0001', null, 'portaria nao desfaz a saida');
select throws_ok($$ update visitas set unidade_id = 2 where id = 9701 $$, 'P0001', null, 'portaria nao troca a unidade');
select throws_ok($$ update visitas set liberado_por_nome = 'Outra Pessoa' where id = 9701 $$, 'P0001', null, 'portaria nao troca quem liberou');
delete from visitas where id = 9701;
delete from pessoas_visitantes where id = 9601;
select is((select count(*) from visitas where id = 9701)::int, 1, 'portaria nao apaga visita');
select is((select count(*) from pessoas_visitantes where id = 9601)::int, 1, 'portaria nao apaga pessoa');
select is((select count(*) from storage.objects where bucket_id = 'visitantes')::int, 4, 'portaria le as fotos');
delete from storage.objects where bucket_id = 'visitantes';
select is((select count(*) from storage.objects where bucket_id = 'visitantes')::int, 4, 'portaria nao apaga foto');

-- Troca de foto.
update pessoas_visitantes set foto_caminho = (select valor from marca where chave = 'foto2') where id = 9601;
reset role;
select is((select reservado_por from fotos_a_apagar where caminho = (select valor from marca where chave = 'foto1')), null, 'foto trocada entra na fila');
select is((select count(*) from fotos_a_apagar where caminho = (select valor from marca where chave = 'foto1'))::int, 1, 'foto trocada tem uma linha na fila');
select is((select count(*) from fotos_a_apagar where caminho = (select valor from marca where chave = 'foto2'))::int, 0, 'foto em uso sai da fila');
select is((select count(*) from storage.objects o where bucket_id = 'visitantes'
            and not exists (select 1 from pessoas_visitantes p where p.foto_caminho = o.name)
            and not exists (select 1 from fotos_a_apagar f where f.caminho = o.name))::int, 0, 'nao existe foto solta no bucket');

-- SUPERVISOR registra, mas nao corrige nem apaga.
select pg_temp.entrar('9');
set local role authenticated;
select lives_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, liberado_por_morador_id) values (9603, 1, 'Moradora Um', 'presencial', 9501) $$, 'supervisor registra visita');
select throws_ok($$ update visitas set unidade_id = 2 where id = 9701 $$, 'P0001', null, 'supervisor nao corrige visita');
reset role;

-- MORADOR: so pela funcao, so a propria unidade.
select pg_temp.entrar('4');
set local role authenticated;
select is((select count(*) from pessoas_visitantes)::int + (select count(*) from visitas)::int, 0, 'morador nao le as tabelas');
select is((select count(*) from storage.objects where bucket_id = 'visitantes')::int, 0, 'morador nao le as fotos');
select throws_ok($$ insert into visitas (pessoa_id, unidade_id, liberado_por_nome, liberacao_meio) values (9601, 1, 'Moradora Um', 'interfone') $$,
  '42501', null, 'morador nao registra visita');
select ok(exists (select 1 from visitas_da_minha_unidade() where id = 9701), 'morador ve a visita da propria unidade');
select ok(not exists (select 1 from visitas_da_minha_unidade() where id = 9702), 'morador nao ve a visita de outra unidade');
select is((select string_agg(k, ',' order by k) from (select jsonb_object_keys(to_jsonb(t)) k from (select * from visitas_da_minha_unidade() limit 1) t) x),
  'acompanhantes,entrada_em,id,liberacao_meio,liberado_por_nome,nome,saida_em,tipo', 'morador nao recebe foto nem documento');
select throws_ok($$ select visitas_aplicar_retencao(90) $$, '42501', null, 'retencao nao roda pelo navegador');
reset role;

-- CONSELHO, JURIDICO e conta sem perfil: nada.
select pg_temp.entrar('6');
set local role authenticated;
select is((select count(*) from pessoas_visitantes)::int + (select count(*) from visitas)::int + (select count(*) from visitas_da_minha_unidade())::int, 0, 'conselho nao le nada');
reset role;
select pg_temp.entrar('7');
set local role authenticated;
select is((select count(*) from pessoas_visitantes)::int + (select count(*) from visitas)::int + (select count(*) from visitas_da_minha_unidade())::int, 0, 'juridico nao le nada');
reset role;
select pg_temp.entrar('8');
set local role authenticated;
select is((select count(*) from pessoas_visitantes)::int + (select count(*) from visitas)::int + (select count(*) from visitas_da_minha_unidade())::int, 0, 'conta sem perfil nao le nada');
reset role;
select pg_temp.sair();
set local role anon;
select throws_ok($$ select * from visitas $$, '42501', null, 'anonimo nao le visitas');
select throws_ok($$ select * from visitas_da_minha_unidade() $$, '42501', null, 'anonimo nao executa a funcao do morador');
reset role;

-- SINDICO corrige, preserva e apaga, mas nao fura o Regimento nem reescreve autoria.
select pg_temp.entrar('3');
set local role authenticated;
select throws_like($$ insert into visitas (pessoa_id, unidade_id, tipo, liberado_por_nome, liberacao_meio) values (9603, 1, 'prestador', 'Sindico V', 'administracao') $$,
  '%art. 11%', 'sindico tambem nao registra prestador sem documento');
select throws_like($$ update visitas set tipo = 'prestador' where id = 9703 $$, '%art. 11%', 'correcao para prestador exige documento');
update visitas set unidade_id = 2, registrado_por_nome = 'Falso' where id = 9701;
select is((select unidade_id || '|' || registrado_por_nome from visitas where id = 9701), '2|Porteiro Um', 'sindico corrige a unidade e a autoria fica');
select lives_ok($$ update pessoas_visitantes set preservar_ate = '2099-01-01' where id = 9602 $$, 'sindico define preservacao');
delete from moradores where id = 9501;
delete from visitas where id = 9703;
delete from pessoas_visitantes where id = 9601;
select is((select count(*) from visitas where pessoa_id = 9601)::int, 0, 'apagar a pessoa apaga as visitas');
reset role;
select is((select count(*) from fotos_a_apagar where caminho = (select valor from marca where chave = 'foto2'))::int, 1, 'foto da pessoa apagada entra na fila');

-- AUDITORIA.
select ok(exists (select 1 from auditoria where entidade = 'visita' and acao = 'registrar' and entidade_id = 9701 and ator_nome = 'Porteiro Um' and papel = 'portaria'), 'entrada auditada com o autor');
select ok(exists (select 1 from auditoria where entidade = 'visita' and acao = 'baixar' and entidade_id = 9704), 'saida auditada');
select ok(exists (select 1 from auditoria where entidade = 'visita' and acao = 'atualizar' and entidade_id = 9701 and ator_nome = 'Sindico V'), 'correcao auditada');
select is((select count(*) from auditoria where entidade = 'visitante_pessoa' and acao = 'excluir' and entidade_id = 9601)::int, 1, 'exclusao da pessoa auditada');
select is((select string_agg(entidade_id::text, ',') from auditoria where entidade = 'visita' and acao = 'excluir'), '9703', 'so a visita apagada direto e auditada, a cascata nao');
select is((select string_agg(entidade_id::text, ',') from auditoria where entidade = 'visita' and acao = 'atualizar'), '9701', 'apagar um morador nao vira correcao de visita');
select is((select count(*) from auditoria where entidade in ('visita','visitante_pessoa')
            and descricao ~* '(ana|visitante|bruno|carla|davi|12345X|00011122233)')::int, 0, 'auditoria sem nome nem documento');

-- RETENCAO (como o Worker).
select pg_temp.sair();
insert into pessoas_visitantes (id, nome, sem_foto_motivo, criado_em, preservar_ate) values
  (9611, 'Antiga Sem Volta', 'outro', now() - interval '100 days', null),
  (9612, 'Antiga Que Volta', 'outro', now() - interval '100 days', null),
  (9613, 'Antiga Preservada', 'outro', now() - interval '100 days', '2099-01-01'),
  (9614, 'Antiga Nunca Entrou', 'outro', now() - interval '100 days', null);
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberacao_meio, entrada_em) values
  (9711, 9611, 1, 'Moradora Um', 'interfone', now() - interval '100 days'),
  (9712, 9612, 1, 'Moradora Um', 'interfone', now() - interval '100 days'),
  (9713, 9612, 1, 'Moradora Um', 'interfone', now() - interval '10 days'),
  (9714, 9613, 1, 'Moradora Um', 'interfone', now() - interval '100 days');
insert into visitantes (id, unidade_id, nome, status, criado_em) values (6510, 1, 'Autorizacao Velha', 'utilizado', now() - interval '100 days');
set local role service_role;
select throws_ok($$ select visitas_aplicar_retencao(5) $$, 'P0001', null, 'retencao abaixo de 30 dias e recusada');
select is(visitas_aplicar_retencao(90) - 'eventos', '{"visitas": 2, "pessoas": 2, "recorrentes": 0, "autorizacoes": 0}'::jsonb, 'retencao apaga so o vencido');
select lives_ok($$ select * from fotos_a_apagar $$, 'Worker le a fila de fotos');
reset role;
select is((select string_agg(id::text, ',' order by id) from pessoas_visitantes where id between 9611 and 9614), '9612,9613', 'ficam quem voltou e quem esta preservado');
select is((select string_agg(id::text, ',' order by id) from visitas where id between 9711 and 9714), '9713,9714', 'ficam a visita recente e a preservada');
select is((select count(*) from visitantes where id = 6510)::int, 1, 'autorizacao antiga fica por padrao');
select is((visitas_aplicar_retencao(90, true) ->> 'autorizacoes')::int, 1, 'autorizacao antiga sai quando ligado');

select * from finish();
rollback;
