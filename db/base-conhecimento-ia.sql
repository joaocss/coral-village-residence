-- Coral Village Residence — Base de Conhecimento (IA) com ingestao INCREMENTAL.
-- Rode DEPOIS de rag/schema.sql (que cria a extensao `vector`).
--
-- Aplica a premissa do repo rag-ingestao-incremental:
--   P1 Idempotencia .......... reupload do MESMO arquivo nao gasta API (hash do binario)
--   P2 Incrementalidade ...... troca de versao so re-embeda os trechos que mudaram (hash do trecho)
--   P3 Publicacao atomica ..... a base nunca fica meio-antiga/meio-nova (ponteiro id_versao_ativa)
--   P7 Reversibilidade ........ exclusao logica (some do retrieval, continua auditavel)
--
-- Tres entidades separadas (o que viabiliza P2 e P3):
--   ia_documentos  -> identidade logica ("Regimento 2024"), estavel no tempo
--   ia_versoes     -> cada upload de arquivo para aquele documento; so uma fica ATIVA
--   ia_trechos     -> os chunks vetorizados, sempre presos a uma versao
--
-- Acesso: SO a service key (Worker) enxerga. RLS ligado sem policy = navegador nao le nada
-- direto via /rest/v1. O chat publico (/api/chat) e o de contratos nao tocam estas tabelas.

-- 1) Identidade logica do documento -----------------------------------------
create table if not exists ia_documentos (
  id               bigserial primary key,
  titulo           text        not null,
  categoria        text        not null default 'geral',
  id_versao_ativa  bigint,                        -- FK adiada (ver adiante)
  excluido_em      timestamptz,                   -- exclusao logica (P7)
  criado_em        timestamptz not null default now()
);

-- Um titulo so identifica um documento "vivo": permite o fluxo "substituir arquivo".
create unique index if not exists ia_documentos_titulo_uk
  on ia_documentos (lower(titulo)) where excluido_em is null;

-- 2) Cada upload gera uma versao ---------------------------------------------
create table if not exists ia_versoes (
  id             bigserial primary key,
  documento_id   bigint      not null references ia_documentos(id) on delete cascade,
  numero         int         not null,
  nome_arquivo   text        not null,
  hash_arquivo   text        not null,            -- sha256 do binario (P1)
  status         text        not null default 'pendente',
    -- pendente | ativo | substituido | falhou | duplicado
  qtd_trechos    int         not null default 0,
  reaproveitados int         not null default 0,  -- trechos com embedding reusado (P2)
  criado_em      timestamptz not null default now(),
  unique (documento_id, numero),
  unique (documento_id, hash_arquivo)             -- bloqueia reupload identico (P1)
);

-- No maximo UMA versao ativa por documento.
create unique index if not exists ia_uma_versao_ativa
  on ia_versoes (documento_id) where status = 'ativo';

-- FK adiada: id_versao_ativa aponta para a versao vigente (troca atomica em P3).
do $$ begin
  alter table ia_documentos
    add constraint ia_fk_versao_ativa
    foreign key (id_versao_ativa) references ia_versoes(id)
    deferrable initially deferred;
exception when duplicate_object then null; end $$;

-- 3) Trechos vetorizados -----------------------------------------------------
create table if not exists ia_trechos (
  id             bigserial primary key,
  documento_id   bigint      not null references ia_documentos(id) on delete cascade,
  versao_id      bigint      not null references ia_versoes(id) on delete cascade,
  indice         int         not null,            -- ordem dentro do documento
  conteudo       text        not null,
  hash_conteudo  text        not null,            -- sha256 do texto normalizado (P2)
  fonte          text        not null,            -- rotulo citavel na resposta
  embedding      vector(1536) not null,           -- text-embedding-3-small
  criado_em      timestamptz not null default now(),
  unique (versao_id, indice)
);

create index if not exists ia_trechos_hash_idx   on ia_trechos (documento_id, hash_conteudo);
create index if not exists ia_trechos_versao_idx on ia_trechos (versao_id);
-- Corpus pequeno: busca exata e instantanea e precisa (mesma decisao do schema.sql).

-- 4) TRAVA DE ACESSO: so a service key enxerga -------------------------------
alter table ia_documentos enable row level security;
alter table ia_versoes    enable row level security;
alter table ia_trechos    enable row level security;
-- (propositalmente sem create policy.)

-- 5) Busca: SO a versao vigente, respeitando exclusao logica (P3 + P7) -------
create or replace function ia_buscar_trechos(
  consulta_embedding  vector(1536),
  qtd                 int default 6,
  limite_similaridade float default 0.2,
  filtro_documentos   bigint[] default null       -- opcional: restringe a alguns documentos
)
returns table (
  id           bigint,
  conteudo     text,
  fonte        text,
  documento_id bigint,
  similaridade float
)
language sql stable
as $$
  select t.id, t.conteudo, t.fonte, t.documento_id,
         1 - (t.embedding <=> consulta_embedding) as similaridade
    from ia_trechos t
    join ia_documentos d on d.id = t.documento_id
   where t.versao_id = d.id_versao_ativa          -- so a versao vigente (P3)
     and d.excluido_em is null                    -- respeita exclusao logica (P7)
     and (filtro_documentos is null or t.documento_id = any(filtro_documentos))
     and 1 - (t.embedding <=> consulta_embedding) > limite_similaridade
   order by t.embedding <=> consulta_embedding
   limit qtd;
$$;

-- 6) Publicacao atomica: ativa a nova versao e desativa a anterior (P3) ------
create or replace function ia_publicar_versao(p_versao_id bigint)
returns void
language plpgsql
as $$
declare
  v_documento bigint;
  v_anterior  bigint;
begin
  select documento_id into v_documento from ia_versoes where id = p_versao_id;
  select id_versao_ativa into v_anterior from ia_documentos where id = v_documento for update;

  if v_anterior is not null and v_anterior <> p_versao_id then
    update ia_versoes set status = 'substituido' where id = v_anterior;
  end if;

  update ia_versoes    set status = 'ativo'           where id = p_versao_id;
  update ia_documentos set id_versao_ativa = p_versao_id where id = v_documento;
end;
$$;

-- 7) Limpeza opcional: apaga os TRECHOS de versoes antigas (mantem N ultimas),
--    preservando as linhas de ia_versoes para auditoria. Rode manualmente ou por cron.
create or replace function ia_limpar_versoes_antigas(p_manter int default 3)
returns int
language plpgsql
as $$
declare
  v_apagados int;
begin
  with ranqueadas as (
    select id,
           row_number() over (partition by documento_id order by numero desc) as pos
      from ia_versoes
     where status = 'substituido'
  )
  delete from ia_trechos t
   using ranqueadas r
   where t.versao_id = r.id and r.pos >= p_manter;
  get diagnostics v_apagados = row_count;
  return v_apagados;
end;
$$;
