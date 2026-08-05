-- Coral Village Residence — Integração de controle de acesso / biometria facial.
-- Rode DEPOIS de cadastro.sql, politicas.sql e modulos-e-papeis.sql.
--
-- Estrutura PRÉ-PRONTA e INERTE para consumir a API de um provedor de controle de
-- acesso/facial (ex.: Condfy/AjuTec, Codify, ControlID, Hikvision). Enquanto não
-- houver credencial (secret ACESSO_API_KEY no Worker), o endpoint de sincronização
-- responde "não conectado". Guarda o provedor selecionado e o ID externo por morador.

insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('integracoes', 'Integrações', 'Integração com controle de acesso / biometria facial (conecta a API depois)', 140, true)
on conflict (chave) do nothing;

-- Config do provedor (linha única; a CREDENCIAL fica no Worker, nunca aqui).
create table if not exists integracao_acesso (
  id            int primary key default 1,
  provedor      text not null default 'nenhum',   -- nenhum | condfy | codify | controlid | hikvision | outro
  base_url      text,                              -- endpoint base da API do provedor
  ambiente      text not null default 'homologacao' check (ambiente in ('homologacao','producao')),
  ativo         boolean not null default false,
  observacao    text,
  atualizado_em timestamptz not null default now(),
  constraint integracao_acesso_singleton check (id = 1)
);
insert into integracao_acesso (id, provedor, ativo) values (1, 'nenhum', false)
  on conflict (id) do nothing;

alter table integracao_acesso enable row level security;
drop policy if exists integracao_acesso_ler on integracao_acesso;
create policy integracao_acesso_ler on integracao_acesso for select to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'));
drop policy if exists integracao_acesso_gerir on integracao_acesso;
create policy integracao_acesso_gerir on integracao_acesso for all to authenticated
  using (meu_papel() in ('sindico','subsindico','superadmin'))
  with check (meu_papel() in ('sindico','subsindico','superadmin'));

-- Referências externas por morador (o cadastro já tinha codigo_dsc/codigo_gruvi/id_codify).
alter table moradores add column if not exists biometria_id text;   -- id do morador no provedor de acesso
alter table moradores add column if not exists foto_url text;       -- foto facial (quando o provedor exigir envio)
