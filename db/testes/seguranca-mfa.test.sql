-- Testes de db/seguranca-mfa.sql: com fator verificado, so a sessao aal2 tem acesso.
-- Roda dentro de uma transacao desfeita no fim; ver db/testes/rodar.sh.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(7);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000a1', 'sindico.2fa@teste.local'),
  ('00000000-0000-0000-0000-0000000000a2', 'morador.sem2fa@teste.local');
insert into perfis (id, email, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000a1', 'sindico.2fa@teste.local', 'sindico', null, true),
  ('00000000-0000-0000-0000-0000000000a2', 'morador.sem2fa@teste.local', 'morador', 1, true);
insert into auth.mfa_factors (user_id, status) values
  ('00000000-0000-0000-0000-0000000000a1', 'verified'),
  ('00000000-0000-0000-0000-0000000000a2', 'unverified');

create function pg_temp.entrar(uid text, aal text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', uid, true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'aal', aal)::text, true);
$$;

select pg_temp.entrar('00000000-0000-0000-0000-0000000000a1', 'aal1');
set local role authenticated;
select is(meu_papel(), null, 'sindico com 2FA em sessao aal1 fica sem papel');
select is(perfil_ativo(), false, 'sindico com 2FA em sessao aal1 nao conta como perfil ativo');
select is((select count(*) from unidades)::int, 0, 'sindico com 2FA em aal1 nao le unidades');
reset role;

select pg_temp.entrar('00000000-0000-0000-0000-0000000000a1', 'aal2');
set local role authenticated;
select is(meu_papel(), 'sindico', 'sindico com 2FA em sessao aal2 tem papel');
select ok((select count(*) from unidades) > 0, 'sindico com 2FA em aal2 le unidades');
reset role;

select pg_temp.entrar('00000000-0000-0000-0000-0000000000a2', 'aal1');
set local role authenticated;
select is(meu_papel(), 'morador', 'quem nao ativou 2FA (fator nao verificado) segue em aal1');
select is(minha_unidade(), 1::bigint, 'morador sem 2FA mantem a unidade');
reset role;

select * from finish();
rollback;
