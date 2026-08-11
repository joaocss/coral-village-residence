-- Modulo de VEICULOS: cadastro de veiculos vinculados a unidade + morador, com
-- leitura de placa por IA (visao) e busca do dono pela foto da placa.
-- Segue o padrao dos demais modulos (ex.: db/portaria.sql):
--   - morador GERENCIA os veiculos da PROPRIA unidade (self-service);
--   - portaria + gestao (supervisor/sindico/subsindico) + superadmin gerenciam
--     TUDO e fazem a busca do dono pela placa.
-- Idempotente: pode rodar mais de uma vez sem erro.

-- 1) Registra o modulo no liga/desliga (aparece sozinho em /admin-sistema).
insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('veiculos', 'Veiculos', 'Cadastro de veiculos por unidade com leitura de placa por IA', 140, true)
on conflict (chave) do nothing;

-- 2) Tabela de veiculos.
create table if not exists veiculos (
  id           bigserial primary key,
  unidade_id   bigint not null references unidades(id) on delete cascade,
  morador_id   bigint references moradores(id) on delete set null,
  placa        text not null,
  marca        text,
  modelo       text,
  cor          text,
  ano          int,
  tipo         text not null default 'carro' check (tipo in ('carro','moto','caminhonete','van','outro')),
  observacao   text,
  criado_por   uuid,
  criado_em    timestamptz not null default now()
);

-- Placa unica no condominio (ignora caixa e pontuacao): um carro = um registro.
create unique index if not exists veiculos_placa_uidx
  on veiculos (upper(regexp_replace(placa, '[^A-Za-z0-9]', '', 'g')));
create index if not exists veiculos_unidade_idx on veiculos(unidade_id);
create index if not exists veiculos_morador_idx on veiculos(morador_id);

-- 3) RLS.
alter table veiculos enable row level security;

-- Morador ve e gerencia os veiculos da PROPRIA unidade (self-service).
drop policy if exists veiculos_morador on veiculos;
create policy veiculos_morador on veiculos for all to authenticated
  using (unidade_id = minha_unidade())
  with check (unidade_id = minha_unidade());

-- Portaria + gestao + superadmin gerenciam TUDO (inclui a busca do dono pela placa).
drop policy if exists veiculos_gestao on veiculos;
create policy veiculos_gestao on veiculos for all to authenticated
  using (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'))
  with check (meu_papel() in ('portaria','supervisor','sindico','subsindico','superadmin'));
