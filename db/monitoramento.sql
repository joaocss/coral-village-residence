-- Monitoramento do Coral Assist e dos acessos ao portal.
-- Registra cada pergunta feita à IA (em qualquer canal) e cada acesso ao
-- sistema, para o dashboard da gestão (aba "Monitoramento" no painel).
--
-- Privacidade: RLS LIGADO e SEM policy = só a service key (Worker) lê/escreve.
-- Nada do conteúdo (perguntas/respostas) vaza para o navegador do morador.
-- A leitura do dashboard passa pelo Worker gated (síndico/subsíndico/gestão),
-- que chama a função monitor_resumo() com a service key.

-- ------------------------------------------------------------------
-- Tabela: perguntas feitas à IA (todos os canais)
-- ------------------------------------------------------------------
create table if not exists monitor_perguntas (
  id           bigint generated always as identity primary key,
  criado_em    timestamptz not null default now(),
  canal        text        not null,             -- 'publico' | 'contratos' | 'base-ia' | 'whatsapp'
  papel        text,                             -- papel do usuário logado (null quando anônimo)
  usuario_id   uuid,                             -- auth.uid quando logado
  pergunta     text        not null,
  resposta     text,                             -- resposta da IA em texto (null quando não respondeu)
  respondida   boolean     not null default false, -- true = a IA encontrou/respondeu
  fonte        text,                             -- documento(s) citado(s)
  erro         text                              -- preenchido se houve falha técnica
);
create index if not exists idx_monitor_perguntas_criado on monitor_perguntas (criado_em);
create index if not exists idx_monitor_perguntas_canal  on monitor_perguntas (canal);
create index if not exists idx_monitor_perguntas_papel  on monitor_perguntas (papel);

-- ------------------------------------------------------------------
-- Tabela: acessos ao sistema (uma vez por sessão do navegador)
-- ------------------------------------------------------------------
create table if not exists monitor_acessos (
  id          bigint generated always as identity primary key,
  criado_em   timestamptz not null default now(),
  usuario_id  uuid        not null,
  papel       text,
  nome        text
);
create index if not exists idx_monitor_acessos_criado  on monitor_acessos (criado_em);
create index if not exists idx_monitor_acessos_usuario on monitor_acessos (usuario_id);

-- ------------------------------------------------------------------
-- RLS: liga sem policy => só service key acessa (fecha para o cliente)
-- ------------------------------------------------------------------
alter table monitor_perguntas enable row level security;
alter table monitor_acessos   enable row level security;

-- ------------------------------------------------------------------
-- Função de agregação para o dashboard.
-- Recebe intervalo [p_de, p_ate) e filtros opcionais de papel e canal.
-- Devolve um JSON com KPIs, séries por dia e recortes por canal/papel,
-- além das últimas 200 perguntas. SECURITY DEFINER para ler as tabelas
-- (que têm RLS); execução revogada de anon/authenticated (só o Worker,
-- via service key, chama esta função).
-- ------------------------------------------------------------------
create or replace function monitor_resumo(
  p_de    timestamptz,
  p_ate   timestamptz,
  p_papel text default null,
  p_canal text default null
)
returns json
language sql
security definer
set search_path = public
as $$
  with pf as (
    select * from monitor_perguntas
    where criado_em >= p_de and criado_em < p_ate
      and (p_papel is null or coalesce(papel, 'anonimo') = p_papel)
      and (p_canal is null or canal = p_canal)
  ),
  af as (
    select * from monitor_acessos
    where criado_em >= p_de and criado_em < p_ate
      and (p_papel is null or coalesce(papel, 'anonimo') = p_papel)
  )
  select json_build_object(
    'total_perguntas',  (select count(*) from pf),
    'respondidas',      (select count(*) from pf where respondida),
    'nao_respondidas',  (select count(*) from pf where not respondida),
    'total_acessos',    (select count(*) from af),
    'usuarios_unicos',  (select count(distinct usuario_id) from af),
    'por_dia', (
      select coalesce(json_agg(r order by r.dia), '[]'::json) from (
        select date_trunc('day', criado_em)::date as dia,
               count(*)                              as perguntas,
               count(*) filter (where respondida)    as respondidas,
               count(*) filter (where not respondida) as nao_respondidas
        from pf group by 1
      ) r
    ),
    'acessos_por_dia', (
      select coalesce(json_agg(r order by r.dia), '[]'::json) from (
        select date_trunc('day', criado_em)::date as dia,
               count(*)                    as acessos,
               count(distinct usuario_id)  as usuarios
        from af group by 1
      ) r
    ),
    'por_canal', (
      select coalesce(json_agg(r order by r.total desc), '[]'::json) from (
        select canal,
               count(*)                           as total,
               count(*) filter (where respondida) as respondidas
        from pf group by 1
      ) r
    ),
    'por_papel', (
      select coalesce(json_agg(r order by r.total desc), '[]'::json) from (
        select coalesce(papel, 'anonimo') as papel, count(*) as total
        from pf group by 1
      ) r
    ),
    'recentes', (
      select coalesce(json_agg(r order by r.criado_em desc), '[]'::json) from (
        select criado_em, canal, coalesce(papel, 'anonimo') as papel,
               pergunta, resposta, respondida, fonte
        from pf order by criado_em desc limit 200
      ) r
    )
  );
$$;

revoke all on function monitor_resumo(timestamptz, timestamptz, text, text) from public, anon, authenticated;
