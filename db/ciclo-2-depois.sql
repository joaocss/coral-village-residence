-- Coral Village Residence: ciclo 2 do banco, parte 2: fecha o que o painel antigo ainda usa.
-- Rode DEPOIS de publicar o painel novo e de todos recarregarem a pagina: com o painel antigo
-- aberto, a portaria, o juridico e a administradora ficariam sem a lista de moradores.
-- Pode rodar mais de uma vez. So esvazia a copia do e-mail gravada em cada reserva.

do $$
begin
  if to_regprocedure('public.moradores_lista(bigint)') is null
     or to_regprocedure('public.morador_da_unidade(bigint, bigint)') is null
     or position('morador_da_unidade' in (select prosrc from pg_proc where oid = 'public.visitas_regras()'::regprocedure)) = 0
     or not exists (select 1 from information_schema.columns where table_schema = 'public'
                     and table_name = 'advertencias' and column_name = 'decisao') then
    raise exception 'Rode antes db/ciclo-2-antes.sql. Nada foi alterado.';
  end if;
end $$;

-- 1. CPF e e-mail dos moradores: estes papeis passam a usar moradores_lista().
drop policy if exists moradores_portaria_ler on moradores;
drop policy if exists moradores_juridico_ler on moradores;
drop policy if exists moradores_administradora_ler on moradores;

-- A reserva guardava uma copia do e-mail de quem pediu, que esses papeis leem. O aviso agora
-- busca o e-mail no login. Reserva lancada sem login guarda o contato.
create or replace function reservas_sem_email()
returns trigger language plpgsql set search_path = public as $$
begin
  if new.solicitado_por is not null then
    new.solicitante_email := null;
  end if;
  return new;
end $$;
revoke execute on function reservas_sem_email() from public, anon, authenticated;
drop trigger if exists zz_reservas_sem_email on reservas;
create trigger zz_reservas_sem_email before insert or update on reservas
  for each row execute function reservas_sem_email();
update reservas set solicitante_email = null where solicitante_email is not null and solicitado_por is not null;

-- Politica restritiva: soma uma exigencia as que ja existem, entao rodar de novo um arquivo
-- antigo nao reabre a exclusao.
-- 3. Advertencia e multa se cancelam com motivo. So o superadmin apaga.
drop policy if exists advertencias_so_superadmin_apaga on advertencias;
create policy advertencias_so_superadmin_apaga on advertencias as restrictive for delete to authenticated
  using (meu_papel() = 'superadmin');

-- 4. A portaria registra e da baixa na encomenda, mas nao apaga.
drop policy if exists encomendas_so_gestao_apaga on encomendas;
create policy encomendas_so_gestao_apaga on encomendas as restrictive for delete to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico','superadmin'));

notify pgrst, 'reload schema';

-- leitura_direta deve dar 0; exclusoes_fechadas, 2; reservas_com_email, 0.
select 'ENTROU TUDO' as resultado,
       (select count(*) from pg_policies where schemaname = 'public' and tablename = 'moradores'
         and policyname in ('moradores_portaria_ler','moradores_juridico_ler','moradores_administradora_ler')) as leitura_direta,
       (select count(*) from pg_policies where schemaname = 'public' and permissive = 'RESTRICTIVE' and cmd = 'DELETE'
         and policyname in ('advertencias_so_superadmin_apaga','encomendas_so_gestao_apaga')) as exclusoes_fechadas,
       (select count(*) from reservas where solicitante_email is not null and solicitado_por is not null) as reservas_com_email;
