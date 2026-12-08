-- Coral Village Residence: registro de visitantes pela portaria.
-- Rode DEPOIS de todas as migracoes anteriores, inclusive seguranca-lote4.sql e
-- seguranca-mfa.sql. Idempotente: pode ser reexecutado.
-- Nao depende de rag-peso-complementar.sql.
--
-- visitantes (que ja existia) continua sendo a pre-autorizacao do morador.
-- pessoas_visitantes guarda a pessoa (nome, foto, documento) e visitas guarda cada
-- entrada (unidade, quem liberou, porteiro, horarios).
--
-- O painel grava direto com a sessao do usuario: a RLS diz QUAIS linhas e os
-- triggers dizem QUAIS valores. As regras da visita seguem o Regimento Interno:
-- art. 11 (prestador), art. 13 (entregador) e art. 15 (visitante).

-- 1. Modulo: nasce DESLIGADO. A aba so aparece quando o superadmin ligar.
insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('visitas_portaria', 'Visitantes (portaria)',
   'Registro de entrada e saída de visitantes pela portaria, com foto', 16, false)
on conflict (chave) do nothing;

-- 2. Tabelas.
create table if not exists pessoas_visitantes (
  id               bigserial primary key,
  nome             text not null check (char_length(nome) between 2 and 120),
  -- Sem acento e em minusculas: o porteiro digita "jose" e acha "José".
  nome_busca       text generated always as (translate(lower(nome),
                     'áàâãäéèêëíìîïóòôõöúùûüçñ', 'aaaaaeeeeiiiiooooouuuucn')) stored,
  documento_tipo   text check (documento_tipo in ('rg','cpf','cnh','outro')),
  documento_numero text check (char_length(documento_numero) <= 20),
  menor            boolean not null default false,
  foto_caminho     text,                       -- path no bucket privado 'visitantes'
  sem_foto_motivo  text check (sem_foto_motivo in ('menor','recusou','sem_camera','falha_envio','outro')),
  observacao       text check (char_length(observacao) <= 500),
  preservar_ate    date,                       -- segura a retencao (ocorrencia em apuracao)
  ultima_visita_em timestamptz,
  criado_por       uuid,
  criado_por_nome  text,
  criado_em        timestamptz not null default now(),
  atualizado_em    timestamptz not null default now(),
  constraint pessoas_visitantes_foto_ou_motivo
    check (foto_caminho is not null or sem_foto_motivo is not null),
  constraint pessoas_visitantes_menor_sem_dados
    check (not menor or (foto_caminho is null and documento_tipo is null and documento_numero is null))
);
create index if not exists pessoas_visitantes_documento_idx on pessoas_visitantes(documento_numero);
create index if not exists pessoas_visitantes_nome_idx on pessoas_visitantes(nome_busca);

create table if not exists visitas (
  id                        bigserial primary key,
  pessoa_id                 bigint not null references pessoas_visitantes(id) on delete cascade,
  unidade_id                bigint references unidades(id),
  tipo                      text not null default 'visitante'
                            check (tipo in ('visitante','prestador','entrega')),
  documento_conferido       boolean not null default false,  -- porteiro viu, sem guardar o numero
  liberado_por_nome         text not null check (char_length(liberado_por_nome) between 2 and 120),
  liberado_por_morador_id   bigint references moradores(id) on delete set null,
  liberacao_meio            text not null
                            check (liberacao_meio in ('interfone','telefone','whatsapp','presencial',
                                                      'pre_autorizacao','administracao')),
  autorizacao_id            bigint references visitantes(id) on delete set null,
  acompanhantes             int not null default 0 check (acompanhantes between 0 and 20),
  entrada_em                timestamptz not null default now(),
  saida_em                  timestamptz,
  registro_tardio           boolean not null default false,
  observacao                text check (char_length(observacao) <= 500),
  registrado_por            uuid,
  registrado_por_nome       text,
  saida_registrada_por      uuid,
  saida_registrada_por_nome text,
  avisado_em                timestamptz,       -- preenchido pelo Worker
  criado_em                 timestamptz not null default now(),
  constraint visitas_unidade_ou_administracao
    check (unidade_id is not null or liberacao_meio = 'administracao'),
  constraint visitas_autorizacao_meio
    check (autorizacao_id is null or liberacao_meio = 'pre_autorizacao'),
  constraint visitas_saida_depois_da_entrada
    check (saida_em is null or saida_em >= entrada_em)
);
create index if not exists visitas_unidade_idx on visitas(unidade_id, entrada_em desc);
create index if not exists visitas_pessoa_idx on visitas(pessoa_id);
create index if not exists visitas_entrada_idx on visitas(entrada_em);
create index if not exists visitas_abertas_idx on visitas(entrada_em) where saida_em is null;

-- Fila de arquivos a remover do Storage. Apagar a linha da pessoa nao apaga o
-- arquivo: quem remove e o Worker, pela API de Storage.
create table if not exists fotos_a_apagar (
  id            bigserial primary key,
  bucket        text not null default 'visitantes',
  caminho       text not null,
  apagar_apos   timestamptz not null default now(),
  reservado_por uuid,                          -- preenchido so enquanto e reserva de envio
  criado_em     timestamptz not null default now()
);
create unique index if not exists fotos_a_apagar_caminho_idx on fotos_a_apagar(caminho);

-- 3. A portaria passa a ver o NOME de quem pre-autorizou, sem ler perfis.
alter table visitantes add column if not exists criado_por_nome text;
update visitantes v set criado_por_nome = p.nome
  from perfis p
 where p.id = v.criado_por and v.criado_por_nome is null and p.nome is not null;

-- Mesma regra de seguranca-lote4.sql, com o nome vindo do login e a data de
-- Aracaju (current_date e UTC: depois das 21h ja seria o dia seguinte).
create or replace function visitantes_regras_morador()
returns trigger language plpgsql set search_path = public as $$
begin
  if not sessao_sem_gestao(array['portaria','supervisor','sindico','subsindico']) then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.status := 'autorizado';
    new.criado_por := auth.uid();
    new.criado_por_nome := (select nome from perfis where id = auth.uid());
    if new.validade_fim is not null
       and new.validade_fim > (now() at time zone 'America/Maceio')::date + 90 then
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

-- 4. Pessoa: normaliza o texto e protege o que vem do banco.
create or replace function pessoas_visitantes_regras()
returns trigger language plpgsql set search_path = public as $$
begin
  new.nome := btrim(regexp_replace(new.nome, '\s+', ' ', 'g'));
  new.documento_numero := nullif(upper(regexp_replace(coalesce(new.documento_numero, ''), '[^0-9A-Za-z]', '', 'g')), '');
  if new.documento_numero is null then
    new.documento_tipo := null;
  else
    new.documento_tipo := coalesce(new.documento_tipo, 'outro');
  end if;
  if new.menor then
    new.sem_foto_motivo := 'menor';
  elsif new.foto_caminho is not null then
    new.sem_foto_motivo := null;
  end if;
  new.atualizado_em := now();

  -- Daqui para baixo so vale para quem esta logado no painel. O trigger da visita
  -- (security definer) e o Worker passam direto.
  if current_user <> 'authenticated' then
    return new;
  end if;

  if tg_op = 'INSERT' then
    new.criado_por := auth.uid();
    new.criado_por_nome := (select nome from perfis where id = auth.uid());
    new.criado_em := now();
    new.ultima_visita_em := null;
    if new.preservar_ate is not null and coalesce(meu_papel(), '') not in ('sindico','subsindico','superadmin') then
      raise exception 'Só o síndico ou o subsíndico define a preservação dos dados.';
    end if;
    return new;
  end if;

  new.criado_por := old.criado_por;
  new.criado_por_nome := old.criado_por_nome;
  new.criado_em := old.criado_em;
  new.ultima_visita_em := old.ultima_visita_em;
  if new.preservar_ate is distinct from old.preservar_ate
     and coalesce(meu_papel(), '') not in ('sindico','subsindico','superadmin') then
    raise exception 'Só o síndico ou o subsíndico define a preservação dos dados.';
  end if;
  if (new.documento_numero is null or new.nome !~ '\S\s+\S')
     and exists (select 1 from visitas v where v.pessoa_id = old.id and v.tipo in ('prestador','entrega')) then
    raise exception 'Esta pessoa já entrou como prestador: nome completo e documento são obrigatórios (Regimento, art. 11).';
  end if;
  return new;
end $$;

drop trigger if exists pessoas_visitantes_regras on pessoas_visitantes;
create trigger pessoas_visitantes_regras before insert or update on pessoas_visitantes
  for each row execute function pessoas_visitantes_regras();

-- 5. Visita: autor e horario vem do banco; Regimento vale para todos os papeis.
create or replace function visitas_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  pessoa record;
  aut record;
  nome_login text;
begin
  if current_user <> 'authenticated' then
    return new;
  end if;
  select nome into nome_login from perfis where id = auth.uid();
  new.liberado_por_nome := btrim(regexp_replace(new.liberado_por_nome, '\s+', ' ', 'g'));

  if tg_op = 'INSERT' then
    new.registrado_por := auth.uid();
    new.registrado_por_nome := nome_login;
    new.criado_em := now();
    new.avisado_em := null;
    new.saida_registrada_por := null;
    new.saida_registrada_por_nome := null;
    if new.registro_tardio then
      if new.entrada_em is null or new.entrada_em > now() or new.entrada_em < now() - interval '48 hours' then
        raise exception 'O registro tardio aceita entradas das últimas 48 horas.';
      end if;
      if new.saida_em is not null then
        if new.saida_em > now() then
          raise exception 'A saída não pode estar no futuro.';
        end if;
        new.saida_registrada_por := auth.uid();
        new.saida_registrada_por_nome := nome_login;
      end if;
    else
      new.entrada_em := now();
      new.saida_em := null;
    end if;

    if new.liberacao_meio = 'pre_autorizacao' and new.autorizacao_id is null then
      raise exception 'Escolha a autorização do morador ou informe outro meio de liberação.';
    end if;
  else
    -- Autoria nao se reescreve, nem pela gestao.
    new.registrado_por := old.registrado_por;
    new.registrado_por_nome := old.registrado_por_nome;
    new.criado_em := old.criado_em;
    new.avisado_em := old.avisado_em;
    new.saida_registrada_por := old.saida_registrada_por;
    new.saida_registrada_por_nome := old.saida_registrada_por_nome;

    if coalesce(meu_papel(), '') not in ('sindico','subsindico','superadmin') then
      if mudou_alem_de(to_jsonb(new), to_jsonb(old), array['saida_em','observacao']) then
        raise exception 'A portaria só registra a saída. Para corrigir a visita, fale com o síndico.';
      end if;
      if old.saida_em is not null and new.saida_em is distinct from old.saida_em then
        raise exception 'A saída desta visita já foi registrada.';
      end if;
      if old.saida_em is null and new.saida_em is not null then
        new.saida_em := now();
      end if;
    end if;

    if new.saida_em is null then
      new.saida_registrada_por := null;
      new.saida_registrada_por_nome := null;
    elsif new.saida_em is distinct from old.saida_em then
      new.saida_registrada_por := auth.uid();
      new.saida_registrada_por_nome := nome_login;
    end if;
  end if;

  if new.liberado_por_morador_id is not null
     and (tg_op = 'INSERT' or new.liberado_por_morador_id is distinct from old.liberado_por_morador_id
          or new.unidade_id is distinct from old.unidade_id)
     and not exists (select 1 from moradores m
                      where m.id = new.liberado_por_morador_id and m.unidade_id = new.unidade_id) then
    raise exception 'O morador que liberou não é desta unidade.';
  end if;

  if new.autorizacao_id is not null
     and (tg_op = 'INSERT' or new.autorizacao_id is distinct from old.autorizacao_id) then
    select * into aut from visitantes where id = new.autorizacao_id;
    if not found or aut.status <> 'autorizado' then
      raise exception 'Esta autorização não está mais válida.';
    end if;
    if aut.unidade_id is distinct from new.unidade_id then
      raise exception 'A autorização é de outra unidade.';
    end if;
    if aut.tipo = 'entrega' then
      raise exception 'Entregador não entra com autorização do morador (Regimento, art. 13).';
    end if;
    if (new.entrada_em at time zone 'America/Maceio')::date
         not between coalesce(aut.validade_inicio, '-infinity'::date) and coalesce(aut.validade_fim, 'infinity'::date) then
      raise exception 'A autorização está fora da validade.';
    end if;
    -- Quem liberou e quem autorizou no portal, nao o que foi digitado no balcao.
    if char_length(btrim(coalesce(aut.criado_por_nome, ''))) between 2 and 120 then
      new.liberado_por_nome := btrim(aut.criado_por_nome);
    end if;
  end if;

  -- So reavalia quando o que importa mudou: registrar a saida nunca pode travar.
  if new.tipo in ('prestador','entrega')
     and (tg_op = 'INSERT' or new.tipo is distinct from old.tipo or new.pessoa_id is distinct from old.pessoa_id) then
    select nome, documento_tipo, documento_numero, menor into pessoa
      from pessoas_visitantes where id = new.pessoa_id;
    if pessoa.menor or pessoa.documento_tipo is null or pessoa.documento_numero is null
       or pessoa.nome !~ '\S\s+\S' then
      raise exception 'Prestador e entregador precisam de nome completo e documento (Regimento, art. 11).';
    end if;
  end if;
  if new.tipo = 'entrega'
     and (new.liberacao_meio <> 'administracao' or char_length(btrim(coalesce(new.observacao, ''))) < 5) then
    raise exception 'Entregador só entra com autorização do síndico ou da administração e justificativa (Regimento, art. 13).';
  end if;
  return new;
end $$;

drop trigger if exists visitas_regras on visitas;
create trigger visitas_regras before insert or update on visitas
  for each row execute function visitas_regras();

-- 6. Efeitos da visita e auditoria. A auditoria nao se apaga, entao a descricao
-- nunca leva nome nem documento do visitante (furaria a retencao).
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
      update visitantes set status = 'utilizado' where id = v.autorizacao_id and status = 'autorizado';
      if not found then
        raise exception 'Esta autorização não está mais válida.';
      end if;
    end if;
  end if;

  if auth.uid() is null then
    return null;
  end if;
  -- Efeito de cascata nao e acao sobre a visita: pessoa apagada (ja auditada) ou
  -- morador/autorizacao apagados, que so anulam a referencia.
  if tg_op = 'DELETE' then
    if not exists (select 1 from pessoas_visitantes where id = old.pessoa_id) then
      return null;
    end if;
  elsif tg_op = 'UPDATE' then
    if not mudou_alem_de(to_jsonb(new), to_jsonb(old), array['liberado_por_morador_id','autorizacao_id']) then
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
    case when tg_op = 'INSERT' then 'Entrada: '
         when tg_op = 'DELETE' then 'Visita excluída: '
         when old.saida_em is null and new.saida_em is not null then 'Saída: '
         else 'Visita corrigida: ' end || rotulo);
  return null;
end $$;

drop trigger if exists visitas_apos on visitas;
create trigger visitas_apos after insert or update or delete on visitas
  for each row execute function visitas_apos();

-- 7. Foto: todo arquivo do bucket tem uma pessoa apontando para ele ou uma linha
-- na fila. A linha nasce ANTES do envio (reserva) e sai quando a pessoa e gravada;
-- cadastro abandonado deixa a linha, e o Worker remove o arquivo.
create or replace function reservar_foto_visitante()
returns text language plpgsql security definer set search_path = public as $$
declare
  novo text := 'pessoas/' || gen_random_uuid() || '.jpg';
begin
  if coalesce(meu_papel(), '') not in ('portaria','supervisor','sindico','subsindico','superadmin') then
    raise exception 'Sem permissão para enviar foto de visitante.' using errcode = '42501';
  end if;
  insert into fotos_a_apagar (bucket, caminho, apagar_apos, reservado_por)
  values ('visitantes', novo, now() + interval '2 hours', auth.uid());
  return novo;
end $$;
revoke execute on function reservar_foto_visitante() from public, anon;
grant execute on function reservar_foto_visitante() to authenticated;

-- A fila nao tem politica; a politica do bucket consulta por esta funcao.
create or replace function foto_visitante_reservada(p_caminho text)
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(meu_papel(), '') in ('portaria','supervisor','sindico','subsindico','superadmin')
     and exists (select 1 from fotos_a_apagar
                  where bucket = 'visitantes' and caminho = p_caminho
                    and reservado_por = auth.uid() and apagar_apos > now());
$$;
revoke execute on function foto_visitante_reservada(text) from public, anon;
grant execute on function foto_visitante_reservada(text) to authenticated;

create or replace function pessoas_visitantes_vincular_foto()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if new.foto_caminho is null then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    if new.foto_caminho is not distinct from old.foto_caminho then
      return new;
    end if;
  end if;
  delete from fotos_a_apagar
   where bucket = 'visitantes' and caminho = new.foto_caminho
     and reservado_por = auth.uid() and apagar_apos > now();
  if not found then
    raise exception 'Foto expirada ou não reservada. Tire outra foto.';
  end if;
  return new;
end $$;

drop trigger if exists pessoas_visitantes_vincular_foto on pessoas_visitantes;
create trigger pessoas_visitantes_vincular_foto before insert or update of foto_caminho on pessoas_visitantes
  for each row execute function pessoas_visitantes_vincular_foto();

-- Pessoa apagada ou foto trocada: o arquivo antigo entra na fila.
create or replace function pessoas_visitantes_apos()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  if old.foto_caminho is not null
     and (tg_op = 'DELETE' or new.foto_caminho is distinct from old.foto_caminho) then
    insert into fotos_a_apagar (bucket, caminho, apagar_apos, reservado_por)
    values ('visitantes', old.foto_caminho, now(), null)
    on conflict (caminho) do update set apagar_apos = excluded.apagar_apos, reservado_por = null;
  end if;

  if auth.uid() is null then
    return null;
  end if;
  if tg_op = 'DELETE' then
    insert into auditoria (acao, entidade, entidade_id, descricao)
    values ('excluir', 'visitante_pessoa', old.id, 'Pessoa nº ' || old.id || ' excluída com as visitas e a foto');
  elsif (new.nome, new.documento_tipo, new.documento_numero, new.foto_caminho, new.preservar_ate)
        is distinct from (old.nome, old.documento_tipo, old.documento_numero, old.foto_caminho, old.preservar_ate) then
    insert into auditoria (acao, entidade, entidade_id, descricao)
    values ('atualizar', 'visitante_pessoa', old.id, 'Cadastro da pessoa nº ' || old.id || ' alterado');
  end if;
  return null;
end $$;

drop trigger if exists pessoas_visitantes_apos on pessoas_visitantes;
create trigger pessoas_visitantes_apos after update or delete on pessoas_visitantes
  for each row execute function pessoas_visitantes_apos();

-- 8. RLS. O morador nao tem politica nas tabelas: usa visitas_da_minha_unidade().
alter table pessoas_visitantes enable row level security;
alter table visitas enable row level security;
alter table fotos_a_apagar enable row level security;

revoke all on pessoas_visitantes, visitas from anon;
revoke truncate on pessoas_visitantes, visitas from authenticated;
revoke all on fotos_a_apagar from anon, authenticated;
-- Explicito para nao depender dos privilegios padrao do projeto.
grant select, insert, update, delete on pessoas_visitantes, visitas to authenticated, service_role;
grant select, insert, update, delete on fotos_a_apagar to service_role;
grant usage, select on sequence pessoas_visitantes_id_seq, visitas_id_seq to authenticated, service_role;

drop policy if exists pessoas_visitantes_ler on pessoas_visitantes;
create policy pessoas_visitantes_ler on pessoas_visitantes for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists pessoas_visitantes_criar on pessoas_visitantes;
create policy pessoas_visitantes_criar on pessoas_visitantes for insert to authenticated
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists pessoas_visitantes_alterar on pessoas_visitantes;
create policy pessoas_visitantes_alterar on pessoas_visitantes for update to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists pessoas_visitantes_apagar on pessoas_visitantes;
create policy pessoas_visitantes_apagar on pessoas_visitantes for delete to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'));

drop policy if exists visitas_ler on visitas;
create policy visitas_ler on visitas for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists visitas_criar on visitas;
create policy visitas_criar on visitas for insert to authenticated
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists visitas_alterar on visitas;
create policy visitas_alterar on visitas for update to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists visitas_apagar on visitas;
create policy visitas_apagar on visitas for delete to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'));

-- 9. O que o morador ve: visitas da propria unidade, sem foto e sem documento.
create or replace function visitas_da_minha_unidade(p_dias int default 30)
returns table (
  id bigint, entrada_em timestamptz, saida_em timestamptz, tipo text, nome text,
  liberado_por_nome text, liberacao_meio text, acompanhantes int
)
language sql stable security definer set search_path = public as $$
  select v.id, v.entrada_em, v.saida_em, v.tipo, p.nome,
         v.liberado_por_nome, v.liberacao_meio, v.acompanhantes
    from visitas v join pessoas_visitantes p on p.id = v.pessoa_id
   where meu_papel() = 'morador'
     and v.unidade_id = minha_unidade()
     and v.entrada_em >= now() - make_interval(days => least(greatest(coalesce(p_dias, 30), 1), 90))
   order by v.entrada_em desc
   limit 200;
$$;
revoke execute on function visitas_da_minha_unidade(int) from public, anon;
grant execute on function visitas_da_minha_unidade(int) to authenticated;

-- 10. Retencao (LGPD): chamada todo dia pelo cron do Worker.
create or replace function visitas_aplicar_retencao(p_dias int, p_autorizacoes boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  corte timestamptz;
  n_visitas int;
  n_pessoas int;
  n_autorizacoes int := 0;
begin
  if p_dias is null or p_dias < 30 then
    raise exception 'A retenção mínima é de 30 dias.';
  end if;
  corte := now() - make_interval(days => p_dias);

  delete from visitas v using pessoas_visitantes p
   where p.id = v.pessoa_id and v.entrada_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje);
  get diagnostics n_visitas = row_count;

  delete from pessoas_visitantes p
   where p.criado_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje)
     and not exists (select 1 from visitas v where v.pessoa_id = p.id);
  get diagnostics n_pessoas = row_count;

  if p_autorizacoes then
    delete from visitantes
     where criado_em < corte and (status <> 'autorizado' or validade_fim < hoje);
    get diagnostics n_autorizacoes = row_count;
  end if;

  return jsonb_build_object('visitas', n_visitas, 'pessoas', n_pessoas, 'autorizacoes', n_autorizacoes);
end $$;
revoke execute on function visitas_aplicar_retencao(int, boolean) from public, anon, authenticated;
grant execute on function visitas_aplicar_retencao(int, boolean) to service_role;

-- 11. Storage: bucket privado, so JPEG de ate 2 MB. Sem update e sem delete: o
-- mesmo caminho nao recebe segundo arquivo e quem remove e o Worker.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('visitantes', 'visitantes', false, 2097152, array['image/jpeg'])
on conflict (id) do nothing;

drop policy if exists storage_visitantes_ler on storage.objects;
create policy storage_visitantes_ler on storage.objects for select to authenticated
  using (bucket_id = 'visitantes' and meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists storage_visitantes_enviar on storage.objects;
create policy storage_visitantes_enviar on storage.objects for insert to authenticated
  with check (bucket_id = 'visitantes' and foto_visitante_reservada(name));
