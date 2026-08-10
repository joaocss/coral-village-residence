-- Coral Village Residence — Perfil ENGENHEIRO (acesso só a manutenção/licenças).
-- Rode no SQL Editor DEPOIS de cadastro.sql, contratos-licencas.sql e
-- manutencao-preventiva.sql.
--
-- Cria o papel 'engenheiro': um perfil restrito que enxerga APENAS o gerenciamento
-- de manutenção preventiva/corretiva e licenças (mais a IA e o registro de execuções
-- com empresa/data/valor). Não vê morador, financeiro, reservas, jurídico etc.

-- 1) Acrescenta 'engenheiro' ao CHECK de perfis.papel (dropa o check atual, seja
--    qual for o nome, e recria com o papel novo).
do $$
declare c record;
begin
  for c in
    select conname from pg_constraint
    where conrelid = 'perfis'::regclass and contype = 'c'
      and pg_get_constraintdef(oid) ilike '%papel%'
  loop
    execute 'alter table perfis drop constraint ' || quote_ident(c.conname);
  end loop;
  alter table perfis add constraint perfis_papel_check
    check (papel in ('morador','gestao','supervisor','subsindico','sindico','portaria','juridico','administradora','superadmin','engenheiro'));
end $$;

-- 2) Deixa o engenheiro gerenciar manutenções por padrão (síndico pode remover na UI).
update manutencao_config
  set papeis_gestao = papeis_gestao || array['engenheiro']
  where id = 1 and not ('engenheiro' = any(papeis_gestao));

-- 3) RLS: o engenheiro lê/gerencia licenças (política aditiva; não altera as existentes).
drop policy if exists licencas_engenheiro on licencas;
create policy licencas_engenheiro on licencas for all to authenticated
  using (meu_papel() = 'engenheiro')
  with check (meu_papel() = 'engenheiro');
