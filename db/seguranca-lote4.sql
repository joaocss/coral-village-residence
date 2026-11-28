-- Coral Village Residence: correcoes de seguranca (lote 4), da revisao de 28/11/2026.
-- Rode DEPOIS de seguranca-lote3.sql e seguranca-mfa.sql. Idempotente.

-- 1. Leituras que aceitavam qualquer token passam a exigir perfil ativo (e 2FA,
--    via perfil_ativo). Antes, conta criada direto no Auth, morador desativado ou
--    sindico em sessao aal1 liam comunicados, mural, achados, enquetes e areas.
drop policy if exists comunicados_ler on comunicados;
create policy comunicados_ler on comunicados for select to authenticated using (
  meu_papel() in ('administradora','sindico','subsindico')
  or (perfil_ativo() and (
        alcance = 'todos'
        or (alcance = 'selecionados' and exists (
              select 1 from comunicado_alvos a
              where a.comunicado_id = comunicados.id and a.unidade_id = minha_unidade()))))
);

-- O alvo de um comunicado so interessa a gestao e a propria unidade.
drop policy if exists comunicado_alvos_ler on comunicado_alvos;
create policy comunicado_alvos_ler on comunicado_alvos for select to authenticated using (
  meu_papel() in ('administradora','sindico','subsindico') or unidade_id = minha_unidade()
);

drop policy if exists mural_ler on mural_posts;
create policy mural_ler on mural_posts for select to authenticated using (perfil_ativo());

drop policy if exists objetos_ler on objetos_perdidos;
create policy objetos_ler on objetos_perdidos for select to authenticated using (perfil_ativo());

drop policy if exists enquetes_ler on enquetes;
create policy enquetes_ler on enquetes for select to authenticated using (perfil_ativo());

drop policy if exists opcoes_ler on enquete_opcoes;
create policy opcoes_ler on enquete_opcoes for select to authenticated using (perfil_ativo());

drop policy if exists areas_ler on areas_comuns;
create policy areas_ler on areas_comuns for select to authenticated using (perfil_ativo());

-- 2. Fotos de achados e perdidos: o link publico de cada foto continua valendo
--    (o painel usa), mas listar o bucket inteiro so com perfil ativo. Antes,
--    qualquer visitante anonimo listava e baixava as fotos (documentos, carteiras).
drop policy if exists storage_comunidade_ler on storage.objects;
create policy storage_comunidade_ler on storage.objects for select to authenticated
  using (bucket_id = 'comunidade' and perfil_ativo());

-- 3. A prova de consentimento nao some quando o morador e apagado.
do $$
declare
  nome text;
begin
  select c.conname into nome
  from pg_constraint c
  where c.conrelid = 'public.consentimentos'::regclass and c.contype = 'f'
    and c.confrelid = 'public.moradores'::regclass;
  if nome is not null then
    execute format('alter table consentimentos drop constraint %I', nome);
  end if;
  alter table consentimentos add constraint consentimentos_morador_id_fkey
    foreign key (morador_id) references moradores(id) on delete set null;
end $$;

-- 4. Reserva do morador: area ativa, dentro da antecedencia maxima, e o e-mail e
--    o nome do solicitante vem do login (o e-mail oficial de resposta usa esses campos).
create or replace function reservas_regras_morador()
returns trigger language plpgsql set search_path = public as $$
declare
  area record;
begin
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    select valor_reserva, criterio_reserva, intervalo_dias, ativo, antecedencia_max_dias into area
      from areas_comuns where id = new.area_id;
    if not found or not area.ativo then
      raise exception 'Área comum não encontrada ou indisponível.';
    end if;
    if new.data < current_date then
      raise exception 'A data da reserva já passou.';
    end if;
    if area.antecedencia_max_dias is not null and new.data > current_date + area.antecedencia_max_dias then
      raise exception 'Esta área aceita reserva com até % dias de antecedência.', area.antecedencia_max_dias;
    end if;
    new.status := 'solicitada';
    new.valor := nullif(area.valor_reserva, 0);
    new.solicitado_por := auth.uid();
    new.motivo_resposta := null;
    new.solicitante_email := nullif(auth.jwt() ->> 'email', '');
    new.solicitante_nome := coalesce((select p.nome from perfis p where p.id = auth.uid()), new.solicitante_nome);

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

-- 5. Autorizacao de visitante do morador vale no maximo 90 dias.
create or replace function visitantes_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.status := 'autorizado';
    new.criado_por := auth.uid();
    if new.validade_fim is not null and new.validade_fim > current_date + 90 then
      raise exception 'A autorização de visitante vale no máximo 90 dias.';
    end if;
    return new;
  end if;

  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status'])
     or (new.status is distinct from old.status and new.status <> 'cancelado') then
    raise exception 'O morador só pode cancelar a autorização.';
  end if;
  return new;
end $$;

-- 6. Familia: o morador nao mexe na biometria de ninguem (integracao com o
--    reconhecimento facial e da gestao).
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
    if new.biometria_id is not null then
      raise exception 'A biometria é cadastrada pela gestão.';
    end if;
    return new;
  end if;

  if old.user_id is not null and old.user_id <> auth.uid() then
    raise exception 'Este cadastro tem login próprio; só a pessoa ou a gestão pode alterá-lo.';
  end if;
  if tg_op = 'UPDATE' and new.user_id is distinct from old.user_id then
    raise exception 'O vínculo com login é feito pela gestão.';
  end if;
  if tg_op = 'UPDATE' and new.biometria_id is distinct from old.biometria_id then
    raise exception 'A biometria é cadastrada pela gestão.';
  end if;
  return coalesce(new, old);
end $$;
