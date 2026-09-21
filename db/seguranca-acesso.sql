-- Coral Village Residence — Endurecimento do controle de acesso.
-- Rode no SQL Editor DEPOIS de politicas.sql, documentos-portal.sql e administradora.sql.
-- Idempotente: pode reexecutar.
--
-- Corrige três brechas pelas quais um usuário apenas AUTENTICADO chegava a dado
-- que a matriz de acesso não lhe dá:
--
--   1. `perfis.ativo` existia mas não era verificado em lugar nenhum. Um login
--      revogado (ex-morador, ex-funcionário, ex-síndico) continuava com o mesmo
--      papel e o mesmo acesso de antes.
--   2. Toda política escrita como `to authenticated using (true)` tratava
--      "tem token" como "é morador". Um token do Supabase Auth sem linha em
--      `perfis` — conta criada direto na API de auth com a chave publishable,
--      sem passar pelo convite da administração — passava por essas políticas.
--   3. O `alcance` dos documentos do portal ('todos' / 'sindico' / 'selecionados')
--      era aplicado à tabela `documentos_portal`, mas NÃO ao arquivo no bucket.
--      `storage_docs_portal_ler` liberava o bucket inteiro a qualquer autenticado,
--      então dava para listar e baixar (URL assinada) documentos de alcance
--      'sindico' sem ser da gestão — inclusive o que o portal nem lista.

-- ---------------------------------------------------------------------------
-- 1. Papel só vale com perfil ATIVO
-- ---------------------------------------------------------------------------
-- Um único ponto: toda política que chama meu_papel() passa a negar
-- automaticamente quem foi desativado.
create or replace function meu_papel()
returns text language sql stable security definer set search_path = public as $$
  select papel from perfis where id = auth.uid() and ativo;
$$;

create or replace function minha_unidade()
returns bigint language sql stable security definer set search_path = public as $$
  select unidade_id from perfis where id = auth.uid() and ativo;
$$;

-- "Tem cadastro aprovado e ativo" — o que `to authenticated` deveria ter exigido.
create or replace function perfil_ativo()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfis where id = auth.uid() and ativo);
$$;

-- ---------------------------------------------------------------------------
-- 2. Leituras abertas a "qualquer autenticado" passam a exigir perfil ativo
-- ---------------------------------------------------------------------------
drop policy if exists unidades_ler on unidades;
create policy unidades_ler on unidades for select to authenticated
  using (perfil_ativo());

drop policy if exists documento_portal_alvos_ler on documento_portal_alvos;
create policy documento_portal_alvos_ler on documento_portal_alvos for select to authenticated
  using (perfil_ativo());

-- Mesma regra de alcance de administradora.sql, agora também exigindo perfil ativo.
drop policy if exists documentos_portal_ler on documentos_portal;
create policy documentos_portal_ler on documentos_portal for select to authenticated using (
  meu_papel() in ('administradora','supervisor','sindico','subsindico')
  or (perfil_ativo() and (
        alcance = 'todos'
        or (alcance = 'selecionados' and exists (
              select 1 from documento_portal_alvos a
              where a.documento_id = documentos_portal.id and a.unidade_id = minha_unidade()))))
);

-- ---------------------------------------------------------------------------
-- 3. O ARQUIVO no bucket passa a respeitar o alcance do documento
-- ---------------------------------------------------------------------------
-- Espelha a política da tabela. Consequência desejada: arquivo órfão (no bucket
-- sem linha em documentos_portal) não é legível por quem não é gestão.
drop policy if exists storage_docs_portal_ler on storage.objects;
create policy storage_docs_portal_ler on storage.objects for select to authenticated using (
  bucket_id = 'documentos-portal' and (
    meu_papel() in ('administradora','supervisor','sindico','subsindico')
    or (perfil_ativo() and exists (
          select 1 from documentos_portal d
          where d.caminho = storage.objects.name
            and (d.alcance = 'todos'
                 or (d.alcance = 'selecionados' and exists (
                       select 1 from documento_portal_alvos a
                       where a.documento_id = d.id and a.unidade_id = minha_unidade())))))
  )
);
