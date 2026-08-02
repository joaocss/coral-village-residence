-- Coral Village Residence — Políticas de acesso (RLS) do cadastro.
-- Rode DEPOIS de cadastro.sql e de ter criado o primeiro usuário/perfil.
-- Define, no banco, o que cada papel pode ler e gravar.

-- Papel do usuário logado (security definer p/ não recursar na RLS de perfis).
create or replace function meu_papel()
returns text language sql stable security definer set search_path = public as $$
  select papel from perfis where id = auth.uid();
$$;

-- Unidade do usuário logado (para o morador ver a própria).
create or replace function minha_unidade()
returns bigint language sql stable security definer set search_path = public as $$
  select unidade_id from perfis where id = auth.uid();
$$;

-- PERFIS: cada um lê SOMENTE o próprio registro.
-- IMPORTANTE: a política da perfis NÃO pode chamar meu_papel() (que lê perfis),
-- senão vira recursão infinita. Gestão de perfis por síndico virá depois via RPC.
drop policy if exists perfis_self on perfis;
drop policy if exists perfis_sindico on perfis;
create policy perfis_self on perfis for select to authenticated
  using (id = auth.uid());

-- UNIDADES: todo autenticado lê; supervisor/síndico gravam.
drop policy if exists unidades_ler on unidades;
drop policy if exists unidades_gerir on unidades;
create policy unidades_ler on unidades for select to authenticated using (true);
create policy unidades_gerir on unidades for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

-- MORADORES: supervisor/síndico gerenciam tudo; morador lê os da própria unidade.
drop policy if exists moradores_gerir on moradores;
drop policy if exists moradores_propria on moradores;
create policy moradores_gerir on moradores for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));
create policy moradores_propria on moradores for select to authenticated
  using (unidade_id = minha_unidade());

-- FUNCIONÁRIOS: apenas supervisor/síndico.
drop policy if exists funcionarios_gerir on funcionarios;
create policy funcionarios_gerir on funcionarios for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));
