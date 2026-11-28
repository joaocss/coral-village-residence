-- Coral Village Residence: correcoes de seguranca (lote 3).
-- Rode DEPOIS de todas as migracoes anteriores, inclusive seguranca-acesso.sql.
-- Idempotente: pode ser reexecutado.
--
-- O painel grava direto no Supabase com a sessao do usuario, entao o que o
-- morador pode gravar tem de ser travado no banco. A RLS diz QUAIS linhas;
-- os triggers abaixo dizem QUAIS valores. Gestao e service_role (Worker) passam
-- direto: a regra so vale para a sessao 'authenticated' sem papel de gestao.

-- Verdadeiro quando quem grava e um usuario logado sem papel de gestao na tabela.
create or replace function sessao_sem_gestao(papeis_gestao text[])
returns boolean language sql stable set search_path = public as $$
  select current_user = 'authenticated'
     and coalesce(meu_papel(), '') <> all (papeis_gestao || array['superadmin']);
$$;

-- Compara duas versoes da linha ignorando as colunas que podem mudar.
create or replace function mudou_alem_de(novo jsonb, antigo jsonb, livres text[])
returns boolean language sql immutable as $$
  select (novo - livres) is distinct from (antigo - livres);
$$;

-- RESERVAS: o morador so solicita (status, valor e autor vem do banco), respeita
-- o criterio da area e depois so pode cancelar.
create or replace function reservas_regras_morador()
returns trigger language plpgsql set search_path = public as $$
declare
  area record;
begin
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    select valor_reserva, criterio_reserva, intervalo_dias into area
      from areas_comuns where id = new.area_id;
    if not found then
      raise exception 'Área comum não encontrada.';
    end if;
    if new.data < current_date then
      raise exception 'A data da reserva já passou.';
    end if;
    new.status := 'solicitada';
    new.valor := nullif(area.valor_reserva, 0);
    new.solicitado_por := auth.uid();
    new.motivo_resposta := null;

    if area.criterio_reserva = 'uma_bloqueia' and exists (
         select 1 from reservas r
         where r.area_id = new.area_id and r.unidade_id = new.unidade_id
           and r.status in ('solicitada','confirmada') and r.data >= current_date) then
      raise exception 'Esta área permite só uma reserva por vez. Você já tem uma reserva ativa aqui.';
    end if;
    if area.criterio_reserva = 'intervalo' and area.intervalo_dias is not null and exists (
         select 1 from reservas r
         where r.area_id = new.area_id and r.unidade_id = new.unidade_id
           and r.status in ('solicitada','confirmada')
           and abs(r.data - new.data) < area.intervalo_dias) then
      raise exception 'Você precisa aguardar % dias entre reservas desta área.', area.intervalo_dias;
    end if;
    return new;
  end if;

  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status'])
     or (new.status is distinct from old.status and new.status <> 'cancelada') then
    raise exception 'O morador só pode cancelar a reserva.';
  end if;
  return new;
end $$;

drop trigger if exists reservas_regras_morador on reservas;
create trigger reservas_regras_morador before insert or update on reservas
  for each row execute function reservas_regras_morador();

-- CHAMADOS: o morador abre (status e resposta vem do banco) e depois so cancela.
-- Categoria, prioridade e triagem_ia continuam vindo do cliente, porque a triagem
-- por IA roda antes do insert.
create or replace function chamados_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if not sessao_sem_gestao(array['supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.status := 'aberto';
    new.resposta := null;
    new.aberto_por := auth.uid();
    return new;
  end if;

  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status','atualizado_em'])
     or (new.status is distinct from old.status and new.status <> 'cancelado') then
    raise exception 'O morador só pode cancelar o chamado.';
  end if;
  return new;
end $$;

drop trigger if exists chamados_regras_morador on chamados;
create trigger chamados_regras_morador before insert or update on chamados
  for each row execute function chamados_regras_morador();

-- VISITANTES: o morador autoriza e depois so cancela. Marcar como utilizado e
-- mudar a validade fica com a portaria.
create or replace function visitantes_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.status := 'autorizado';
    new.criado_por := auth.uid();
    return new;
  end if;

  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status'])
     or (new.status is distinct from old.status and new.status <> 'cancelado') then
    raise exception 'O morador só pode cancelar a autorização.';
  end if;
  return new;
end $$;

drop trigger if exists visitantes_regras_morador on visitantes;
create trigger visitantes_regras_morador before insert or update on visitantes
  for each row execute function visitantes_regras_morador();

-- FAMILIA: o morador gere a familia da unidade, mas nao mexe no cadastro de quem
-- ja tem login (so no proprio) e nunca vincula ou troca o user_id de ninguem.
create or replace function moradores_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if not (current_user = 'authenticated' and meu_papel() = 'morador') then
    return coalesce(new, old);
  end if;

  if tg_op = 'INSERT' then
    if new.user_id is not null then
      raise exception 'O vínculo com login é feito pela gestão.';
    end if;
    return new;
  end if;

  if old.user_id is not null and old.user_id <> auth.uid() then
    raise exception 'Este cadastro tem login próprio; só a pessoa ou a gestão pode alterá-lo.';
  end if;
  if tg_op = 'UPDATE' and new.user_id is distinct from old.user_id then
    raise exception 'O vínculo com login é feito pela gestão.';
  end if;
  return coalesce(new, old);
end $$;

drop trigger if exists moradores_regras_morador on moradores;
create trigger moradores_regras_morador before insert or update or delete on moradores
  for each row execute function moradores_regras_morador();

-- ENQUETES: voto so em enquete aberta e com opcao da propria enquete.
drop policy if exists votos_inserir on enquete_votos;
create policy votos_inserir on enquete_votos for insert to authenticated
  with check (
    meu_papel() = 'morador' and usuario_id = auth.uid()
    and exists (
      select 1 from enquete_opcoes o join enquetes e on e.id = o.enquete_id
      where o.id = enquete_votos.opcao_id and o.enquete_id = enquete_votos.enquete_id
        and not e.encerrada)
  );

-- AUDITORIA: so insercao, e o autor vem da sessao (antes, qualquer um gravava
-- papel 'sindico' ou nome falso). Ninguem altera nem apaga, nem o superadmin.
create or replace function auditoria_preencher_autor()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    new.ator_id := auth.uid();
    select p.papel, coalesce(p.nome, new.ator_nome) into new.papel, new.ator_nome
      from perfis p where p.id = auth.uid();
  end if;
  new.criado_em := now();
  return new;
end $$;

drop trigger if exists auditoria_preencher_autor on auditoria;
create trigger auditoria_preencher_autor before insert on auditoria
  for each row execute function auditoria_preencher_autor();

drop policy if exists zz_superadmin_tudo on auditoria;
drop policy if exists auditoria_superadmin_ler on auditoria;
create policy auditoria_superadmin_ler on auditoria for select to authenticated
  using (meu_papel() = 'superadmin');
revoke update, delete, truncate on auditoria from anon, authenticated;

-- CONSENTIMENTOS: a prova nao se apaga nem se reescreve. A gestao registra; a
-- revogacao (pela gestao ou pelo proprio titular, art. 18 da LGPD) so pode
-- marcar concedido = false, revogado_em e observacao.
drop policy if exists consent_gestao_tudo on consentimentos;
drop policy if exists consent_gestao_ler on consentimentos;
create policy consent_gestao_ler on consentimentos for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'));
drop policy if exists consent_gestao_inserir on consentimentos;
create policy consent_gestao_inserir on consentimentos for insert to authenticated
  with check (meu_papel() in ('supervisor','sindico','subsindico') and registrado_por = auth.uid());
drop policy if exists consent_revogar on consentimentos;
create policy consent_revogar on consentimentos for update to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico') or exists (
    select 1 from moradores m where m.id = consentimentos.morador_id and m.user_id = auth.uid()))
  with check (meu_papel() in ('supervisor','sindico','subsindico') or exists (
    select 1 from moradores m where m.id = consentimentos.morador_id and m.user_id = auth.uid()));

create or replace function consentimentos_so_revogar()
returns trigger language plpgsql set search_path = public as $$
begin
  if current_user <> 'authenticated' then
    return new;
  end if;
  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['concedido','revogado_em','observacao'])
     or (new.concedido and not old.concedido) then
    raise exception 'O consentimento registrado só pode ser revogado.';
  end if;
  if not new.concedido and old.concedido then
    new.revogado_em := coalesce(new.revogado_em, now());
  end if;
  return new;
end $$;

drop trigger if exists consentimentos_so_revogar on consentimentos;
create trigger consentimentos_so_revogar before update on consentimentos
  for each row execute function consentimentos_so_revogar();

drop policy if exists zz_superadmin_tudo on consentimentos;
drop policy if exists consent_superadmin_ler on consentimentos;
create policy consent_superadmin_ler on consentimentos for select to authenticated
  using (meu_papel() = 'superadmin');
revoke delete, truncate on consentimentos from anon, authenticated;

-- RPCs de busca e publicacao da IA: so o Worker (service_role) chama. Com
-- execute liberado, a chave publishable podia pedir niveis=['contrato'] direto.
do $$
declare
  f record;
begin
  for f in
    select p.oid::regprocedure as assinatura
    from pg_proc p join pg_namespace n on n.oid = p.pronamespace
    where n.nspname = 'public'
      and p.proname in ('buscar_documentos','ia_buscar_trechos','ia_publicar_versao',
                        'ia_limpar_versoes_antigas','buscar_manutencao_docs')
  loop
    execute format('revoke execute on function %s from public, anon, authenticated', f.assinatura);
    execute format('grant execute on function %s to service_role', f.assinatura);
  end loop;
end $$;
