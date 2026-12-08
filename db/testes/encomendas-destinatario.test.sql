-- Testes de db/encomendas-destinatario.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.e@teste.local'),
  ('00000000-0000-0000-0000-0000000000e2', 'morador.e@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000e1', 'portaria.e@teste.local', 'Porteiro E', 'portaria', null, true),
  ('00000000-0000-0000-0000-0000000000e2', 'morador.e@teste.local', 'Morador E', 'morador', 1, true);
create function pg_temp.entrar(n text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', '00000000-0000-0000-0000-0000000000e' || n, true),
         set_config('request.jwt.claims', json_build_object('sub', '00000000-0000-0000-0000-0000000000e' || n, 'role', 'authenticated')::text, true);
$$;

select has_column('public', 'encomendas', 'destinatario', 'a coluna existe');

select pg_temp.entrar('1');
set local role authenticated;
select lives_ok($$ insert into encomendas (unidade_id, destinatario) values (1, 'Fulana E'), (2, 'Beltrano E') $$, 'portaria registra com o nome da etiqueta');
select lives_ok($$ insert into encomendas (unidade_id) values (1) $$, 'o nome e opcional');
select throws_ok($$ insert into encomendas (unidade_id, destinatario) values (1, repeat('x', 121)) $$, '23514', null, 'nome com mais de 120 caracteres e recusado');
select is((select count(*)::int from encomendas where destinatario in ('Fulana E', 'Beltrano E')), 2, 'portaria ve os dois nomes');
reset role;

select pg_temp.entrar('2');
set local role authenticated;
select is((select array_agg(destinatario) from encomendas where destinatario is not null), array['Fulana E'], 'morador ve so o nome das encomendas da unidade dele');
select throws_ok($$ insert into encomendas (unidade_id, destinatario) values (1, 'Falso E') $$, '42501', null, 'morador nao registra encomenda');
reset role;

select * from finish();
rollback;
