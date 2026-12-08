-- Testes de db/visitas-correcoes.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(25);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.c@teste.local'),
  ('00000000-0000-0000-0000-0000000000e3', 'sindico.c@teste.local'),
  ('00000000-0000-0000-0000-0000000000e4', 'morador.c@teste.local'),
  ('00000000-0000-0000-0000-0000000000e9', 'supervisor.c@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.c@teste.local', 'Porteiro C', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000e3', 'sindico.c@teste.local', 'Sindico C', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000e4', 'morador.c@teste.local', 'Morador C', 'morador', 1, true),
  ('00000000-0000-0000-0000-0000000000e9', 'supervisor.c@teste.local', 'Supervisor C', 'supervisor', null, true);
insert into moradores (id, unidade_id, tipo, nome) values (9551, 1, 'proprietario', 'Morador C');

create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000e' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000e' || n, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.sair() returns void language sql as $$
  select set_config('request.jwt.claim.sub', '', true), set_config('request.jwt.claims', '', true);
$$;

-- PORTARIA registra a entrada e a saida: rotina nao vira correcao.
select pg_temp.entrar('1');
set local role authenticated;
insert into pessoas_visitantes (id, nome, documento_tipo, documento_numero, sem_foto_motivo)
  values (9651, 'Elisa Souza', 'rg', '111222', 'recusou'), (9652, 'Fabio Lima', 'cpf', '99988877766', 'recusou');
insert into visitas (id, pessoa_id, unidade_id, liberado_por_nome, liberado_por_morador_id, liberacao_meio)
  values (9751, 9651, 1, 'Morador C', 9551, 'interfone'), (9752, 9652, 1, 'Morador C', null, 'interfone');
update visitas set saida_em = now() where id = 9751;
reset role;
select is((select count(*) from visitantes_correcoes)::int, 0, 'entrada e saida nao geram correcao');

select pg_temp.entrar('1');
set local role authenticated;
update pessoas_visitantes set nome = 'Elisa Souza Lima' where id = 9651;
select is((select count(*) from visitantes_correcoes)::int, 0, 'portaria nao le o historico');
select throws_ok($$ insert into visitantes_correcoes (pessoa_id, campo) values (9651, 'nome') $$, '42501', null, 'portaria nao grava no historico');
reset role;
select is((select antes || '|' || depois || '|' || feito_por_nome from visitantes_correcoes where campo = 'nome'),
  'Elisa Souza|Elisa Souza Lima|Porteiro C', 'troca de nome guarda antes, depois e autor');

-- SINDICO corrige a visita e le o historico.
select pg_temp.entrar('3');
set local role authenticated;
update visitas set unidade_id = 2, liberado_por_nome = 'Outra Pessoa', liberado_por_morador_id = null where id = 9751;
select is((select string_agg(campo, ',' order by campo) from visitantes_correcoes where visita_id = 9751), 'liberado_por,unidade', 'uma linha por campo alterado');
select is((select antes || '|' || depois || '|' || feito_por_nome from visitantes_correcoes where visita_id = 9751 and campo = 'unidade'),
  (select a.identificador || '|' || b.identificador || '|Sindico C' from unidades a, unidades b where a.id = 1 and b.id = 2), 'unidade aparece pelo nome');
select is((select antes || '|' || depois from visitantes_correcoes where visita_id = 9751 and campo = 'liberado_por'), 'Morador C|Outra Pessoa', 'quem liberou: antes e depois');
update visitas set saida_em = entrada_em + interval '2 hours' where id = 9751;
select is((select count(*) from visitantes_correcoes where visita_id = 9751 and campo = 'saida' and antes is not null and depois is not null)::int, 1, 'mudar a saida ja registrada e correcao');
update visitas set saida_em = null where id = 9751;
select is((select count(*) from visitantes_correcoes where visita_id = 9751 and campo = 'saida' and depois is null)::int, 1, 'desfazer a saida e correcao');
update visitas set liberado_por_nome = liberado_por_nome where id = 9751;
select is((select count(*) from visitantes_correcoes where visita_id = 9751)::int, 4, 'salvar sem mudar nada nao gera linha');
update visitas set unidade_id = null, liberacao_meio = 'administracao' where id = 9752;
select is((select depois from visitantes_correcoes where visita_id = 9752 and campo = 'unidade'), 'Condomínio', 'sem unidade aparece como Condominio');
update pessoas_visitantes set documento_numero = '333444' where id = 9651;
select is((select antes || '|' || depois from visitantes_correcoes where pessoa_id = 9651 and campo = 'documento'), 'RG 111222|RG 333444', 'documento: antes e depois');
select throws_ok($$ update visitantes_correcoes set antes = 'x' $$, '42501', null, 'sindico nao altera o historico');
select throws_ok($$ delete from visitantes_correcoes $$, '42501', null, 'sindico nao apaga o historico');

-- MENOR: o documento some tambem do historico.
update pessoas_visitantes set menor = true, documento_tipo = null, documento_numero = null where id = 9652;
select is((select antes from visitantes_correcoes where pessoa_id = 9652 and campo = 'documento'), 'apagado', 'documento de menor nao fica no historico');
reset role;

-- Apagar o morador so anula a referencia.
select pg_temp.sair();
delete from moradores where id = 9551;
select is((select count(*) from visitantes_correcoes where visita_id = 9751)::int, 4, 'apagar morador nao vira correcao');
update visitas set avisado_em = now() where id = 9751;
select is((select count(*) from visitantes_correcoes where visita_id = 9751)::int, 4, 'aviso do Worker nao vira correcao');
update visitas set acompanhantes = 3 where id = 9751;
select is((select feito_por_nome from visitantes_correcoes where visita_id = 9751 and campo = 'acompanhantes'), 'fora do painel', 'mudanca direta no banco tambem fica marcada');

-- Quem nao pode ler.
select pg_temp.entrar('9');
set local role authenticated;
select is((select count(*) from visitantes_correcoes)::int, 0, 'supervisor nao le');
select pg_temp.entrar('4');
select is((select count(*) from visitantes_correcoes)::int, 0, 'morador nao le');
reset role;
select pg_temp.sair();
set local role anon;
select throws_ok($$ select * from visitantes_correcoes $$, '42501', null, 'anonimo nao le');
reset role;

-- A auditoria continua sem dado do visitante.
select is((select count(*) from auditoria where entidade in ('visita','visitante_pessoa')
            and descricao ~* '(elisa|fabio|111222|333444|99988877766)')::int, 0, 'auditoria sem nome nem documento');

-- RETENCAO: sai a correcao antiga de quem continua vindo; preservado fica.
update visitantes_correcoes set feito_em = now() - interval '100 days' where pessoa_id = 9651 and campo = 'nome';
update visitantes_correcoes set feito_em = now() - interval '100 days' where pessoa_id = 9652;
update pessoas_visitantes set preservar_ate = '2099-01-01' where id = 9652;
set local role service_role;
select visitas_aplicar_retencao(90);
reset role;
select is((select count(*) from visitantes_correcoes where pessoa_id = 9651 and campo = 'nome')::int, 0, 'correcao vencida sai');
select ok((select count(*) from visitantes_correcoes where pessoa_id = 9652 and feito_em < now() - interval '90 days') > 0, 'correcao de pessoa preservada fica');
delete from pessoas_visitantes where id = 9651;
select is((select count(*) from visitantes_correcoes where pessoa_id = 9651)::int, 0, 'excluir a pessoa apaga as correcoes');

select * from finish();
rollback;
