-- Coral Village Residence — Portaria enxerga SÓ as ocorrências que ela registrou.
-- Incremental: rode DEPOIS de db/ocorrencias.sql e db/ocorrencias-v2.sql.
--
-- LGPD: a portaria não deve ver o histórico de todos os moradores, apenas os
-- registros que ela própria criou. Síndico/subsíndico continuam vendo tudo.
-- Advertências/multas seguem exclusivas do síndico (nada muda aqui).

-- 1) Leitura das ocorrências: gestão vê tudo; portaria só as próprias.
drop policy if exists ocorrencias_ler on ocorrencias;
create policy ocorrencias_ler on ocorrencias for select to authenticated
  using (
    meu_papel() in ('sindico','subsindico')
    or (meu_papel() = 'portaria' and registrado_por = auth.uid())
  );

-- 2) Anexos: idem — portaria só os anexos das próprias ocorrências.
drop policy if exists ocorrencia_anexos_ler on ocorrencia_anexos;
create policy ocorrencia_anexos_ler on ocorrencia_anexos for select to authenticated
  using (
    meu_papel() in ('sindico','subsindico')
    or (
      meu_papel() = 'portaria'
      and exists (
        select 1 from ocorrencias o
        where o.id = ocorrencia_anexos.ocorrencia_id
          and o.registrado_por = auth.uid()
      )
    )
  );

-- 3) Storage do bucket 'ocorrencias': separa LEITURA de ESCRITA.
--    A leitura da portaria fica restrita aos arquivos que ela mesma subiu
--    (storage.objects.owner = uid do uploader). Sem isso, a portaria poderia
--    gerar signed URL de anexo de qualquer unidade adivinhando o caminho.
drop policy if exists storage_ocorrencias on storage.objects;
drop policy if exists storage_ocorrencias_ler on storage.objects;
drop policy if exists storage_ocorrencias_gravar on storage.objects;

create policy storage_ocorrencias_ler on storage.objects for select to authenticated
  using (
    bucket_id = 'ocorrencias'
    and (
      meu_papel() in ('sindico','subsindico')
      or (meu_papel() = 'portaria' and owner = auth.uid())
    )
  );

create policy storage_ocorrencias_gravar on storage.objects for all to authenticated
  using (
    bucket_id = 'ocorrencias'
    and (
      meu_papel() in ('sindico','subsindico')
      or (meu_papel() = 'portaria' and owner = auth.uid())
    )
  )
  with check (
    bucket_id = 'ocorrencias'
    and meu_papel() in ('portaria','sindico','subsindico')
  );
