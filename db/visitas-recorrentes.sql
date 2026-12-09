-- Coral Village Residence — Visitantes recorrentes (diarista, cuidador, parente que vem sempre).
-- Rode DEPOIS de db/visitas-portaria.sql, db/visitas-correcoes.sql e db/visitas-plantao.sql.
-- Pode rodar mais de uma vez.
--
-- O recorrente e uma autorizacao que fica valendo: liga uma pessoa ja cadastrada a uma
-- unidade, com quem autorizou e ate quando. A entrada vira uma visita comum (mesma
-- auditoria, conferencia de plantao e relatorio), so que a portaria nao redigita nada.

-- 1. Tabela. Um recorrente ativo por pessoa e unidade; quem atende duas unidades tem dois.
create table if not exists visitantes_recorrentes (
  id                        bigserial primary key,
  pessoa_id                 bigint not null references pessoas_visitantes(id) on delete cascade,
  unidade_id                bigint not null references unidades(id),
  -- Entregador nunca e recorrente (Regimento, art. 13).
  tipo                      text not null default 'visitante' check (tipo in ('visitante','prestador')),
  autorizado_por_nome       text not null check (char_length(autorizado_por_nome) between 2 and 120),
  autorizado_por_morador_id bigint references moradores(id) on delete set null,
  autorizacao_meio          text not null
                            check (autorizacao_meio in ('interfone','telefone','whatsapp','presencial','pre_autorizacao')),
  valido_ate                date not null,
  observacao                text check (char_length(observacao) <= 500),
  encerrado_em              timestamptz,
  encerrado_por             uuid,
  encerrado_por_nome        text,
  criado_por                uuid,
  criado_por_nome           text,
  criado_em                 timestamptz not null default now(),
  atualizado_em             timestamptz not null default now()
);
create unique index if not exists visitantes_recorrentes_ativo_idx
  on visitantes_recorrentes(pessoa_id, unidade_id) where encerrado_em is null;
create index if not exists visitantes_recorrentes_unidade_idx on visitantes_recorrentes(unidade_id);

-- 2. A visita aponta para o recorrente que a liberou.
alter table visitas add column if not exists recorrente_id bigint references visitantes_recorrentes(id) on delete set null;
create index if not exists visitas_recorrente_idx on visitas(recorrente_id) where recorrente_id is not null;

alter table visitas drop constraint if exists visitas_liberacao_meio_check;
alter table visitas add constraint visitas_liberacao_meio_check
  check (liberacao_meio in ('interfone','telefone','whatsapp','presencial',
                            'pre_autorizacao','administracao','recorrente'));
alter table visitas drop constraint if exists visitas_recorrente_meio;
alter table visitas add constraint visitas_recorrente_meio
  check (recorrente_id is null or liberacao_meio = 'recorrente');

-- 3. Regras do cadastro. Autor e datas vem do banco; a validade maxima e de 90 dias,
-- o mesmo teto da pre-autorizacao do morador e da retencao: foto e documento nunca
-- ficam guardados sem uma autorizacao viva.
create or replace function visitantes_recorrentes_regras()
returns trigger language plpgsql set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  pessoa record;
  nome_login text;
begin
  new.autorizado_por_nome := btrim(regexp_replace(new.autorizado_por_nome, '\s+', ' ', 'g'));
  new.atualizado_em := now();
  if current_user <> 'authenticated' then
    return new;
  end if;
  -- Antes da RLS, para a recusa sair com a mensagem certa.
  if coalesce(meu_papel(), '') not in ('portaria','supervisor','sindico','subsindico','superadmin') then
    raise exception 'Sem permissão para cadastrar recorrente.' using errcode = '42501';
  end if;
  select nome into nome_login from perfis where id = auth.uid();

  if tg_op = 'INSERT' then
    new.criado_por := auth.uid();
    new.criado_por_nome := nome_login;
    new.criado_em := now();
    new.encerrado_em := null;
    new.encerrado_por := null;
    new.encerrado_por_nome := null;
  else
    if old.encerrado_em is not null then
      raise exception 'Este recorrente já foi encerrado. Cadastre de novo se a pessoa voltar a vir.';
    end if;
    -- Encerrar nao reescreve mais nada.
    if new.encerrado_em is not null then
      new := old;
      new.encerrado_em := now();
      new.encerrado_por := auth.uid();
      new.encerrado_por_nome := nome_login;
      new.atualizado_em := now();
      return new;
    end if;
    new.pessoa_id := old.pessoa_id;
    new.unidade_id := old.unidade_id;
    new.criado_por := old.criado_por;
    new.criado_por_nome := old.criado_por_nome;
    new.criado_em := old.criado_em;
    new.encerrado_por := null;
    new.encerrado_por_nome := null;
  end if;

  if (tg_op = 'INSERT' or new.valido_ate is distinct from old.valido_ate)
     and (new.valido_ate < hoje or new.valido_ate > hoje + 90) then
    raise exception 'A validade do recorrente vai de hoje a no máximo 90 dias.';
  end if;

  if new.autorizado_por_morador_id is not null
     and (tg_op = 'INSERT' or new.autorizado_por_morador_id is distinct from old.autorizado_por_morador_id)
     and not exists (select 1 from moradores m
                      where m.id = new.autorizado_por_morador_id and m.unidade_id = new.unidade_id) then
    raise exception 'O morador que autorizou não é desta unidade.';
  end if;

  select nome, documento_tipo, documento_numero, menor, foto_caminho into pessoa
    from pessoas_visitantes where id = new.pessoa_id;
  if pessoa.menor or pessoa.foto_caminho is null then
    raise exception 'Recorrente precisa de foto no cadastro. Menor de idade e quem recusou a foto entram pelo registro comum.';
  end if;
  if new.tipo = 'prestador'
     and (pessoa.documento_tipo is null or pessoa.documento_numero is null or pessoa.nome !~ '\S\s+\S') then
    raise exception 'Prestador precisa de nome completo e documento (Regimento, art. 11).';
  end if;
  return new;
end $$;

drop trigger if exists visitantes_recorrentes_regras on visitantes_recorrentes;
create trigger visitantes_recorrentes_regras before insert or update on visitantes_recorrentes
  for each row execute function visitantes_recorrentes_regras();

-- 4. Auditoria (sem nome, porque nao se apaga) e historico de antes e depois, que
-- fica ligado a pessoa e some com ela.
create or replace function recorrente_resumo(r visitantes_recorrentes)
returns text language sql stable set search_path = public as $$
  select case when r.encerrado_em is not null then 'encerrado' else
    coalesce((select identificador from unidades where id = r.unidade_id), 'unidade') || ', ' || r.tipo
    || ', até ' || to_char(r.valido_ate, 'DD/MM/YYYY') || ', autorizado por ' || r.autorizado_por_nome
    || ' (' || replace(r.autorizacao_meio, '_', ' ') || ')' end;
$$;

create or replace function visitantes_recorrentes_apos()
returns trigger language plpgsql security definer set search_path = public as $$
declare
  antes text;
  depois text := recorrente_resumo(new);
  rotulo text;
begin
  if tg_op = 'UPDATE' then
    antes := recorrente_resumo(old);
    if antes is not distinct from depois then
      return null;
    end if;
  end if;
  insert into visitantes_correcoes (pessoa_id, campo, antes, depois, feito_por, feito_por_nome)
  values (new.pessoa_id, 'recorrente', antes, depois, auth.uid(),
          coalesce((select nome from perfis where id = auth.uid()), case when auth.uid() is null then 'fora do painel' end));

  if auth.uid() is null then
    return null;
  end if;
  rotulo := 'Pessoa nº ' || new.pessoa_id || ', '
    || coalesce((select identificador from unidades where id = new.unidade_id), 'unidade');
  insert into auditoria (acao, entidade, entidade_id, descricao)
  values (
    case when tg_op = 'INSERT' then 'registrar'
         when new.encerrado_em is not null then 'cancelar'
         else 'atualizar' end,
    'visitante_recorrente', new.id,
    case when tg_op = 'INSERT' then 'Recorrente cadastrado até ' || to_char(new.valido_ate, 'DD/MM/YYYY') || ': '
         when new.encerrado_em is not null then 'Recorrente encerrado: '
         when new.valido_ate is distinct from old.valido_ate then 'Recorrente renovado até ' || to_char(new.valido_ate, 'DD/MM/YYYY') || ': '
         else 'Recorrente alterado: ' end || rotulo);
  return null;
end $$;

drop trigger if exists visitantes_recorrentes_apos on visitantes_recorrentes;
create trigger visitantes_recorrentes_apos after insert or update on visitantes_recorrentes
  for each row execute function visitantes_recorrentes_apos();

revoke execute on function recorrente_resumo(visitantes_recorrentes), visitantes_recorrentes_apos() from public, anon, authenticated;

-- 5. Entrada pelo recorrente: unidade, tipo e quem liberou vem do cadastro, nao do
-- que o painel mandou. O nome do gatilho importa: roda ANTES de visitas_regras
-- (ordem alfabetica), que entao confere o resto (documento do prestador, autoria, hora).
create or replace function visitas_recorrente()
returns trigger language plpgsql set search_path = public as $$
declare
  r visitantes_recorrentes;
  dia date;
begin
  if current_user <> 'authenticated' then
    return new;
  end if;
  if tg_op = 'UPDATE' then
    new.recorrente_id := old.recorrente_id;
    return new;
  end if;
  if new.recorrente_id is null then
    if new.liberacao_meio = 'recorrente' then
      raise exception 'Escolha o cadastro de recorrente ou informe outro meio de liberação.';
    end if;
    return new;
  end if;

  select * into r from visitantes_recorrentes where id = new.recorrente_id;
  if not found or r.encerrado_em is not null then
    raise exception 'Este cadastro de recorrente foi encerrado. Registre a entrada pelo formulário.';
  end if;
  if r.pessoa_id <> new.pessoa_id then
    raise exception 'O cadastro de recorrente é de outra pessoa.';
  end if;
  dia := (case when new.registro_tardio and new.entrada_em is not null then new.entrada_em else now() end
          at time zone 'America/Maceio')::date;
  if dia > r.valido_ate then
    raise exception 'O cadastro de recorrente venceu em %. Confirme com o morador e renove.', to_char(r.valido_ate, 'DD/MM/YYYY');
  end if;
  if dia < (r.criado_em at time zone 'America/Maceio')::date then
    raise exception 'Esta entrada é anterior ao cadastro de recorrente. Registre pelo formulário.';
  end if;
  if not exists (select 1 from pessoas_visitantes p where p.id = r.pessoa_id and p.foto_caminho is not null) then
    raise exception 'Este recorrente está sem foto. Registre pelo formulário e tire a foto.';
  end if;

  new.unidade_id := r.unidade_id;
  new.tipo := r.tipo;
  new.liberado_por_nome := r.autorizado_por_nome;
  -- So mantem o vinculo se o morador continua na unidade.
  new.liberado_por_morador_id := (select m.id from moradores m
                                   where m.id = r.autorizado_por_morador_id and m.unidade_id = r.unidade_id);
  new.liberacao_meio := 'recorrente';
  new.autorizacao_id := null;
  return new;
end $$;

drop trigger if exists visitas_recorrente on visitas;
create trigger visitas_recorrente before insert or update on visitas
  for each row execute function visitas_recorrente();

-- Mesma funcao de visitas-portaria.sql; so acrescenta recorrente_id ao que nao e
-- acao sobre a visita (a referencia e anulada quando o recorrente antigo e apagado).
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

-- 6. RLS. A portaria cadastra, renova e encerra; ninguem apaga pelo painel.
alter table visitantes_recorrentes enable row level security;
revoke all on visitantes_recorrentes from anon, authenticated;
grant select, insert, update on visitantes_recorrentes to authenticated;
grant select, insert, update, delete on visitantes_recorrentes to service_role;
grant usage, select on sequence visitantes_recorrentes_id_seq to authenticated, service_role;

drop policy if exists visitantes_recorrentes_ler on visitantes_recorrentes;
create policy visitantes_recorrentes_ler on visitantes_recorrentes for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists visitantes_recorrentes_criar on visitantes_recorrentes;
create policy visitantes_recorrentes_criar on visitantes_recorrentes for insert to authenticated
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
drop policy if exists visitantes_recorrentes_alterar on visitantes_recorrentes;
create policy visitantes_recorrentes_alterar on visitantes_recorrentes for update to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));

-- 7. O morador ve quem esta liberado como recorrente na propria unidade, sem foto
-- e sem documento. Para encerrar, fala com a portaria.
create or replace function recorrentes_da_minha_unidade()
returns table (id bigint, nome text, tipo text, valido_ate date, autorizado_por_nome text, criado_em timestamptz)
language sql stable security definer set search_path = public as $$
  select r.id, p.nome, r.tipo, r.valido_ate, r.autorizado_por_nome, r.criado_em
    from visitantes_recorrentes r join pessoas_visitantes p on p.id = r.pessoa_id
   where meu_papel() = 'morador'
     and r.unidade_id = minha_unidade()
     and r.encerrado_em is null
     and r.valido_ate >= (now() at time zone 'America/Maceio')::date
   order by p.nome
   limit 200;
$$;
revoke execute on function recorrentes_da_minha_unidade() from public, anon;
grant execute on function recorrentes_da_minha_unidade() to authenticated;

-- 8. Retencao: mesma funcao de visitas-correcoes.sql, com duas diferencas. A pessoa
-- com recorrente ativo e dentro da validade nao e apagada (as visitas antigas dela
-- saem do mesmo jeito), e o recorrente vencido ou encerrado ha mais de p_dias sai.
create or replace function visitas_aplicar_retencao(p_dias int, p_autorizacoes boolean default false)
returns jsonb language plpgsql security definer set search_path = public as $$
declare
  hoje date := (now() at time zone 'America/Maceio')::date;
  corte timestamptz;
  n_visitas int;
  n_pessoas int;
  n_recorrentes int;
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

  if p_autorizacoes then
    delete from visitantes
     where criado_em < corte and (status <> 'autorizado' or validade_fim < hoje);
    get diagnostics n_autorizacoes = row_count;
  end if;

  return jsonb_build_object('visitas', n_visitas, 'pessoas', n_pessoas,
                            'recorrentes', n_recorrentes, 'autorizacoes', n_autorizacoes);
end $$;
revoke execute on function visitas_aplicar_retencao(int, boolean) from public, anon, authenticated;
grant execute on function visitas_aplicar_retencao(int, boolean) to service_role;

-- A API do Supabase passa a enxergar a tabela nova na hora.
notify pgrst, 'reload schema';

select 'ENTROU TUDO' as resultado,
       (select count(*) from information_schema.tables where table_schema = 'public' and table_name = 'visitantes_recorrentes') as tabela,
       (select count(*) from information_schema.columns where table_schema = 'public' and table_name = 'visitas' and column_name = 'recorrente_id') as coluna,
       (select count(*) from pg_policies where tablename = 'visitantes_recorrentes') as politicas;
