-- Coral Village Residence — Documentos do portal (área do morador logado).
-- Rode DEPOIS de cadastro.sql e politicas.sql.
--
-- Os documentos oficiais (manual, plantas, garantias, atas, comunicados) saem do
-- portal público e passam a ficar num bucket PRIVADO, acessíveis só a quem está
-- autenticado (qualquer papel). A gestão (supervisor/síndico/subsíndico) gerencia.

create table if not exists documentos_portal (
  id         bigserial primary key,
  titulo     text not null,
  categoria  text not null default 'outro'
             check (categoria in ('manual','planta','ata','regimento','garantia','comunicado','outro')),
  caminho    text not null,                  -- path no bucket 'documentos-portal'
  criado_por uuid,
  criado_em  timestamptz not null default now()
);
create index if not exists documentos_portal_categoria_idx on documentos_portal(categoria);

alter table documentos_portal enable row level security;

-- Todo autenticado LÊ a lista; só a gestão gerencia.
drop policy if exists documentos_portal_ler on documentos_portal;
create policy documentos_portal_ler on documentos_portal for select to authenticated using (true);
drop policy if exists documentos_portal_gerir on documentos_portal;
create policy documentos_portal_gerir on documentos_portal for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico'));

-- Bucket privado dos arquivos.
insert into storage.buckets (id, name, public) values ('documentos-portal', 'documentos-portal', false)
  on conflict (id) do nothing;

-- Leitura (URL assinada) por qualquer autenticado; escrita só gestão.
drop policy if exists storage_docs_portal_ler on storage.objects;
create policy storage_docs_portal_ler on storage.objects for select to authenticated
  using (bucket_id = 'documentos-portal');
drop policy if exists storage_docs_portal_gerir on storage.objects;
create policy storage_docs_portal_gerir on storage.objects for all to authenticated
  using (bucket_id = 'documentos-portal' and meu_papel() in ('supervisor','sindico','subsindico'))
  with check (bucket_id = 'documentos-portal' and meu_papel() in ('supervisor','sindico','subsindico'));
