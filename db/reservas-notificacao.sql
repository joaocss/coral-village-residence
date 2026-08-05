-- Coral Village Residence — Reservas: guardar contato do solicitante (p/ e-mail).
-- Rode DEPOIS de areas-reservas.sql.
--
-- Guarda nome/e-mail de quem solicitou na própria reserva, para a gestão poder
-- responder por e-mail (aprovação/recusa) sem depender de ler a tabela perfis
-- (que tem RLS self-only).

alter table reservas add column if not exists solicitante_nome text;
alter table reservas add column if not exists solicitante_email text;
