-- Coral Village Residence — Perfil administradora (comunicados + documentos por alcance).
-- Rode DEPOIS de cadastro.sql, politicas.sql, documentos-portal.sql e modulos-e-papeis.sql.
--
-- A administradora envia COMUNICADOS e disponibiliza DOCUMENTOS com alcance:
--   'todos'        -> todos os moradores
--   'sindico'      -> apenas o síndico/subsíndico
--   'selecionados' -> apenas as unidades escolhidas
-- O alcance por unidade usa minha_unidade() (o morador pertence a uma unidade).

-- ==================================================================
-- COMUNICADOS
-- ==================================================================
create table if not exists comunicados (
  id         bigserial primary key,
  titulo     text not null,
  corpo      text not null,
  alcance    text not null default 'todos'
             check (alcance in ('todos','sindico','selecionados')),
  criado_por uuid,
  criado_em  timestamptz not null default now()
);

create table if not exists comunicado_alvos (
  id            bigserial primary key,
  comunicado_id bigint not null references comunicados(id) on delete cascade,
  unidade_id    bigint not null references unidades(id) on delete cascade
);
create index if not exists comunicado_alvos_idx on comunicado_alvos(comunicado_id);

alter table comunicados     enable row level security;
alter table comunicado_alvos enable row level security;

-- Administradora e síndico gerenciam.
drop policy if exists comunicados_gerir on comunicados;
create policy comunicados_gerir on comunicados for all to authenticated
  using (meu_papel() in ('administradora','sindico','subsindico'))
  with check (meu_papel() in ('administradora','sindico','subsindico'));

-- Leitura: gestão vê tudo; morador vê os de alcance 'todos' e os 'selecionados'
-- que incluem a sua unidade. Os de alcance 'sindico' só a gestão vê.
drop policy if exists comunicados_ler on comunicados;
create policy comunicados_ler on comunicados for select to authenticated using (
  meu_papel() in ('administradora','sindico','subsindico')
  or alcance = 'todos'
  or (alcance = 'selecionados' and exists (
        select 1 from comunicado_alvos a
        where a.comunicado_id = comunicados.id and a.unidade_id = minha_unidade()))
);

drop policy if exists comunicado_alvos_gerir on comunicado_alvos;
create policy comunicado_alvos_gerir on comunicado_alvos for all to authenticated
  using (meu_papel() in ('administradora','sindico','subsindico'))
  with check (meu_papel() in ('administradora','sindico','subsindico'));
drop policy if exists comunicado_alvos_ler on comunicado_alvos;
create policy comunicado_alvos_ler on comunicado_alvos for select to authenticated using (true);

-- ==================================================================
-- DOCUMENTOS POR ALCANCE (estende documentos_portal)
-- ==================================================================
-- Documentos já existentes ficam com alcance 'todos' (comportamento atual).
alter table documentos_portal add column if not exists alcance text not null default 'todos';
alter table documentos_portal drop constraint if exists documentos_portal_alcance_check;
alter table documentos_portal add constraint documentos_portal_alcance_check
  check (alcance in ('todos','sindico','selecionados'));

create table if not exists documento_portal_alvos (
  id           bigserial primary key,
  documento_id bigint not null references documentos_portal(id) on delete cascade,
  unidade_id   bigint not null references unidades(id) on delete cascade
);
create index if not exists documento_portal_alvos_idx on documento_portal_alvos(documento_id);

alter table documento_portal_alvos enable row level security;
drop policy if exists documento_portal_alvos_gerir on documento_portal_alvos;
create policy documento_portal_alvos_gerir on documento_portal_alvos for all to authenticated
  using (meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('administradora','supervisor','sindico','subsindico'));
drop policy if exists documento_portal_alvos_ler on documento_portal_alvos;
create policy documento_portal_alvos_ler on documento_portal_alvos for select to authenticated using (true);

-- Reescreve a leitura de documentos_portal para respeitar o alcance.
-- (a administradora também gerencia documentos, além de supervisor/síndico.)
drop policy if exists documentos_portal_ler on documentos_portal;
create policy documentos_portal_ler on documentos_portal for select to authenticated using (
  meu_papel() in ('administradora','supervisor','sindico','subsindico')
  or alcance = 'todos'
  or (alcance = 'selecionados' and exists (
        select 1 from documento_portal_alvos a
        where a.documento_id = documentos_portal.id and a.unidade_id = minha_unidade()))
);
drop policy if exists documentos_portal_gerir on documentos_portal;
create policy documentos_portal_gerir on documentos_portal for all to authenticated
  using (meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('administradora','supervisor','sindico','subsindico'));

-- A administradora também gerencia os arquivos no bucket 'documentos-portal'.
drop policy if exists storage_docs_portal_gerir on storage.objects;
create policy storage_docs_portal_gerir on storage.objects for all to authenticated
  using (bucket_id = 'documentos-portal' and meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (bucket_id = 'documentos-portal' and meu_papel() in ('administradora','supervisor','sindico','subsindico'));
