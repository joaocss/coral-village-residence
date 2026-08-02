-- Coral Village Residence — Advertências, multas e documentos do morador.
-- Rode DEPOIS de cadastro.sql e politicas.sql (usa meu_papel()/minha_unidade()).

-- ------------------------------------------------------------------
-- ADVERTÊNCIAS e MULTAS (um registro por ocorrência)
-- ------------------------------------------------------------------
create table if not exists advertencias (
  id            bigserial primary key,
  unidade_id    bigint references unidades(id) on delete set null,
  morador_id    bigint references moradores(id) on delete set null,
  tipo          text not null default 'advertencia' check (tipo in ('advertencia','multa')),
  titulo        text not null,
  descricao     text,
  valor         numeric(10,2),                 -- preenchido quando tipo = multa
  data_ocorrencia date not null default current_date,
  status        text not null default 'aberta' check (status in ('aberta','recorrida','encerrada')),
  notificado_em timestamptz,                   -- quando o e-mail foi enviado
  criado_por    uuid,
  criado_em     timestamptz not null default now()
);
create index if not exists advertencias_unidade_idx on advertencias(unidade_id);
create index if not exists advertencias_morador_idx on advertencias(morador_id);

-- Provas (imagens/vídeos) de cada advertência/multa — arquivos ficam no Storage.
create table if not exists advertencia_provas (
  id             bigserial primary key,
  advertencia_id bigint not null references advertencias(id) on delete cascade,
  caminho        text not null,               -- path no bucket 'provas'
  tipo           text,                        -- imagem | video
  criado_em      timestamptz not null default now()
);
create index if not exists provas_advertencia_idx on advertencia_provas(advertencia_id);

-- ------------------------------------------------------------------
-- DOCUMENTOS anexados ao cadastro do morador (contrato, etc.)
-- ------------------------------------------------------------------
create table if not exists documentos_morador (
  id          bigserial primary key,
  morador_id  bigint references moradores(id) on delete cascade,
  unidade_id  bigint references unidades(id) on delete set null,
  titulo      text not null,
  caminho     text not null,                  -- path no bucket 'docs-morador'
  criado_em   timestamptz not null default now()
);
create index if not exists docs_morador_idx on documentos_morador(morador_id);

-- ------------------------------------------------------------------
-- RLS
-- ------------------------------------------------------------------
alter table advertencias       enable row level security;
alter table advertencia_provas enable row level security;
alter table documentos_morador enable row level security;

-- Gestão (supervisor/síndico/subsíndico) gerencia tudo.
drop policy if exists advertencias_gestor on advertencias;
create policy advertencias_gestor on advertencias for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));
-- Morador vê as advertências da própria unidade.
drop policy if exists advertencias_propria on advertencias;
create policy advertencias_propria on advertencias for select to authenticated
  using (unidade_id = minha_unidade());

drop policy if exists provas_gestor on advertencia_provas;
create policy provas_gestor on advertencia_provas for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

drop policy if exists docs_morador_gestor on documentos_morador;
create policy docs_morador_gestor on documentos_morador for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));
drop policy if exists docs_morador_propria on documentos_morador;
create policy docs_morador_propria on documentos_morador for select to authenticated
  using (unidade_id = minha_unidade());

-- ------------------------------------------------------------------
-- STORAGE (buckets privados p/ provas e documentos do morador)
-- ------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('provas', 'provas', false)
  on conflict (id) do nothing;
insert into storage.buckets (id, name, public) values ('docs-morador', 'docs-morador', false)
  on conflict (id) do nothing;

-- Só a gestão lê/grava nesses buckets.
drop policy if exists storage_gestor_coral on storage.objects;
create policy storage_gestor_coral on storage.objects for all to authenticated
  using (bucket_id in ('provas','docs-morador') and meu_papel() in ('supervisor','sindico','subsindico'))
  with check (bucket_id in ('provas','docs-morador') and meu_papel() in ('supervisor','sindico','subsindico'));
