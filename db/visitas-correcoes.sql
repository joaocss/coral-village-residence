-- Coral Village Residence — Histórico das correções no registro de visitantes.
-- Rode DEPOIS de db/visitas-portaria.sql. Pode rodar mais de uma vez.
--
-- A auditoria diz quem mexeu e quando, mas nao se apaga e por isso nao leva dado
-- do visitante. O valor anterior e o novo ficam aqui, ligados a pessoa: somem
-- junto com ela, na exclusao e na retencao de 90 dias.

create table if not exists visitantes_correcoes (
  id             bigserial primary key,
  pessoa_id      bigint not null references pessoas_visitantes(id) on delete cascade,
  visita_id      bigint references visitas(id) on delete cascade,  -- nulo: correcao do cadastro
  campo          text not null,
  antes          text,
  depois         text,
  feito_por      uuid,
  feito_por_nome text,
  feito_em       timestamptz not null default now()
);
create index if not exists visitantes_correcoes_pessoa_idx on visitantes_correcoes(pessoa_id, feito_em desc);
create index if not exists visitantes_correcoes_visita_idx on visitantes_correcoes(visita_id);

-- So a sindicancia le. Ninguem grava direto: quem escreve sao os gatilhos abaixo.
alter table visitantes_correcoes enable row level security;
revoke all on visitantes_correcoes from anon, authenticated, service_role;
grant select on visitantes_correcoes to authenticated, service_role;
drop policy if exists visitantes_correcoes_ler on visitantes_correcoes;
create policy visitantes_correcoes_ler on visitantes_correcoes for select to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'));

create or replace function hora_de_aracaju(p_quando timestamptz)
returns text language sql stable set search_path = public as $$
  select to_char(p_quando at time zone 'America/Maceio', 'DD/MM/YYYY HH24:MI');
$$;

-- Visita: registrar a primeira saida e rotina, nao correcao.
create or replace function visitas_guardar_correcao()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into visitantes_correcoes (pessoa_id, visita_id, campo, antes, depois, feito_por, feito_por_nome)
  select new.pessoa_id, new.id, c.campo, c.antes, c.depois, auth.uid(),
         coalesce((select nome from perfis where id = auth.uid()), case when auth.uid() is null then 'fora do painel' end)
    from (values
      ('pessoa', 'nº ' || old.pessoa_id, 'nº ' || new.pessoa_id),
      ('unidade', coalesce((select identificador from unidades where id = old.unidade_id), 'Condomínio'),
                  coalesce((select identificador from unidades where id = new.unidade_id), 'Condomínio')),
      ('tipo', old.tipo, new.tipo),
      ('liberado_por', old.liberado_por_nome, new.liberado_por_nome),
      ('liberacao_meio', old.liberacao_meio, new.liberacao_meio),
      ('acompanhantes', old.acompanhantes::text, new.acompanhantes::text),
      ('documento_conferido', case when old.documento_conferido then 'sim' else 'não' end,
                              case when new.documento_conferido then 'sim' else 'não' end),
      ('observacao', old.observacao, new.observacao),
      ('entrada', hora_de_aracaju(old.entrada_em), hora_de_aracaju(new.entrada_em)),
      ('saida', hora_de_aracaju(old.saida_em),
                case when old.saida_em is not null then hora_de_aracaju(new.saida_em) end)
    ) as c(campo, antes, depois)
   where c.antes is distinct from c.depois;
  return null;
end $$;

drop trigger if exists visitas_guardar_correcao on visitas;
create trigger visitas_guardar_correcao after update on visitas
  for each row execute function visitas_guardar_correcao();

-- Cadastro da pessoa. Da foto fica so a troca: o arquivo antigo e apagado.
create or replace function pessoas_visitantes_guardar_correcao()
returns trigger language plpgsql security definer set search_path = public as $$
begin
  insert into visitantes_correcoes (pessoa_id, campo, antes, depois, feito_por, feito_por_nome)
  select new.id, c.campo, c.antes, c.depois, auth.uid(),
         coalesce((select nome from perfis where id = auth.uid()), case when auth.uid() is null then 'fora do painel' end)
    from (values
      ('nome', old.nome, new.nome),
      ('documento', upper(old.documento_tipo) || ' ' || old.documento_numero, upper(new.documento_tipo) || ' ' || new.documento_numero),
      ('foto', case when old.foto_caminho is null then 'sem foto' else 'foto anterior' end,
               case when new.foto_caminho is null then 'sem foto'
                    when new.foto_caminho is not distinct from old.foto_caminho then 'foto anterior'
                    else 'foto nova' end),
      ('menor', case when old.menor then 'sim' else 'não' end, case when new.menor then 'sim' else 'não' end),
      ('observacao', old.observacao, new.observacao),
      ('preservar_ate', to_char(old.preservar_ate, 'DD/MM/YYYY'), to_char(new.preservar_ate, 'DD/MM/YYYY'))
    ) as c(campo, antes, depois)
   where c.antes is distinct from c.depois;

  -- De menor de idade nao se guarda documento, nem no historico.
  if new.menor then
    update visitantes_correcoes
       set antes = case when antes is not null then 'apagado' end,
           depois = case when depois is not null then 'apagado' end
     where pessoa_id = new.id and campo = 'documento';
  end if;
  return null;
end $$;

drop trigger if exists pessoas_visitantes_guardar_correcao on pessoas_visitantes;
create trigger pessoas_visitantes_guardar_correcao after update on pessoas_visitantes
  for each row execute function pessoas_visitantes_guardar_correcao();

revoke execute on function hora_de_aracaju(timestamptz), visitas_guardar_correcao(),
  pessoas_visitantes_guardar_correcao() from public, anon, authenticated;

-- Retencao: mesma funcao de visitas-portaria.sql, mais as correcoes antigas de
-- quem continua vindo (as demais saem em cascata com a visita ou a pessoa).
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

  delete from visitantes_correcoes c using pessoas_visitantes p
   where p.id = c.pessoa_id and c.feito_em < corte
     and (p.preservar_ate is null or p.preservar_ate < hoje);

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

-- A API do Supabase passa a enxergar a tabela nova na hora.
notify pgrst, 'reload schema';
