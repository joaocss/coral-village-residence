-- Testes de db/seguranca-lote4.sql. Roda dentro de uma transacao desfeita no fim.
begin;
create extension if not exists pgtap with schema extensions;
set search_path = public, extensions;
select plan(12);

insert into auth.users (id, email) values
  ('00000000-0000-0000-0000-0000000000c1', 'sem.perfil@teste.local'),
  ('00000000-0000-0000-0000-0000000000c2', 'morador.l4@teste.local'),
  ('00000000-0000-0000-0000-0000000000c3', 'sindico.l4@teste.local');
insert into perfis (id, email, nome, papel, unidade_id, ativo) values
  ('00000000-0000-0000-0000-0000000000c2', 'morador.l4@teste.local', 'Morador Quatro', 'morador', 1, true),
  ('00000000-0000-0000-0000-0000000000c3', 'sindico.l4@teste.local', 'Sindico Quatro', 'sindico', null, true);
insert into moradores (id, unidade_id, tipo, nome) values (8401, 1, 'dependente', 'Familiar L4');
insert into consentimentos (id, morador_id, unidade_id, finalidade) overriding system value
  values (5401, 8401, 1, 'imagem_identificacao');
insert into mural_posts (titulo, corpo) values ('Aviso L4', 'corpo');
insert into comunicados (titulo, corpo, alcance) values ('Comunicado L4', 'corpo', 'todos');
insert into areas_comuns (id, nome, ativo, antecedencia_max_dias) values (7401, 'Ativa L4', true, 30), (7402, 'Inativa L4', false, 30);
insert into storage.buckets (id, name, public) values ('comunidade', 'comunidade', true) on conflict (id) do nothing;
insert into storage.objects (bucket_id, name) values ('comunidade', 'achados/carteira.jpg');

create function pg_temp.entrar(uid text, email text) returns void language sql as $$
  select set_config('request.jwt.claim.sub', uid, true),
         set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated', 'email', email)::text, true);
$$;

-- Conta sem perfil (criada direto no Auth) nao le nada da comunidade.
select pg_temp.entrar('00000000-0000-0000-0000-0000000000c1', 'sem.perfil@teste.local');
set local role authenticated;
select is((select count(*) from comunicados where titulo = 'Comunicado L4')::int, 0, 'sem perfil nao le comunicados');
select is((select count(*) from mural_posts where titulo = 'Aviso L4')::int, 0, 'sem perfil nao le o mural');
select is((select count(*) from areas_comuns where nome like '%L4')::int, 0, 'sem perfil nao le areas');
reset role;

-- Visitante anonimo nao lista o bucket de achados.
set local role anon;
select is((select count(*) from storage.objects where bucket_id = 'comunidade')::int, 0, 'anonimo nao lista o bucket comunidade');
reset role;

-- Morador ativo.
select pg_temp.entrar('00000000-0000-0000-0000-0000000000c2', 'morador.l4@teste.local');
set local role authenticated;
select is((select count(*) from mural_posts where titulo = 'Aviso L4')::int, 1, 'morador ativo le o mural');
insert into reservas (id, area_id, unidade_id, data, solicitante_email, solicitante_nome)
  values (4401, 7401, 1, current_date + 5, 'vitima@fora.com', 'Outra Pessoa');
-- Depois de db/ciclo-2-depois.sql a reserva nao guarda e-mail nenhum.
select ok((select solicitante_nome = 'Morador Quatro' and coalesce(solicitante_email, 'morador.l4@teste.local') = 'morador.l4@teste.local'
  from reservas where id = 4401), 'e-mail e nome do solicitante vem do login');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (7402, 1, current_date + 5) $$,
  'P0001', null, 'area inativa nao aceita reserva');
select throws_ok($$ insert into reservas (area_id, unidade_id, data) values (7401, 1, current_date + 400) $$,
  'P0001', null, 'reserva alem da antecedencia maxima e recusada');
select throws_ok($$ insert into visitantes (unidade_id, nome, validade_fim) values (1, 'Visita', '2099-01-01') $$,
  'P0001', null, 'autorizacao de visitante por anos e recusada');
select throws_ok($$ update moradores set biometria_id = 'face-123' where id = 8401 $$,
  'P0001', null, 'morador nao grava biometria');
reset role;

-- Apagar o morador nao apaga a prova de consentimento.
delete from moradores where id = 8401;
select is((select count(*) from consentimentos where id = 5401)::int, 1, 'consentimento continua apos apagar o morador');
select is((select morador_id from consentimentos where id = 5401), null, 'consentimento fica sem o vinculo, com a prova preservada');

select * from finish();
rollback;
