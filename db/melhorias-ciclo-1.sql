-- Coral Village Residence — Melhorias do ciclo 1 (reservas, multas, portaria, auditoria).
-- Rode DEPOIS de db/eventos-convidados.sql. Pode rodar mais de uma vez.
--
-- Nao apaga nem altera registro existente: so preenche as colunas novas. Reserva que ja
-- estava confirmada continua como esta, mesmo que repita a data de outra.

-- Confere tudo de que depende antes de mexer em qualquer coisa.
do $$
declare
  falta record;
begin
  for falta in
    select * from (values
      ('tabela',  'moradores',                 '', 'db/cadastro.sql'),
      ('tabela',  'advertencias',              '', 'db/advertencias.sql'),
      ('tabela',  'advertencia_provas',        '', 'db/advertencias.sql'),
      ('tabela',  'cobrancas',                 '', 'db/cobrancas.sql'),
      ('tabela',  'encomendas',                '', 'db/portaria.sql'),
      ('tabela',  'ocorrencia_anexos',         '', 'db/ocorrencias.sql'),
      ('tabela',  'enquete_votos',             '', 'db/comunidade.sql'),
      ('tabela',  'documento_portal_alvos',    '', 'db/documentos-portal.sql'),
      ('tabela',  'manutencao_config',         '', 'db/manutencao-preventiva.sql'),
      ('tabela',  'auditoria',                 '', 'db/auditoria.sql'),
      ('coluna',  'areas_comuns',  'criterio_reserva', 'db/areas-v2.sql'),
      ('coluna',  'reservas',      'solicitante_email', 'db/reservas-notificacao.sql'),
      ('funcao',  'perfil_ativo()',            '', 'db/seguranca-acesso.sql'),
      ('funcao',  'sessao_sem_gestao(text[])', '', 'db/seguranca-lote3.sql'),
      ('funcao',  'mudou_alem_de(jsonb, jsonb, text[])', '', 'db/seguranca-lote3.sql'),
      ('funcao',  'auditoria_preencher_autor()', '', 'db/seguranca-lote3.sql'),
      ('tabela',  'visitantes_recorrentes',    '', 'db/visitas-recorrentes.sql'),
      ('tabela',  'convidados',                '', 'db/eventos-convidados.sql'),
      ('coluna',  'visitantes',    'varias_entradas', 'db/eventos-convidados.sql'),
      ('funcao',  'evento_auditar(text, bigint, text)', '', 'db/eventos-convidados.sql'),
      ('funcao',  'evento_na_portaria(bigint)', '', 'db/eventos-convidados.sql')
    ) t(especie, nome, coluna, arquivo)
  loop
    if (falta.especie = 'funcao' and to_regprocedure('public.' || falta.nome) is null)
       or (falta.especie <> 'funcao' and to_regclass('public.' || falta.nome) is null)
       or (falta.especie = 'coluna' and not exists (
             select 1 from information_schema.columns where table_schema = 'public'
                and table_name = falta.nome and column_name = falta.coluna)) then
      raise exception 'Rode antes % (não achei %). Nada foi alterado.',
        falta.arquivo, falta.nome || case when falta.coluna <> '' then '.' || falta.coluna else '' end;
    end if;
  end loop;
end $$;

-- 1. Manutencao: as politicas consultam manutencao_config, que so a sindicancia lia. Para
-- engenheiro, conselho e supervisor a consulta vinha vazia e a tela aparecia sem itens.
drop policy if exists manut_cfg_ler on manutencao_config;
create policy manut_cfg_ler on manutencao_config for select to authenticated
  using (meu_papel() = any (papeis_gestao));

-- 2. Reservas: duas unidades nao ficam confirmadas na mesma area e data (Regimento, art. 131).
--   'dia'     -> um evento por dia
--   'horario' -> recusa horario sobreposto; reserva sem hora conta como o dia inteiro
--   'livre'   -> uso compartilhado, nunca conflita
-- Os valores entram so na criacao da coluna: rodar de novo nao desfaz o ajuste da gestao.
do $$ begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public'
                  and table_name = 'areas_comuns' and column_name = 'conflito') then
    alter table areas_comuns add column conflito text not null default 'horario'
      constraint areas_comuns_conflito_check check (conflito in ('dia','horario','livre'));
    update areas_comuns set conflito = case
        when nome ~* 'churrasq|confraria|gourmet|sal[aã]o de festa' then 'dia'
        when nome ~* 'piscina' then 'livre'
        else 'horario' end;
  end if;
end $$;

-- O Worker grava aqui cada situacao ja avisada, para a repeticao nao reenviar o e-mail.
alter table reservas add column if not exists avisos_enviados text[] not null default '{}';

-- Mesma funcao de seguranca-lote4.sql, com a data de Aracaju (current_date e UTC: depois
-- das 21h ja seria o dia seguinte) e sem deixar o morador gravar os avisos enviados.
create or replace function reservas_regras_morador()
returns trigger language plpgsql set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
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
    if new.data < hoje then
      raise exception 'A data da reserva já passou.';
    end if;
    if area.antecedencia_max_dias is not null and new.data > hoje + area.antecedencia_max_dias then
      raise exception 'Esta área aceita reserva com até % dias de antecedência.', area.antecedencia_max_dias;
    end if;
    new.status := 'solicitada';
    new.valor := nullif(area.valor_reserva, 0);
    new.solicitado_por := auth.uid();
    new.motivo_resposta := null;
    new.avisos_enviados := '{}';
    new.solicitante_email := nullif(auth.jwt() ->> 'email', '');
    new.solicitante_nome := coalesce((select p.nome from perfis p where p.id = auth.uid()), new.solicitante_nome);

    if area.criterio_reserva = 'uma_bloqueia' and exists (
         select 1 from reservas r
         where r.area_id = new.area_id and r.unidade_id = new.unidade_id
           and r.status in ('solicitada','confirmada') and r.data >= hoje) then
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

-- Horario ocupado pela reserva. Sem inicio, o dia inteiro; sem fim, ate a meia-noite; fim
-- antes do inicio passa para o dia seguinte.
create or replace function reserva_periodo(p_data date, p_inicio time, p_fim time)
returns tsrange language sql immutable set search_path = public as $$
  select case
    when p_inicio is null or p_fim is null
      then tsrange(p_data + coalesce(p_inicio, '00:00'::time), (p_data + 1)::timestamp)
    else tsrange(p_data + p_inicio, p_data + p_fim + case when p_fim <= p_inicio then interval '1 day' else interval '0' end)
  end;
$$;

-- Vale para todos, inclusive a gestao. O nome do gatilho importa: roda DEPOIS de
-- reservas_regras_morador (ordem alfabetica), que devolve o pedido do morador a 'solicitada'.
create or replace function reservas_sem_conflito()
returns trigger language plpgsql set search_path = public as $$
declare
  regra text;
begin
  if new.status <> 'confirmada' then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    if old.status = 'confirmada'
       and (new.area_id, new.data, new.hora_inicio, new.hora_fim)
           is not distinct from (old.area_id, old.data, old.hora_inicio, old.hora_fim) then
      return new;
    end if;
  end if;
  select conflito into regra from areas_comuns where id = new.area_id;
  if regra = 'livre' then
    return new;
  end if;
  -- Uma confirmacao por vez na area: sem isso, duas ao mesmo tempo nao se enxergam.
  perform pg_advisory_xact_lock(hashtext('reservas'), new.area_id::int);
  if exists (
       select 1 from reservas r
        where r.area_id = new.area_id and r.status = 'confirmada' and r.id <> new.id
          and case when regra = 'dia' then r.data = new.data
              else r.data between new.data - 1 and new.data + 1
                   and reserva_periodo(r.data, r.hora_inicio, r.hora_fim)
                       && reserva_periodo(new.data, new.hora_inicio, new.hora_fim) end) then
    raise exception 'Já existe reserva confirmada para esta área nesta data ou horário.';
  end if;
  return new;
end $$;

drop trigger if exists reservas_sem_conflito on reservas;
create trigger reservas_sem_conflito before insert or update on reservas
  for each row execute function reservas_sem_conflito();

-- O morador so le as proprias reservas; aqui ve as datas ocupadas, sem saber de quem.
create or replace function reservas_ocupadas(p_area bigint, p_de date, p_ate date)
returns table (data date, hora_inicio time, hora_fim time)
language sql stable security definer set search_path = public as $$
  select r.data, r.hora_inicio, r.hora_fim
    from reservas r
   where perfil_ativo()
     and r.area_id = p_area and r.status = 'confirmada'
     and r.data between p_de and p_ate
   order by r.data, r.hora_inicio nulls first
   limit 500;
$$;
revoke execute on function reservas_ocupadas(bigint, date, date) from public, anon;
grant execute on function reservas_ocupadas(bigint, date, date) to authenticated;

-- 3. Advertencia registrada a noite saia com a data do dia seguinte (current_date e UTC).
alter table advertencias alter column data_ocorrencia
  set default (now() at time zone 'America/Maceio')::date;

-- 4. Advertencias, multas e provas: so sindico e subsindico (Regimento, art. 270). Juridico
-- e superadmin continuam com as politicas proprias que ja tinham.
drop policy if exists advertencias_gestor on advertencias;
create policy advertencias_gestor on advertencias for all to authenticated
  using (meu_papel() in ('sindico','subsindico'))
  with check (meu_papel() in ('sindico','subsindico'));
drop policy if exists provas_gestor on advertencia_provas;
create policy provas_gestor on advertencia_provas for all to authenticated
  using (meu_papel() in ('sindico','subsindico'))
  with check (meu_papel() in ('sindico','subsindico'));

drop policy if exists storage_gestor_coral on storage.objects;
create policy storage_gestor_coral on storage.objects for all to authenticated
  using (bucket_id = 'docs-morador' and meu_papel() in ('supervisor','sindico','subsindico'))
  with check (bucket_id = 'docs-morador' and meu_papel() in ('supervisor','sindico','subsindico'));
drop policy if exists storage_provas_gestor on storage.objects;
create policy storage_provas_gestor on storage.objects for all to authenticated
  using (bucket_id = 'provas' and meu_papel() in ('sindico','subsindico'))
  with check (bucket_id = 'provas' and meu_papel() in ('sindico','subsindico'));

-- 5. Ocorrencias: o supervisor registra no livro e le (Regimento, arts. 32 a 34). Mudar a
-- situacao e excluir continuam com a sindicancia. A portaria segue vendo so as que registrou.
drop policy if exists ocorrencias_ler on ocorrencias;
create policy ocorrencias_ler on ocorrencias for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico')
         or (meu_papel() = 'portaria' and registrado_por = auth.uid()));
drop policy if exists ocorrencias_inserir on ocorrencias;
create policy ocorrencias_inserir on ocorrencias for insert to authenticated
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

drop policy if exists ocorrencia_anexos_ler on ocorrencia_anexos;
create policy ocorrencia_anexos_ler on ocorrencia_anexos for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico')
         or (meu_papel() = 'portaria' and exists (
               select 1 from ocorrencias o
                where o.id = ocorrencia_anexos.ocorrencia_id and o.registrado_por = auth.uid())));
drop policy if exists ocorrencia_anexos_inserir on ocorrencia_anexos;
create policy ocorrencia_anexos_inserir on ocorrencia_anexos for insert to authenticated
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- O supervisor tem politica propria porque storage_ocorrencias_gravar tambem deixa excluir.
drop policy if exists storage_ocorrencias_supervisor_ler on storage.objects;
create policy storage_ocorrencias_supervisor_ler on storage.objects for select to authenticated
  using (bucket_id = 'ocorrencias' and meu_papel() = 'supervisor');
drop policy if exists storage_ocorrencias_supervisor_enviar on storage.objects;
create policy storage_ocorrencias_supervisor_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'ocorrencias' and meu_papel() = 'supervisor');

-- 6. Autorizacoes de visita: a portaria da baixa e cancela, mas nao troca o nome nem reabre
-- o que outra pessoa autorizou. Excluir fica com a sindicancia (superadmin como antes).
-- Ler e criar ja tem politica propria (visitantes_portaria_ler e visitantes_morador_criar).
drop policy if exists visitantes_gestao on visitantes;
drop policy if exists visitantes_gestao_alterar on visitantes;
create policy visitantes_gestao_alterar on visitantes for update to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));
drop policy if exists visitantes_gestao_excluir on visitantes;
create policy visitantes_gestao_excluir on visitantes for delete to authenticated
  using (meu_papel() in ('sindico','subsindico'));

-- Mesma funcao de eventos-convidados.sql; so acrescenta a regra da portaria.
create or replace function visitantes_regras_morador()
returns trigger language plpgsql set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
begin
  -- Autor e data de criacao vem do banco para qualquer login: deles dependem o nome de quem
  -- liberou, o prazo e a retencao.
  if current_user = 'authenticated' then
    if tg_op = 'INSERT' then
      new.criado_em := now();
      new.criado_por := auth.uid();
      new.criado_por_nome := (select nome from perfis where id = auth.uid());
    else
      new.criado_em := old.criado_em;
      new.criado_por := old.criado_por;
      new.criado_por_nome := old.criado_por_nome;
      if meu_papel() in ('portaria','supervisor') and old.criado_por is distinct from auth.uid()
         and (mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status'])
              or (new.status is distinct from old.status and old.status <> 'autorizado')) then
        raise exception 'Esta autorização é de outra pessoa: a portaria só registra a entrada ou cancela. Peça uma nova ao morador.';
      end if;
    end if;
  end if;
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.status := 'autorizado';
    new.nome := btrim(regexp_replace(new.nome, '\s+', ' ', 'g'));
    if char_length(new.nome) not between 2 and 120 then
      raise exception 'Informe o nome do visitante.';
    end if;
    new.validade_fim := coalesce(new.validade_fim, least(greatest(coalesce(new.validade_inicio, hoje), hoje) + 30, hoje + 90));
    if new.validade_fim > hoje + 90 then
      raise exception 'A autorização de visitante vale no máximo 90 dias.';
    end if;
    if new.validade_fim < hoje or new.validade_fim < new.validade_inicio then
      raise exception 'Confira as datas: a autorização termina antes de começar ou já venceu.';
    end if;
    return new;
  end if;

  if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['status'])
     or (new.status is distinct from old.status and new.status <> 'cancelado') then
    raise exception 'O morador só pode cancelar a autorização.';
  end if;
  return new;
end $$;

-- 7. Login desativado, excluido ou trocado de unidade leva junto o que ele tinha liberado na
-- unidade. So conta o que e da unidade dele: o que a portaria criou a pedido de um morador
-- continua valendo quando o porteiro sai. Ativar, trocar papel ou nome nao cancela nada.
create or replace function perfis_encerrar_liberacoes()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  motivo text;
  n_autorizacoes int;
  n_eventos int;
begin
  if tg_op = 'DELETE' then
    motivo := 'Login excluído';
  elsif old.ativo and not new.ativo then
    motivo := 'Login desativado';
  elsif new.unidade_id is distinct from old.unidade_id then
    motivo := 'Login mudou de unidade';
  end if;
  if motivo is null or old.unidade_id is null then
    return null;
  end if;

  update visitantes set status = 'cancelado'
   where criado_por = old.id and unidade_id = old.unidade_id and status = 'autorizado';
  get diagnostics n_autorizacoes = row_count;
  -- Festa com convidado la dentro segue ate o fim, como em evento_cancelar.
  update eventos e set cancelado_em = now()
   where e.criado_por = old.id and e.unidade_id = old.unidade_id
     and e.cancelado_em is null and e.encerrado_em is null and e.fim > now()
     and not exists (select 1 from convidados c where c.evento_id = e.id and c.chegou_em is not null);
  get diagnostics n_eventos = row_count;

  if n_autorizacoes + n_eventos > 0 then
    insert into auditoria (acao, entidade, descricao, ator_nome)
    values ('cancelar', 'login', motivo || ', '
      || coalesce((select identificador from unidades where id = old.unidade_id), 'unidade')
      || ': autorizações de visita canceladas: ' || n_autorizacoes || ', festas canceladas: ' || n_eventos,
      'rotina do portal');
  end if;
  return null;
end $$;

drop trigger if exists perfis_encerrar_liberacoes on perfis;
create trigger perfis_encerrar_liberacoes after update or delete on perfis
  for each row execute function perfis_encerrar_liberacoes();

-- Antes da exclusao, porque a chave estrangeira esvazia autorizado_por_morador_id.
create or replace function moradores_encerrar_recorrentes()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  n int;
begin
  if tg_op = 'UPDATE' then
    if new.unidade_id is not distinct from old.unidade_id then
      return new;
    end if;
  end if;

  update visitantes_recorrentes
     set encerrado_em = now(), encerrado_por = auth.uid(),
         encerrado_por_nome = coalesce((select nome from perfis where id = auth.uid()), 'rotina do portal')
   where autorizado_por_morador_id = old.id and encerrado_em is null;
  get diagnostics n = row_count;
  if n > 0 then
    insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
    values ('cancelar', 'morador', old.id, 'Morador nº ' || old.id
      || case when tg_op = 'DELETE' then ' saiu do cadastro, ' else ' mudou de unidade, ' end
      || coalesce((select identificador from unidades where id = old.unidade_id), 'unidade')
      || ': recorrentes encerrados: ' || n, 'rotina do portal');
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end $$;

drop trigger if exists moradores_encerrar_recorrentes on moradores;
create trigger moradores_encerrar_recorrentes before delete or update of unidade_id on moradores
  for each row execute function moradores_encerrar_recorrentes();

-- 8. Convidado fora da lista e chegada desfeita deixam rastro, so com o numero.
-- Mesmas funcoes de eventos-convidados.sql, com a auditoria.
create or replace function convidado_chegada(p_id bigint, p_chegou boolean default true)
returns timestamptz language plpgsql security definer set search_path = public as $$
declare
  quando timestamptz;
  antes convidados;
begin
  perform evento_na_portaria((select evento_id from convidados where id = p_id));
  if p_chegou is null then
    raise exception 'Informe se o convidado chegou.';
  end if;
  if p_chegou then
    update convidados set chegou_em = now(), registrado_por = auth.uid(),
           registrado_por_nome = (select nome from perfis where id = auth.uid())
     where id = p_id and chegou_em is null;
  else
    select * into antes from convidados where id = p_id;
    if antes.chegou_em is not null or antes.liberado_por_nome is not null then
      perform evento_auditar('atualizar', antes.evento_id, 'Evento nº ' || antes.evento_id
        || ': chegada do convidado nº ' || p_id || ' desfeita'
        || case when antes.liberado_por_nome is not null then ' (fora da lista)' else '' end);
    end if;
    -- Quem foi incluido na hora sai da lista, para nao ocupar a vaga de outro.
    delete from convidados where id = p_id and liberado_por_nome is not null;
    update convidados set chegou_em = null, registrado_por = null, registrado_por_nome = null where id = p_id;
  end if;
  select chegou_em into quando from convidados where id = p_id;
  return quando;
end $$;

create or replace function convidado_extra(p_evento bigint, p_nome text, p_liberado_por text)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  ev eventos := evento_na_portaria(p_evento);
  existe convidados;
  novo bigint;
begin
  if char_length(evento_texto(p_nome)) not between 2 and 120 then
    raise exception 'Informe o nome do convidado.';
  end if;
  if char_length(evento_texto(p_liberado_por)) not between 2 and 120 then
    raise exception 'Informe quem liberou: fora da lista, só entra com a liberação do morador.';
  end if;
  select * into existe from convidados where evento_id = p_evento and nome_chave = evento_chave(p_nome);
  if found then
    raise exception '% já está na lista. Se for outra pessoa, acrescente o sobrenome.', existe.nome;
  end if;
  if (select count(*) from convidados where evento_id = p_evento) >= ev.limite then
    raise exception 'A lista chegou ao limite de % convidados para %.', ev.limite, ev.local_nome;
  end if;
  insert into convidados (evento_id, nome, nome_chave, liberado_por_nome, chegou_em, registrado_por, registrado_por_nome)
  values (p_evento, evento_texto(p_nome), evento_chave(p_nome), evento_texto(p_liberado_por), now(), auth.uid(),
          (select nome from perfis where id = auth.uid()))
  returning id into novo;
  perform evento_auditar('registrar', p_evento, 'Evento nº ' || p_evento || ': convidado nº ' || novo || ' entrou fora da lista');
  return novo;
end $$;

-- 9. Auditoria: so login ativo grava, e texto longo e cortado (recusar faria sumir registro
-- legitimo em silencio).
drop policy if exists auditoria_inserir on auditoria;
create policy auditoria_inserir on auditoria for insert to authenticated
  with check (ator_id = auth.uid() and perfil_ativo());

create or replace function auditoria_preencher_autor()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if auth.uid() is not null then
    new.ator_id := auth.uid();
    select p.papel, coalesce(p.nome, new.ator_nome) into new.papel, new.ator_nome
      from perfis p where p.id = auth.uid();
  end if;
  new.criado_em := now();
  new.acao := left(new.acao, 40);
  new.entidade := left(new.entidade, 40);
  new.descricao := left(new.descricao, 300);
  new.ator_nome := left(new.ator_nome, 120);
  -- Nestas tabelas o gatilho auditar_mudanca ja gravou: o registro que o painel manda logo
  -- depois, da mesma acao, seria uma linha repetida.
  if pg_trigger_depth() = 1 and new.ator_id is not null
     and new.entidade in ('advertencia','cobranca','encomenda') and exists (
       select 1 from auditoria a
        where a.ator_id = new.ator_id and a.acao = new.acao and a.entidade = new.entidade
          and a.entidade_id = new.entidade_id and a.criado_em > now() - interval '10 seconds') then
    return null;
  end if;
  return new;
end $$;

-- 10. Multa, prova, cobranca e encomenda: mudanca e exclusao ficam registradas mesmo quando
-- feitas fora da tela. A auditoria nao se apaga, entao entram so numeros, datas e situacao;
-- de nome e texto livre vai apenas qual campo mudou.
create or replace function auditoria_valor(campo text, valor text)
returns text language sql stable set search_path = public as $$
  select coalesce(case campo
    when 'valor' then 'R$ ' || translate(to_char(valor::numeric, 'FM99,999,990.00'), ',.', '.,')
    when 'vencimento' then to_char(valor::date, 'DD/MM/YYYY')
    when 'data_ocorrencia' then to_char(valor::date, 'DD/MM/YYYY')
    when 'unidade_id' then (select identificador from unidades where id = valor::bigint)
    when 'tipo' then replace(valor, 'advertencia', 'advertência')
    else valor end, 'vazio');
$$;

create or replace function auditar_mudanca()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  rotulos constant jsonb := '{"unidade_id":"unidade","morador_id":"morador","titulo":"título","descricao":"descrição",
    "data_ocorrencia":"data da ocorrência","status":"situação","vencimento":"vencimento","competencia":"competência",
    "linha_digitavel":"linha digitável","pix_copia_cola":"PIX","pago_em":"data do pagamento","id_externo":"número no banco",
    "retirada_em":"hora da retirada","retirado_por":"quem retirou","recebida_em":"hora da chegada","recebido_por":"quem recebeu",
    "destinatario":"destinatário","codigo_rastreio":"código de rastreio","foto_caminho":"foto","caminho":"arquivo",
    "registrado_por":"quem registrou","criado_por":"quem criou","criado_em":"data do registro",
    "advertencia_id":"número da advertência"}';
  -- Os unicos campos que aparecem com o antes e o depois.
  com_valor text[] := array['valor','status','unidade_id','vencimento','data_ocorrencia'];
  antes jsonb := to_jsonb(old);
  depois jsonb;
  multa advertencias;
  entidade_nome text;
  entidade_num bigint := old.id;
  unidade bigint;
  rotulo text;
  valores text;
  outros text;
  acao_nome text := 'atualizar';
begin
  if tg_table_name = 'advertencia_provas' then
    select * into multa from advertencias where id = old.advertencia_id;
    -- A multa foi excluida e levou a prova junto: a linha da multa basta.
    if not found then
      return null;
    end if;
    entidade_nome := 'advertencia';
    entidade_num := old.advertencia_id;
    unidade := multa.unidade_id;
    rotulo := 'Prova nº ' || old.id || ' da ' || case multa.tipo when 'multa' then 'multa' else 'advertência' end
      || ' nº ' || old.advertencia_id;
  else
    unidade := (antes ->> 'unidade_id')::bigint;
    entidade_nome := case tg_table_name when 'advertencias' then 'advertencia'
                       when 'cobrancas' then 'cobranca' else 'encomenda' end;
    rotulo := case when entidade_nome = 'cobranca' then 'Cobrança'
                   when entidade_nome = 'encomenda' then 'Encomenda'
                   when antes ->> 'tipo' = 'multa' then 'Multa' else 'Advertência' end || ' nº ' || old.id;
    if entidade_nome = 'advertencia' then
      com_valor := com_valor || 'tipo'::text;
    end if;
  end if;
  rotulo := rotulo || ', ' || coalesce((select identificador from unidades where id = unidade), 'sem unidade');

  if tg_op = 'DELETE' then
    select string_agg(coalesce(rotulos ->> k, k) || ' ' || auditoria_valor(k, antes ->> k), ', ' order by k desc)
      into valores from unnest(array['valor','status']) k where antes ->> k is not null;
    insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
    values ('excluir', entidade_nome, entidade_num,
            rotulo || ', excluída' || coalesce(': ' || valores, ''), 'fora do painel');
    return null;
  end if;

  depois := to_jsonb(new);
  -- Morador ou unidade excluidos so esvaziam a referencia: nao e acao sobre este registro.
  if depois ->> 'morador_id' is null
     and not exists (select 1 from moradores where id = (antes ->> 'morador_id')::bigint) then
    antes := antes || '{"morador_id":null}';
  end if;
  if depois ->> 'unidade_id' is null
     and not exists (select 1 from unidades where id = (antes ->> 'unidade_id')::bigint) then
    antes := antes || '{"unidade_id":null}';
  end if;
  -- notificado_em e o Worker marcando que o e-mail saiu.
  select string_agg(coalesce(rotulos ->> k, k) || ' de ' || auditoria_valor(k, antes ->> k)
                      || ' para ' || auditoria_valor(k, depois ->> k), '; ' order by k desc) filter (where k = any (com_valor)),
         string_agg(coalesce(rotulos ->> k, k), ', ' order by k) filter (where k <> all (com_valor))
    into valores, outros
    from jsonb_object_keys(depois) k
   where depois -> k is distinct from antes -> k and k <> 'notificado_em';
  if valores is null and outros is null then
    return null;
  end if;

  if antes ->> 'status' is distinct from depois ->> 'status' then
    acao_nome := case when depois ->> 'status' in ('paga','retirada') then 'baixar'
                      when depois ->> 'status' = 'cancelada' then 'cancelar' else 'atualizar' end;
  end if;
  insert into auditoria (acao, entidade, entidade_id, descricao, ator_nome)
  values (acao_nome, entidade_nome, entidade_num,
          rotulo || ': ' || concat_ws('; ', valores, 'mudou ' || outros), 'fora do painel');
  return null;
end $$;

do $$
declare
  tabela text;
begin
  foreach tabela in array array['advertencias','advertencia_provas','cobrancas','encomendas'] loop
    execute format('drop trigger if exists auditar_mudanca on %I', tabela);
    execute format('create trigger auditar_mudanca after update or delete on %I for each row execute function auditar_mudanca()', tabela);
  end loop;
end $$;

-- 11. Enquete: com voto dado, a opcao nao muda de texto nem some. Excluir a enquete inteira
-- continua funcionando (aqui ela ja nao existe mais).
create or replace function enquete_opcoes_com_voto()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if tg_op = 'UPDATE' then
    if (new.texto, new.enquete_id) is not distinct from (old.texto, old.enquete_id) then
      return new;
    end if;
  elsif not exists (select 1 from enquetes where id = old.enquete_id) then
    return old;
  end if;
  if exists (select 1 from enquete_votos where opcao_id = old.id) then
    raise exception 'Esta opção já recebeu voto e não pode mudar. Encerre a enquete e abra outra.';
  end if;
  if tg_op = 'DELETE' then
    return old;
  end if;
  return new;
end $$;

drop trigger if exists enquete_opcoes_com_voto on enquete_opcoes;
create trigger enquete_opcoes_com_voto before update or delete on enquete_opcoes
  for each row execute function enquete_opcoes_com_voto();

-- 12. Documento dirigido: cada morador ve so o alvo da propria unidade.
drop policy if exists documento_portal_alvos_ler on documento_portal_alvos;
create policy documento_portal_alvos_ler on documento_portal_alvos for select to authenticated using (
  meu_papel() in ('administradora','supervisor','sindico','subsindico') or unidade_id = minha_unidade()
);

-- Funcoes de gatilho e auxiliares nao sao chamadas pela API.
revoke execute on function reservas_sem_conflito(), perfis_encerrar_liberacoes(), moradores_encerrar_recorrentes(),
  auditoria_valor(text, text), auditar_mudanca(), enquete_opcoes_com_voto() from public, anon, authenticated;
revoke execute on function reserva_periodo(date, time, time) from public, anon;
grant execute on function reserva_periodo(date, time, time) to authenticated, service_role;

-- A API do Supabase passa a enxergar as colunas e a funcao nova na hora.
notify pgrst, 'reload schema';

-- politicas_novas deve dar 10; gatilhos_novos, 8; supervisor_em_multas, 0.
select 'ENTROU TUDO' as resultado,
       (select string_agg(nome || ': ' || conflito, ', ' order by nome) from areas_comuns) as conflito_por_area,
       (select count(*) from (select 1 from reservas r join areas_comuns a on a.id = r.area_id
                               where r.status = 'confirmada' and a.conflito = 'dia'
                                 and r.data >= (now() at time zone 'America/Maceio')::date
                               group by r.area_id, r.data having count(*) > 1) d) as dias_ja_repetidos,
       (select count(*) from information_schema.columns where table_schema = 'public'
         and (table_name, column_name) in (('areas_comuns','conflito'), ('reservas','avisos_enviados'))) as colunas_novas,
       (select count(*) from pg_policies where policyname in ('manut_cfg_ler','storage_provas_gestor',
         'storage_ocorrencias_supervisor_ler','storage_ocorrencias_supervisor_enviar','visitantes_gestao_alterar','visitantes_gestao_excluir')
         or (policyname in ('ocorrencias_ler','ocorrencias_inserir','ocorrencia_anexos_ler','ocorrencia_anexos_inserir')
             and coalesce(qual, with_check) like '%supervisor%')) as politicas_novas,
       (select count(*) from pg_policies where coalesce(qual, with_check) like '%supervisor%'
         and (tablename in ('advertencias','advertencia_provas') or coalesce(qual, with_check) like '%provas%')) as supervisor_em_multas,
       (select count(*) from pg_trigger where not tgisinternal and tgname in ('reservas_sem_conflito','perfis_encerrar_liberacoes',
         'moradores_encerrar_recorrentes','auditar_mudanca','enquete_opcoes_com_voto')) as gatilhos_novos;
