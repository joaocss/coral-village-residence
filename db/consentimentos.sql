-- Coral Village Residence — Registro de CONSENTIMENTO (LGPD art. 8º e art. 11).
-- Rode DEPOIS de cadastro.sql / seed-unidades.sql / politicas.sql.
--
-- Guarda a prova de consentimento do titular para tratamentos que dependem dele —
-- em especial IMAGEM para identificação e BIOMETRIA FACIAL (dado sensível, art. 11).
-- A gestão registra o consentimento colhido do morador (termo assinado/arquivado);
-- o morador vê os próprios registros e a gestão pode registrar a REVOGAÇÃO.

create table if not exists consentimentos (
  id            bigint generated always as identity primary key,
  morador_id    bigint references moradores(id) on delete cascade,
  unidade_id    bigint references unidades(id),
  finalidade    text not null,                 -- 'imagem_identificacao' | 'biometria_facial'
  texto_versao  text not null default '1.0',   -- versão da política vigente no aceite
  concedido      boolean not null default true,
  concedido_em  timestamptz not null default now(),
  revogado_em   timestamptz,
  registrado_por uuid default auth.uid(),
  observacao    text
);

create index if not exists consentimentos_morador_idx on consentimentos (morador_id);
create index if not exists consentimentos_unidade_idx on consentimentos (unidade_id);

alter table consentimentos enable row level security;

-- Gestão (supervisor/síndico/subsíndico) registra e gerencia o consentimento.
drop policy if exists consent_gestao_tudo on consentimentos;
create policy consent_gestao_tudo on consentimentos for all to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico'))
  with check (meu_papel() in ('supervisor','sindico','subsindico') and registrado_por = auth.uid());

-- A administradora (operadora) e o síndico auditam; leitura apenas.
drop policy if exists consent_admin_ler on consentimentos;
create policy consent_admin_ler on consentimentos for select to authenticated
  using (meu_papel() = 'administradora');

-- O morador vê os consentimentos da PRÓPRIA unidade (transparência do art. 18).
drop policy if exists consent_morador_ler on consentimentos;
create policy consent_morador_ler on consentimentos for select to authenticated
  using (unidade_id = minha_unidade());
