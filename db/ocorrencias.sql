-- Coral Village Residence — Ocorrências da portaria.
-- Rode DEPOIS de cadastro.sql, politicas.sql e advertencias.sql.
--
-- Portaria registra ocorrências (texto + anexos: imagem/vídeo/áudio/documento),
-- vinculadas a uma UNIDADE (e opcionalmente a um MORADOR). Ficam no histórico da
-- unidade. Quem vê: portaria e gestão (síndico/subsíndico). O MORADOR NÃO vê.

-- 1) Novo papel 'portaria' nos perfis.
alter table perfis drop constraint if exists perfis_papel_check;
alter table perfis add constraint perfis_papel_check
  check (papel in ('morador','gestao','supervisor','subsindico','sindico','portaria'));

-- 2) Ocorrências.
create table if not exists ocorrencias (
  id             bigserial primary key,
  unidade_id     bigint references unidades(id) on delete set null,
  morador_id     bigint references moradores(id) on delete set null,
  titulo         text not null,
  descricao      text,
  categoria      text not null default 'ocorrencia'
                 check (categoria in ('ocorrencia','entrega','visita','reclamacao','manutencao','outro')),
  data_ocorrencia timestamptz not null default now(),
  registrado_por uuid,
  criado_em      timestamptz not null default now()
);
create index if not exists ocorrencias_unidade_idx on ocorrencias(unidade_id);
create index if not exists ocorrencias_morador_idx on ocorrencias(morador_id);

-- 3) Anexos da ocorrência (arquivos ficam no bucket privado 'ocorrencias').
create table if not exists ocorrencia_anexos (
  id            bigserial primary key,
  ocorrencia_id bigint not null references ocorrencias(id) on delete cascade,
  caminho       text not null,               -- path no bucket 'ocorrencias'
  tipo          text,                        -- imagem | video | audio | documento
  nome          text,                        -- nome original do arquivo
  criado_em     timestamptz not null default now()
);
create index if not exists ocorrencia_anexos_idx on ocorrencia_anexos(ocorrencia_id);

-- ------------------------------------------------------------------
-- RLS — portaria + gestão leem/registram; morador NÃO vê; editar/excluir só síndico.
-- ------------------------------------------------------------------
alter table ocorrencias      enable row level security;
alter table ocorrencia_anexos enable row level security;

drop policy if exists ocorrencias_ler on ocorrencias;
create policy ocorrencias_ler on ocorrencias for select to authenticated
  using (meu_papel() in ('portaria','sindico','subsindico'));
drop policy if exists ocorrencias_inserir on ocorrencias;
create policy ocorrencias_inserir on ocorrencias for insert to authenticated
  with check (meu_papel() in ('portaria','sindico','subsindico'));
drop policy if exists ocorrencias_gerir on ocorrencias;
create policy ocorrencias_gerir on ocorrencias for all to authenticated
  using (meu_papel() in ('sindico','subsindico'))
  with check (meu_papel() in ('sindico','subsindico'));

drop policy if exists ocorrencia_anexos_ler on ocorrencia_anexos;
create policy ocorrencia_anexos_ler on ocorrencia_anexos for select to authenticated
  using (meu_papel() in ('portaria','sindico','subsindico'));
drop policy if exists ocorrencia_anexos_inserir on ocorrencia_anexos;
create policy ocorrencia_anexos_inserir on ocorrencia_anexos for insert to authenticated
  with check (meu_papel() in ('portaria','sindico','subsindico'));
drop policy if exists ocorrencia_anexos_gerir on ocorrencia_anexos;
create policy ocorrencia_anexos_gerir on ocorrencia_anexos for all to authenticated
  using (meu_papel() in ('sindico','subsindico'))
  with check (meu_papel() in ('sindico','subsindico'));

-- Portaria precisa ler moradores/unidades para vincular a ocorrência.
-- (unidades já são legíveis por todo autenticado; falta liberar moradores.)
drop policy if exists moradores_portaria_ler on moradores;
create policy moradores_portaria_ler on moradores for select to authenticated
  using (meu_papel() = 'portaria');

-- ------------------------------------------------------------------
-- STORAGE (bucket privado dos anexos de ocorrência)
-- ------------------------------------------------------------------
insert into storage.buckets (id, name, public) values ('ocorrencias', 'ocorrencias', false)
  on conflict (id) do nothing;

drop policy if exists storage_ocorrencias on storage.objects;
create policy storage_ocorrencias on storage.objects for all to authenticated
  using (bucket_id = 'ocorrencias' and meu_papel() in ('portaria','sindico','subsindico'))
  with check (bucket_id = 'ocorrencias' and meu_papel() in ('portaria','sindico','subsindico'));
