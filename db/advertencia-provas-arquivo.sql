-- Coral Village Residence — Provas de advertência/multa: aceitar arquivos e guardar o nome.
-- Rode DEPOIS de advertencias.sql.
--
-- Além de imagem/vídeo, as provas passam a aceitar arquivos (PDF, DOC, etc.).
-- A coluna `nome` guarda o nome original para exibir na lista de provas.
-- (o tipo já é texto livre: 'imagem' | 'video' | 'documento'.)

alter table advertencia_provas add column if not exists nome text;
