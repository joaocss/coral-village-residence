-- Coral Village Residence — Jurídico pode VER as provas do caso (só leitura).
-- Rode DEPOIS de advertencias.sql, juridico.sql e juridico-v2.sql.
--
-- O jurídico recebe a advertência/multa encaminhada e precisa abrir os anexos
-- (imagens/vídeos/arquivos) para fundamentar o parecer. Concede SELECT nas provas
-- e leitura dos arquivos no bucket privado 'provas' — sem escrita e sem acesso a
-- outros buckets (docs-morador continua restrito à gestão).

drop policy if exists provas_juridico_ler on advertencia_provas;
create policy provas_juridico_ler on advertencia_provas for select to authenticated
  using (meu_papel() = 'juridico');

drop policy if exists storage_provas_juridico_ler on storage.objects;
create policy storage_provas_juridico_ler on storage.objects for select to authenticated
  using (bucket_id = 'provas' and meu_papel() = 'juridico');
