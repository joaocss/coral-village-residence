-- Coral Village Residence — Refinos das ocorrências (status + autor).
-- Incremental: rode DEPOIS de db/ocorrencias.sql. Não recria nada.

-- Status: aberta -> tratando -> fechada.
alter table ocorrencias add column if not exists status text not null default 'aberta';
alter table ocorrencias drop constraint if exists ocorrencias_status_check;
alter table ocorrencias add constraint ocorrencias_status_check
  check (status in ('aberta','tratando','fechada'));

-- Autor denormalizado (quem registrou — ex.: funcionário da portaria).
alter table ocorrencias add column if not exists registrado_por_nome text;
alter table ocorrencias add column if not exists registrado_por_papel text;
