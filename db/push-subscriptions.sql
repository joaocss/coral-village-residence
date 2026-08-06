-- Coral Village Residence — Inscrições de PUSH (PWA etapa 2 / Web Push).
-- Rode DEPOIS de modulos-e-papeis.sql. Guarda as assinaturas do navegador para o
-- Worker disparar notificações (RFC 8291). RLS LIGADA SEM POLICY => só a service
-- key (Worker) lê/grava; o navegador nunca acessa esta tabela diretamente — ele
-- fala com /api/push/inscrever e /api/push/cancelar.

create table if not exists push_inscricoes (
  id          bigint generated always as identity primary key,
  usuario_id  uuid,
  papel       text,
  endpoint    text unique not null,
  p256dh      text not null,
  auth        text not null,
  criado_em   timestamptz not null default now()
);

create index if not exists push_inscricoes_papel_idx on push_inscricoes (papel);

alter table push_inscricoes enable row level security;
-- (Sem policy: apenas a service key do Worker acessa.)
