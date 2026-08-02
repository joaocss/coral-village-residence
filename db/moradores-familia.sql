-- Coral Village Residence — Morador gerencia a própria família.
-- Rode no SQL Editor do Supabase DEPOIS de cadastro.sql e politicas.sql.
--
-- Habilita: (1) tipo "dependente" para familiares; (2) o morador logado
-- registrar e gerir pessoas da PRÓPRIA unidade, sem nunca tocar no
-- proprietário (que continua sob responsabilidade da gestão).

-- 1) Permitir o tipo "dependente" (familiares cadastrados pelo morador).
alter table moradores drop constraint if exists moradores_tipo_check;
alter table moradores add constraint moradores_tipo_check
  check (tipo in ('proprietario','inquilino','dependente'));

-- 2) Morador insere pessoas na PRÓPRIA unidade (nunca como proprietário).
drop policy if exists moradores_familia_inserir on moradores;
create policy moradores_familia_inserir on moradores for insert to authenticated
  with check (unidade_id = minha_unidade() and tipo <> 'proprietario');

-- 3) Morador edita a própria família (nunca o proprietário).
drop policy if exists moradores_familia_editar on moradores;
create policy moradores_familia_editar on moradores for update to authenticated
  using (unidade_id = minha_unidade() and tipo <> 'proprietario')
  with check (unidade_id = minha_unidade() and tipo <> 'proprietario');

-- 4) Morador remove pessoas da própria família (nunca o proprietário).
drop policy if exists moradores_familia_excluir on moradores;
create policy moradores_familia_excluir on moradores for delete to authenticated
  using (unidade_id = minha_unidade() and tipo <> 'proprietario');
