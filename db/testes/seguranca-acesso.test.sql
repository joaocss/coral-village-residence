-- Testes de db/seguranca-acesso.sql: perfil inativo e bucket documentos-portal por alcance.
-- Roda dentro de uma transacao desfeita no fim; ver db/testes/rodar.sh.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(13);

-- Duas unidades, um morador em cada, um sindico e uma conta sem perfil
-- (criada direto no Supabase Auth, sem convite).
insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000e0', 'sem.perfil@teste.local'),
  ('00000000-0000-0000-0000-00000000000a', 'morador.a@teste.local'),
  ('00000000-0000-0000-0000-00000000000b', 'morador.b@teste.local'),
  ('00000000-0000-0000-0000-00000000000c', 'sindico@teste.local');
insert into perfis (id, email, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-00000000000a', 'morador.a@teste.local', 'morador', 1, true),
  ('00000000-0000-0000-0000-00000000000b', 'morador.b@teste.local', 'morador', 2, true),
  ('00000000-0000-0000-0000-00000000000c', 'sindico@teste.local', 'sindico', null, true);
insert into moradores (unidade_id, tipo, nome) values (1, 'proprietario', 'Morador A'), (2, 'proprietario', 'Morador B');

insert into storage.buckets (id, name, public) values ('documentos-portal', 'documentos-portal', false)
  on conflict (id) do nothing;
insert into documentos_portal (id, titulo, caminho, alcance) values
  (9001, 'Para todos', 'teste/todos.pdf', 'todos'),
  (9002, 'So sindico', 'teste/sindico.pdf', 'sindico'),
  (9003, 'Unidade 1', 'teste/unidade1.pdf', 'selecionados'),
  (9004, 'Unidade 2', 'teste/unidade2.pdf', 'selecionados');
insert into documento_portal_alvos (documento_id, unidade_id) values (9003, 1), (9004, 2);
insert into storage.objects (bucket_id, name) values
  ('documentos-portal', 'teste/todos.pdf'), ('documentos-portal', 'teste/sindico.pdf'),
  ('documentos-portal', 'teste/unidade1.pdf'), ('documentos-portal', 'teste/unidade2.pdf'),
  ('documentos-portal', 'teste/sem-linha.pdf');

create function pg_temp.entrar(uid text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', uid, true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
$$;
create function pg_temp.arquivos_visiveis() returns text language sql as $$
  select coalesce(string_agg(name, ',' order by name), '') from storage.objects where bucket_id = 'documentos-portal';
$$;

-- Conta sem perfil nao le nem a lista de unidades.
select pg_temp.entrar('00000000-0000-0000-0000-0000000000e0');
set local role authenticated;
select is((select count(*) from unidades)::int, 0, 'conta sem perfil nao le unidades');
reset role;

-- Morador ativo da unidade 1.
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select is(meu_papel(), 'morador', 'morador ativo tem papel');
select is(minha_unidade(), 1::bigint, 'morador ativo tem unidade');
select is((select count(*) from moradores where nome like 'Morador %')::int, 1, 'morador ativo ve so a propria unidade');
select is(pg_temp.arquivos_visiveis(), 'teste/todos.pdf,teste/unidade1.pdf',
  'morador ve arquivo de alcance todos e o da propria unidade, nao o do sindico, o de outra unidade nem o sem linha');

-- Sindico ve tudo, inclusive arquivo sem linha na tabela.
reset role;
select pg_temp.entrar('00000000-0000-0000-0000-00000000000c');
set local role authenticated;
select is(pg_temp.arquivos_visiveis(),
  'teste/sem-linha.pdf,teste/sindico.pdf,teste/todos.pdf,teste/unidade1.pdf,teste/unidade2.pdf',
  'sindico ve todos os arquivos do bucket');

-- Morador da unidade 1 e desativado.
reset role;
update perfis set ativo = false where id = '00000000-0000-0000-0000-00000000000a';
select pg_temp.entrar('00000000-0000-0000-0000-00000000000a');
set local role authenticated;
select is(meu_papel(), null, 'perfil inativo fica sem papel');
select is(minha_unidade(), null, 'perfil inativo fica sem unidade');
select is((select count(*) from moradores where nome like 'Morador %')::int, 0, 'perfil inativo nao ve moradores');
select is(pg_temp.arquivos_visiveis(), '', 'perfil inativo nao ve arquivos do portal');

-- Sindico desativado perde a gestao.
reset role;
update perfis set ativo = false where id = '00000000-0000-0000-0000-00000000000c';
select pg_temp.entrar('00000000-0000-0000-0000-00000000000c');
set local role authenticated;
select is(meu_papel(), null, 'sindico inativo fica sem papel');
select is((select count(*) from moradores where nome like 'Morador %')::int, 0, 'sindico inativo nao ve moradores');
select is(pg_temp.arquivos_visiveis(), '', 'sindico inativo nao ve arquivos');

reset role;
select * from finish();
rollback;
