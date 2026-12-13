-- Coral Village Residence — Lista de convidados de eventos e autorizacao com periodo.
-- Rode DEPOIS de db/visitas-recorrentes.sql e db/areas-v2.sql. Pode rodar mais de uma vez.
--
-- Convidado de festa nao vira visita: guarda so o nome e a hora em que chegou, sem foto e
-- sem documento, e some com a mesma retencao dos visitantes. Prestador do evento (buffet,
-- som, decoracao) continua no registro comum, com documento (Regimento, art. 11).

-- Sem os recorrentes, as funcoes redefinidas aqui quebrariam o registro de visitas.
do $$ begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public'
                  and table_name = 'visitas' and column_name = 'recorrente_id') then
    raise exception 'Rode antes db/visitas-recorrentes.sql. Nada foi alterado.';
  end if;
end $$;

-- 1. Quantos convidados cada area aceita. Vazio = sem limite proprio; 0 = nao recebe evento.
-- Os limites do Regimento entram so na criacao da coluna: rodar de novo nao desfaz o que a
-- gestao ajustou em Areas & reservas. Churrasqueira 11 pessoas com o morador (art. 185),
-- salao 80 (art. 128), campinho 10 (art. 93), piscina sem evento particular (art. 137).
do $$ begin
  if not exists (select 1 from information_schema.columns where table_schema = 'public'
                  and table_name = 'areas_comuns' and column_name = 'max_convidados') then
    alter table areas_comuns add column max_convidados int
      constraint areas_comuns_max_convidados_check check (max_convidados between 0 and 300);
    update areas_comuns set max_convidados = case
        when nome ~* 'churrasq|confraria|gourmet' then 10
        when nome ~* 'sal[aã]o de festa' then 80
        when nome ~* 'campinho' then 10
        when nome ~* 'piscina' then 0 end;
  end if;
end $$;

-- 2. Tabelas.
create table if not exists eventos (
  id                 bigserial primary key,
  unidade_id         bigint not null references unidades(id) on delete cascade,
  titulo             text not null check (char_length(titulo) between 2 and 80),
  area_id            bigint references areas_comuns(id) on delete set null, -- vazio = no apartamento
  local_nome         text not null,
  reserva_id         bigint references reservas(id) on delete set null,
  inicio             timestamptz not null,
  fim                timestamptz not null,
  limite             int not null,
  responsavel_nome   text not null check (char_length(responsavel_nome) between 2 and 120),
  cancelado_em       timestamptz,
  encerrado_em       timestamptz,
  criado_por         uuid,
  criado_por_nome    text,
  criado_em          timestamptz not null default now(),
  constraint eventos_periodo check (fim > inicio and fim <= inicio + interval '16 hours')
);
create index if not exists eventos_unidade_idx on eventos(unidade_id, inicio desc);
create index if not exists eventos_fim_idx on eventos(fim);

create table if not exists convidados (
  id                  bigserial primary key,
  evento_id           bigint not null references eventos(id) on delete cascade,
  nome                text not null check (char_length(nome) between 2 and 120),
  nome_chave          text not null,
  -- Fora da lista: quem liberou na hora. Vazio = estava na lista do morador.
  liberado_por_nome   text check (char_length(liberado_por_nome) between 2 and 120),
  chegou_em           timestamptz,
  registrado_por      uuid,
  registrado_por_nome text,
  criado_em           timestamptz not null default now()
);
create unique index if not exists convidados_nome_idx on convidados(evento_id, nome_chave);

-- 3. Leitura: a portaria e a gestao veem todos; o morador, os da propria unidade. Ninguem
-- grava direto: so as funcoes abaixo, que conferem papel, unidade, limite e horario.
alter table eventos enable row level security;
alter table convidados enable row level security;
revoke all on eventos, convidados from anon, authenticated;
grant select on eventos, convidados to authenticated;
grant select, insert, update, delete on eventos, convidados to service_role;
grant usage, select on sequence eventos_id_seq, convidados_id_seq to service_role;

drop policy if exists eventos_ler on eventos;
create policy eventos_ler on eventos for select to authenticated using (
  meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin')
  or (meu_papel() = 'morador' and unidade_id = minha_unidade() and fim > now() - interval '30 days'));
drop policy if exists convidados_ler on convidados;
create policy convidados_ler on convidados for select to authenticated
  using (exists (select 1 from eventos e where e.id = evento_id));

create or replace function evento_texto(t text)
returns text language sql immutable set search_path = public as $$
  select btrim(regexp_replace(regexp_replace(coalesce(t, ''), '[[:cntrl:]]', ' ', 'g'), '\s+', ' ', 'g'));
$$;
-- Mesma troca de acentos de pessoas_visitantes.nome_busca.
create or replace function evento_chave(t text)
returns text language sql immutable set search_path = public as $$
  select translate(lower(evento_texto(t)), 'áàâãäéèêëíìîïóòôõöúùûüçñ', 'aaaaaeeeeiiiiooooouuuucn');
$$;
create or replace function evento_da_equipe()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(meu_papel(), '') in ('portaria','supervisor','sindico','subsindico','superadmin');
$$;

create or replace function evento_auditar(p_acao text, p_id bigint, p_texto text)
returns void language sql security definer set search_path = public as $$
  -- Sem titulo e sem nomes: a auditoria nao se apaga.
  insert into auditoria (acao, entidade, entidade_id, descricao)
  select p_acao, 'evento', p_id, p_texto || ', ' || coalesce(u.identificador, 'unidade')
    from eventos e left join unidades u on u.id = e.unidade_id where e.id = p_id;
$$;

-- 4. Cria ou altera o evento com a lista inteira, de uma vez. O morador grava na propria
-- unidade; a equipe grava para uma unidade a pedido do morador, informando quem pediu.
create or replace function evento_salvar(
  p_id bigint, p_titulo text, p_area_id bigint, p_reserva_id bigint,
  p_inicio timestamptz, p_fim timestamptz, p_nomes text[],
  p_unidade_id bigint default null, p_responsavel text default null, p_originais text[] default null)
returns bigint language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  equipe boolean := evento_da_equipe();
  autor text := (select nome from perfis where id = auth.uid());
  ev eventos;
  area areas_comuns;
  res reservas;
  uni bigint;
  teto int := 100;
  total int;
begin
  if equipe then
    uni := p_unidade_id;
  elsif meu_papel() = 'morador' then
    uni := minha_unidade();
  else
    raise exception 'Sem permissão para cadastrar evento.' using errcode = '42501';
  end if;
  if uni is null or not exists (select 1 from unidades where id = uni) then
    raise exception 'Escolha a unidade do evento.';
  end if;
  -- Um por vez na unidade: sem isso, dois envios juntos passariam do limite.
  perform pg_advisory_xact_lock(hashtext('eventos'), uni::int);

  if p_id is not null then
    select * into ev from eventos where id = p_id for update;
    if not found or ev.unidade_id <> uni then
      raise exception 'Evento não encontrado.' using errcode = '42501';
    end if;
    if ev.cancelado_em is not null or ev.encerrado_em is not null or ev.fim < now() then
      raise exception 'Este evento já terminou ou foi cancelado.';
    end if;
  elsif not equipe and (select count(*) from eventos where unidade_id = uni and cancelado_em is null
                         and encerrado_em is null and fim > now()) >= 10 then
    raise exception 'A unidade já tem 10 eventos marcados. Cancele algum antes de criar outro.';
  end if;

  if char_length(evento_texto(p_titulo)) not between 2 and 80 then
    raise exception 'Dê um nome ao evento (até 80 letras).';
  end if;
  if equipe and char_length(evento_texto(p_responsavel)) not between 2 and 120 then
    raise exception 'Informe o morador que pediu o evento.';
  end if;
  if p_inicio is null or p_fim is null or p_fim <= p_inicio or p_fim > p_inicio + interval '16 hours' then
    raise exception 'Confira o horário: o evento termina depois do início e dura no máximo 16 horas.';
  end if;
  if p_fim < now() or (p_id is null and (p_inicio at time zone 'America/Maceio')::date < hoje) then
    raise exception 'A data do evento já passou.';
  end if;
  if (p_inicio at time zone 'America/Maceio')::date > hoje + 90 then
    raise exception 'O evento pode ser marcado com até 90 dias de antecedência.';
  end if;

  if p_reserva_id is not null then
    select * into res from reservas where id = p_reserva_id;
    if not found or res.unidade_id is distinct from uni then
      raise exception 'A reserva não é desta unidade.' using errcode = '42501';
    end if;
    if res.status not in ('solicitada','confirmada') then
      raise exception 'Esta reserva foi recusada ou cancelada.';
    end if;
    if res.data <> (p_inicio at time zone 'America/Maceio')::date then
      raise exception 'A data do evento é diferente da data da reserva (%).', to_char(res.data, 'DD/MM/YYYY');
    end if;
  end if;
  if coalesce(res.area_id, p_area_id) is not null then
    select * into area from areas_comuns where id = coalesce(res.area_id, p_area_id) and ativo is not false;
    if not found then
      raise exception 'Área não encontrada.';
    end if;
    if area.max_convidados = 0 then
      raise exception '%: esta área não recebe evento com convidados.', area.nome;
    end if;
    teto := coalesce(area.max_convidados, teto);
  end if;

  -- Dois eventos da unidade na mesma area e hora somariam duas listas e passariam do limite.
  if area.id is not null and exists (select 1 from eventos e where e.unidade_id = uni and e.area_id = area.id
       and e.id is distinct from p_id and e.cancelado_em is null and e.encerrado_em is null
       and (e.inicio, e.fim) overlaps (p_inicio, p_fim)) then
    raise exception 'A unidade já tem um evento nesta área e horário. Altere a lista dele.';
  end if;
  -- Com a festa em andamento, trocar o local mudaria o limite de quem ja entrou.
  if p_id is not null and (area.id is distinct from ev.area_id or p_reserva_id is distinct from ev.reserva_id or p_inicio <> ev.inicio)
     and exists (select 1 from convidados where evento_id = p_id and chegou_em is not null) then
    raise exception 'Já chegaram convidados: o local, a data e o início não mudam mais. A lista e o término, sim.';
  end if;

  if p_id is null then
    insert into eventos (unidade_id, titulo, area_id, local_nome, reserva_id, inicio, fim, limite,
                         responsavel_nome, criado_por, criado_por_nome)
    values (uni, evento_texto(p_titulo), area.id, coalesce(area.nome, 'Apartamento'), p_reserva_id, p_inicio, p_fim, teto,
            case when equipe then evento_texto(p_responsavel) else left(coalesce(nullif(evento_texto(autor), ''), 'Morador'), 120) end,
            auth.uid(), autor)
    returning * into ev;
  else
    update eventos set titulo = evento_texto(p_titulo), area_id = area.id, local_nome = coalesce(area.nome, 'Apartamento'),
           reserva_id = p_reserva_id, inicio = p_inicio, fim = p_fim, limite = teto,
           responsavel_nome = case when equipe then evento_texto(p_responsavel) else responsavel_nome end
     where id = p_id returning * into ev;
  end if;

  if p_nomes is null or cardinality(p_nomes) > 500 then
    raise exception 'Confira a lista de convidados: ela não foi enviada ou tem nomes demais.';
  end if;
  if exists (select 1 from unnest(p_nomes) n where char_length(evento_texto(n)) not between 2 and 120) then
    raise exception 'Cada convidado precisa de um nome de 2 a 120 letras.';
  end if;
  -- Quem ja chegou ou foi liberado na portaria fica, mesmo que saia da lista enviada. p_originais
  -- e a lista que a tela mostrava: nome incluido por outra pessoa nesse meio-tempo tambem fica.
  delete from convidados c where c.evento_id = ev.id and c.chegou_em is null and c.liberado_por_nome is null
     and not exists (select 1 from unnest(p_nomes) n where evento_chave(n) = c.nome_chave)
     and (p_originais is null or exists (select 1 from unnest(p_originais) o where evento_chave(o) = c.nome_chave));
  insert into convidados (evento_id, nome, nome_chave)
    select distinct on (evento_chave(n)) ev.id, evento_texto(n), evento_chave(n)
      from unnest(p_nomes) with ordinality t(n, i) order by evento_chave(n), i
  on conflict (evento_id, nome_chave) do nothing;

  select count(*) into total from convidados where evento_id = ev.id;
  if total > teto then
    raise exception 'A lista tem % nomes e o limite para % é de % convidados.', total, ev.local_nome, teto;
  end if;
  perform evento_auditar(case when p_id is null then 'registrar' else 'atualizar' end, ev.id,
                         'Evento nº ' || ev.id || ' com ' || total || ' convidados');
  return ev.id;
end $$;

-- 5. Cancelar (antes de alguem chegar) e encerrar (a equipe, no fim da festa).
create or replace function evento_cancelar(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
declare ev eventos;
begin
  select * into ev from eventos where id = p_id for update;
  if not found or not (evento_da_equipe() or (coalesce(meu_papel(), '') = 'morador' and ev.unidade_id = minha_unidade())) then
    raise exception 'Evento não encontrado.' using errcode = '42501';
  end if;
  if ev.cancelado_em is not null then return; end if;
  if ev.encerrado_em is not null or ev.fim < now() then
    raise exception 'Este evento já terminou.';
  end if;
  if exists (select 1 from convidados where evento_id = p_id and chegou_em is not null) then
    raise exception 'Já chegaram convidados. Peça à portaria para encerrar o evento.';
  end if;
  update eventos set cancelado_em = now() where id = p_id;
  perform evento_auditar('cancelar', p_id, 'Evento nº ' || p_id || ' cancelado');
end $$;

create or replace function evento_encerrar(p_id bigint)
returns void language plpgsql security definer set search_path = public as $$
begin
  if not evento_da_equipe() then
    raise exception 'Sem permissão para encerrar o evento.' using errcode = '42501';
  end if;
  if exists (select 1 from eventos where id = p_id and inicio - interval '4 hours' > now()) then
    raise exception 'O evento ainda não começou. Para desistir dele, use Cancelar.';
  end if;
  update eventos set encerrado_em = now() where id = p_id and encerrado_em is null and cancelado_em is null;
  if found then
    perform evento_auditar('baixar', p_id, 'Evento nº ' || p_id || ' encerrado');
  end if;
end $$;

-- A portaria so marca chegada perto do horario: evita marcar na festa errada.
create or replace function evento_na_portaria(p_id bigint)
returns eventos language plpgsql security definer set search_path = public as $$
declare ev eventos;
begin
  if not evento_da_equipe() then
    raise exception 'Sem permissão para registrar a chegada.' using errcode = '42501';
  end if;
  select * into ev from eventos where id = p_id for update;
  if not found or ev.cancelado_em is not null or ev.encerrado_em is not null then
    raise exception 'Este evento foi cancelado ou encerrado.';
  end if;
  if now() < ev.inicio - interval '4 hours' or now() > ev.fim + interval '2 hours' then
    raise exception 'A chegada é registrada de 4 horas antes do início até 2 horas depois do fim.';
  end if;
  return ev;
end $$;

-- 6. Chegada. Dois toques seguidos guardam o primeiro horario; desfazer corrige engano.
create or replace function convidado_chegada(p_id bigint, p_chegou boolean default true)
returns timestamptz language plpgsql security definer set search_path = public as $$
declare quando timestamptz;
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
  return novo;
end $$;

revoke execute on function evento_texto(text), evento_chave(text), evento_da_equipe(), evento_auditar(text, bigint, text),
  evento_na_portaria(bigint) from public, anon, authenticated;
revoke execute on function evento_salvar(bigint, text, bigint, bigint, timestamptz, timestamptz, text[], bigint, text, text[]),
  evento_cancelar(bigint), evento_encerrar(bigint), convidado_chegada(bigint, boolean), convidado_extra(bigint, text, text) from public, anon;
grant execute on function evento_salvar(bigint, text, bigint, bigint, timestamptz, timestamptz, text[], bigint, text, text[]),
  evento_cancelar(bigint), evento_encerrar(bigint), convidado_chegada(bigint, boolean), convidado_extra(bigint, text, text) to authenticated;

-- 7. Autorizacao do morador com periodo. Antes, sem data final ela nunca vencia, e a de
-- varios dias virava "utilizado" na primeira entrada.
alter table visitantes add column if not exists varias_entradas boolean not null default false;
-- As antigas em aberto vencem 90 dias depois de criadas, com pelo menos mais 30 dias.
update visitantes set validade_fim = greatest((criado_em at time zone 'America/Maceio')::date + 90,
         (now() at time zone 'America/Maceio')::date + 30, validade_inicio)
 where validade_fim is null and status = 'autorizado';
alter table visitantes drop constraint if exists visitantes_varias_entradas_check;
alter table visitantes add constraint visitantes_varias_entradas_check check (
  not varias_entradas or (validade_fim is not null and validade_fim <= (criado_em at time zone 'America/Maceio')::date + 90));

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

-- Mesma funcao de visitas-recorrentes.sql; so muda a autorizacao de varias entradas.
create or replace function visitas_apos()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  v visitas;
  rotulo text;
begin
  if tg_op = 'DELETE' then v := old; else v := new; end if;

  if tg_op = 'INSERT' then
    update pessoas_visitantes
       set ultima_visita_em = greatest(coalesce(ultima_visita_em, v.entrada_em), v.entrada_em)
     where id = v.pessoa_id;
    if v.autorizacao_id is not null then
      -- O where fecha a corrida de dois porteiros usando a mesma autorizacao.
      -- A de varias entradas continua valendo ate o fim do periodo.
      update visitantes set status = case when varias_entradas then status else 'utilizado' end
       where id = v.autorizacao_id and status = 'autorizado';
      if not found then
        raise exception 'Esta autorização não está mais válida.';
      end if;
      -- E vale para uma pessoa so. Cadastro repetido com o mesmo nome passa; outro nome, nao.
      if exists (select 1 from visitas o join pessoas_visitantes po on po.id = o.pessoa_id
                  join pessoas_visitantes pn on pn.id = v.pessoa_id
                  where o.autorizacao_id = v.autorizacao_id and o.id <> v.id
                    and o.pessoa_id <> v.pessoa_id and po.nome_busca <> pn.nome_busca) then
        raise exception 'Esta autorização já foi usada por outra pessoa. Peça uma nova ao morador.';
      end if;
    end if;
  end if;

  if auth.uid() is null then
    return null;
  end if;
  if tg_op = 'DELETE' then
    if not exists (select 1 from pessoas_visitantes where id = old.pessoa_id) then
      return null;
    end if;
  elsif tg_op = 'UPDATE' then
    if not mudou_alem_de(to_jsonb(new), to_jsonb(old), array['liberado_por_morador_id','autorizacao_id','recorrente_id']) then
      return null;
    end if;
  end if;
  rotulo := 'Pessoa nº ' || v.pessoa_id || ', '
    || coalesce((select identificador from unidades where id = v.unidade_id), 'condomínio');
  insert into auditoria (acao, entidade, entidade_id, descricao)
  values (
    case when tg_op = 'INSERT' then 'registrar'
         when tg_op = 'DELETE' then 'excluir'
         when old.saida_em is null and new.saida_em is not null then 'baixar'
         else 'atualizar' end,
    'visita', v.id,
    case when tg_op = 'INSERT' then case when v.recorrente_id is not null then 'Entrada de recorrente: ' else 'Entrada: ' end
         when tg_op = 'DELETE' then 'Visita excluída: '
         when old.saida_em is null and new.saida_em is not null then 'Saída: '
         else 'Visita corrigida: ' end || rotulo);
  return null;
end $$;

-- 8. Retencao: mesma funcao de visitas-recorrentes.sql, agora apagando tambem os eventos.
create or replace function visitas_aplicar_retencao(p_dias int, p_autorizacoes boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  corte timestamptz;
  n_visitas int;
  n_pessoas int;
  n_recorrentes int;
  n_autorizacoes int := 0;
  n_eventos int;
begin
  if p_dias is null or p_dias < 30 then
    raise exception 'A retenção mínima é de 30 dias.';
  end if;
  corte := now() - make_interval(days => p_dias);

  delete from visitas v using pessoas_visitantes p
   where p.id = v.pessoa_id and v.entrada_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje);
  get diagnostics n_visitas = row_count;

  delete from visitantes_correcoes c using pessoas_visitantes p
   where p.id = c.pessoa_id and c.feito_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje);

  delete from visitantes_recorrentes r using pessoas_visitantes p
   where p.id = r.pessoa_id
     and coalesce(r.encerrado_em, (r.valido_ate + 1)::timestamp at time zone 'America/Maceio') < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje);
  get diagnostics n_recorrentes = row_count;

  delete from pessoas_visitantes p
   where p.criado_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje)
     and not exists (select 1 from visitas v where v.pessoa_id = p.id)
     and not exists (select 1 from visitantes_recorrentes r
                      where r.pessoa_id = p.id and r.encerrado_em is null and r.valido_ate >= hoje);
  get diagnostics n_pessoas = row_count;

  -- A lista de convidados sai inteira, com o evento.
  delete from eventos where fim < corte;
  get diagnostics n_eventos = row_count;

  if p_autorizacoes then
    delete from visitantes
     where criado_em < corte and (status <> 'autorizado' or validade_fim < hoje);
    get diagnostics n_autorizacoes = row_count;
  end if;

  return jsonb_build_object('visitas', n_visitas, 'pessoas', n_pessoas,
                            'recorrentes', n_recorrentes, 'autorizacoes', n_autorizacoes, 'eventos', n_eventos);
end $$;
revoke execute on function visitas_aplicar_retencao(int, boolean) from public, anon, authenticated;
grant execute on function visitas_aplicar_retencao(int, boolean) to service_role;

-- A API do Supabase passa a enxergar as tabelas e funcoes novas na hora.
notify pgrst, 'reload schema';

select 'ENTROU TUDO' as resultado,
       (select count(*) from information_schema.tables where table_schema = 'public' and table_name in ('eventos','convidados')) as tabelas,
       (select count(*) from information_schema.columns where table_schema = 'public' and column_name in ('varias_entradas','max_convidados')) as colunas,
       (select string_agg(nome || ': ' || coalesce(max_convidados::text, 'sem limite'), ', ' order by nome) from areas_comuns) as convidados_por_area;
