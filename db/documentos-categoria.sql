-- Coral Village Residence — Amplia as categorias de documento do portal.
-- Rode DEPOIS de documentos-portal.sql. Adiciona 'relatorio_financeiro'
-- (a administradora publica relatórios financeiros e outros documentos).

alter table documentos_portal drop constraint if exists documentos_portal_categoria_check;
alter table documentos_portal add constraint documentos_portal_categoria_check
  check (categoria in ('manual','planta','ata','regimento','garantia','comunicado','outro','relatorio_financeiro'));
