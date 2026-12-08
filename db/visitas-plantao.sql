-- Coral Village Residence — Conferência de visitantes na troca de plantão.
-- Rode DEPOIS de db/visitas-portaria.sql e db/visitas-correcoes.sql. Pode rodar mais de uma vez.
--
-- A portaria trabalha das 6h as 18h e das 18h as 6h. A cada troca, quem entrou antes
-- e nao tem saida precisa ser conferido: continua dentro ou ja saiu sem registro.

create table if not exists visitas_conferencias (
  id                 bigserial primary key,
  visita_id          bigint not null references visitas(id) on delete cascade,
  plantao_em         timestamptz not null,       -- inicio do plantao que recebe
  resultado          text not null check (resultado in ('dentro','saiu')),
  conferido_por      uuid,
  conferido_por_nome text,
  conferido_em       timestamptz not null default now()
);
create index if not exists visitas_conferencias_visita_idx on visitas_conferencias(visita_id, plantao_em);

-- Ninguem grava direto: so a funcao conferir_visita().
alter table visitas_conferencias enable row level security;
revoke all on visitas_conferencias from anon, authenticated, service_role;
grant select on visitas_conferencias to authenticated, service_role;
drop policy if exists visitas_conferencias_ler on visitas_conferencias;
create policy visitas_conferencias_ler on visitas_conferencias for select to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));

-- Plantao que esta sendo conferido. A conferencia abre 30 minutos antes da troca,
-- para quem esta saindo poder fazer. Mudou a escala: e aqui e nos crons do wrangler.jsonc.
create or replace function plantao_da_conferencia(p_quando timestamptz default now())
returns timestamptz language sql stable set search_path = public as $$
  select (date_trunc('day', x.l) + case when extract(hour from x.l) < 12 then interval '6 hours' else interval '18 hours' end)
         at time zone 'America/Maceio'
    from (select (p_quando + interval '30 minutes') at time zone 'America/Maceio' - interval '6 hours' as l) x;
$$;

-- O que falta conferir. Antes da troca, quem acabou de entrar ainda nao conta.
create or replace function visitas_a_conferir(p_quando timestamptz default now())
returns jsonb language sql stable set search_path = public as $$
  select jsonb_build_object('plantao_em', p.em, 'visitas', coalesce((
           select jsonb_agg(v.id order by v.entrada_em)
             from visitas v
            where v.saida_em is null
              and v.entrada_em < case when p_quando < p.em then p.em - interval '30 minutes' else p.em end
              and not exists (select 1 from visitas_conferencias c where c.visita_id = v.id and c.plantao_em = p.em)
         ), '[]'::jsonb))
    from (select plantao_da_conferencia(p_quando) as em) p;
$$;

-- 'saiu' registra a saida com a hora da conferencia: a hora real ninguem viu.
create or replace function conferir_visita(p_visita bigint, p_resultado text)
returns text language plpgsql security definer set search_path = public as $$
declare
  v visitas;
  em timestamptz := plantao_da_conferencia();
  nome_login text;
begin
  if coalesce(meu_papel(), '') not in ('portaria','supervisor','sindico','subsindico','superadmin') then
    raise exception 'Sem permissão para conferir visitantes.' using errcode = '42501';
  end if;
  if p_resultado is null or p_resultado not in ('dentro','saiu') then
    raise exception 'Resultado inválido.';
  end if;
  -- A trava evita dois aparelhos conferindo a mesma visita.
  select * into v from visitas where id = p_visita for update;
  if not found then
    raise exception 'Visita não encontrada.';
  end if;
  if v.saida_em is not null then
    return 'ja_saiu';
  end if;
  if p_resultado = 'dentro'
     and exists (select 1 from visitas_conferencias where visita_id = v.id and plantao_em = em and resultado = 'dentro') then
    return 'ja_conferida';
  end if;

  select nome into nome_login from perfis where id = auth.uid();
  insert into visitas_conferencias (visita_id, plantao_em, resultado, conferido_por, conferido_por_nome)
  values (v.id, em, p_resultado, auth.uid(), nome_login);
  insert into auditoria (acao, entidade, entidade_id, descricao)
  values ('confirmar', 'visita', v.id,
    'Conferência do plantão das ' || to_char(em at time zone 'America/Maceio', 'FMHH24"h de "DD/MM')
    || case when p_resultado = 'dentro' then ', continua dentro: ' else ', já tinha saído: ' end
    || 'Pessoa nº ' || v.pessoa_id || ', ' || coalesce((select identificador from unidades where id = v.unidade_id), 'condomínio'));
  if p_resultado = 'saiu' then
    update visitas set saida_em = now(), saida_registrada_por = auth.uid(), saida_registrada_por_nome = nome_login
     where id = v.id;
  end if;
  return 'ok';
end $$;

revoke execute on function plantao_da_conferencia(timestamptz), visitas_a_conferir(timestamptz), conferir_visita(bigint, text) from public, anon;
grant execute on function plantao_da_conferencia(timestamptz), visitas_a_conferir(timestamptz) to authenticated, service_role;
grant execute on function conferir_visita(bigint, text) to authenticated;

-- A API do Supabase passa a enxergar a tabela nova na hora.
notify pgrst, 'reload schema';
