-- Coral Village Residence — Mural + enquetes/votações + achados e perdidos.
-- Rode DEPOIS de cadastro.sql, politicas.sql e modulos-e-papeis.sql.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('mural', 'Mural e enquetes', 'Mural de avisos, enquetes/votações e achados e perdidos', 120, true)
on conflict (chave) do nothing;

-- ------------------------------------------------------------------
-- MURAL
-- ------------------------------------------------------------------
create table if not exists mural_posts (
  id         bigserial primary key,
  titulo     text not null,
  corpo      text not null,
  fixado     boolean not null default false,
  autor_nome text,
  criado_por uuid,
  criado_em  timestamptz not null default now()
);
alter table mural_posts enable row level security;
drop policy if exists mural_ler on mural_posts;
create policy mural_ler on mural_posts for select to authenticated using (true);
drop policy if exists mural_gerir on mural_posts;
create policy mural_gerir on mural_posts for all to authenticated
  using (meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('administradora','supervisor','sindico','subsindico'));

-- ------------------------------------------------------------------
-- ENQUETES / VOTAÇÕES
-- ------------------------------------------------------------------
create table if not exists enquetes (
  id         bigserial primary key,
  titulo     text not null,
  descricao  text,
  encerrada  boolean not null default false,
  criado_por uuid,
  criado_em  timestamptz not null default now()
);
create table if not exists enquete_opcoes (
  id         bigserial primary key,
  enquete_id bigint not null references enquetes(id) on delete cascade,
  texto      text not null
);
create index if not exists enquete_opcoes_idx on enquete_opcoes(enquete_id);
create table if not exists enquete_votos (
  id         bigserial primary key,
  enquete_id bigint not null references enquetes(id) on delete cascade,
  opcao_id   bigint not null references enquete_opcoes(id) on delete cascade,
  usuario_id uuid not null,
  criado_em  timestamptz not null default now(),
  unique (enquete_id, usuario_id)               -- um voto por pessoa por enquete
);
create index if not exists enquete_votos_idx on enquete_votos(enquete_id);

alter table enquetes       enable row level security;
alter table enquete_opcoes enable row level security;
alter table enquete_votos  enable row level security;

drop policy if exists enquetes_ler on enquetes;
create policy enquetes_ler on enquetes for select to authenticated using (true);
drop policy if exists enquetes_gerir on enquetes;
create policy enquetes_gerir on enquetes for all to authenticated
  using (meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('administradora','supervisor','sindico','subsindico'));

drop policy if exists opcoes_ler on enquete_opcoes;
create policy opcoes_ler on enquete_opcoes for select to authenticated using (true);
drop policy if exists opcoes_gerir on enquete_opcoes;
create policy opcoes_gerir on enquete_opcoes for all to authenticated
  using (meu_papel() in ('administradora','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('administradora','supervisor','sindico','subsindico'));

-- Votos: qualquer autenticado lê (para apurar) e vota o PRÓPRIO voto.
drop policy if exists votos_ler on enquete_votos;
create policy votos_ler on enquete_votos for select to authenticated using (true);
drop policy if exists votos_inserir on enquete_votos;
create policy votos_inserir on enquete_votos for insert to authenticated
  with check (usuario_id = auth.uid());

-- ------------------------------------------------------------------
-- ACHADOS E PERDIDOS (Objetos)
-- ------------------------------------------------------------------
create table if not exists objetos_perdidos (
  id               bigserial primary key,
  descricao        text not null,
  local_encontrado text,
  foto_caminho     text,                        -- URL pública
  status           text not null default 'guardado'
                   check (status in ('guardado','entregue')),
  entregue_para    text,
  registrado_por   uuid,
  criado_em        timestamptz not null default now()
);
alter table objetos_perdidos enable row level security;
drop policy if exists objetos_ler on objetos_perdidos;
create policy objetos_ler on objetos_perdidos for select to authenticated using (true);
drop policy if exists objetos_gerir on objetos_perdidos;
create policy objetos_gerir on objetos_perdidos for all to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico'));

-- Bucket público das fotos de achados e perdidos.
insert into storage.buckets (id, name, public) values ('comunidade', 'comunidade', true)
  on conflict (id) do nothing;
drop policy if exists storage_comunidade_ler on storage.objects;
create policy storage_comunidade_ler on storage.objects for select using (bucket_id = 'comunidade');
drop policy if exists storage_comunidade_gerir on storage.objects;
create policy storage_comunidade_gerir on storage.objects for all to authenticated
  using (bucket_id = 'comunidade' and meu_papel() in ('portaria','supervisor','sindico','subsindico'))
  with check (bucket_id = 'comunidade' and meu_papel() in ('portaria','supervisor','sindico','subsindico'));
