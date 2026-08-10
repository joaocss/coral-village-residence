-- Coral Village Residence — Autocadastro do morador (solicitações pendentes).
-- Rode no SQL Editor do Supabase, DEPOIS de cadastro.sql / politicas.sql.
--
-- O morador se cadastra sozinho na página pública. Quando os dados batem 100%
-- com um morador já existente (CPF + unidade + nome, sem login vinculado), o
-- Worker aprova na hora (cria o convite de login). Senão, a solicitação fica
-- PENDENTE para o síndico/subsíndico/supervisor conferir (contra o outro sistema)
-- e aprovar/recusar. O consentimento LGPD é colhido do próprio titular no envio
-- e fica registrado aqui (prova do aceite) — ao aprovar, também vira uma linha
-- em `consentimentos` ligada ao morador.

create table if not exists cadastros_solicitacoes (
  id             bigint generated always as identity primary key,
  nome           text not null,
  cpf            text not null,                 -- guardado só com dígitos
  bloco_nome     text,                          -- Bali | Capri | Maldivas (informado)
  numero         text,                          -- '001' .. '708' (informado)
  unidade_id     bigint references unidades(id),   -- resolvido no envio, se casar
  morador_id     bigint references moradores(id),  -- morador casado, se houver
  email          text not null,
  telefone       text,
  tipo           text check (tipo in ('proprietario','inquilino','dependente')),
  status         text not null default 'pendente'
                 check (status in ('pendente','auto_aprovado','aprovado','recusado')),
  motivo_match   text,                          -- resumo do cruzamento (100% / parcial / sem match)
  consent_versao text,                          -- versão do termo LGPD aceito
  consent_em     timestamptz,                   -- quando o titular consentiu
  decidido_por   uuid,                          -- gestor que aprovou/recusou (null se auto)
  decidido_em    timestamptz,
  observacao     text,
  criado_em      timestamptz not null default now()
);

create index if not exists cad_solic_status_idx on cadastros_solicitacoes (status, criado_em desc);
create index if not exists cad_solic_cpf_idx    on cadastros_solicitacoes (cpf);

-- RLS: as escritas passam pelo Worker (service key). A gestão LÊ as solicitações
-- no painel (via token do usuário) para a inbox de pendências.
alter table cadastros_solicitacoes enable row level security;

drop policy if exists cad_solic_gestao_ler on cadastros_solicitacoes;
create policy cad_solic_gestao_ler on cadastros_solicitacoes for select to authenticated
  using (meu_papel() in ('supervisor','sindico','subsindico','gestao'));

-- Nota: a finalidade de consentimento do autocadastro é 'dados_cadastrais'
-- (tratamento dos dados de cadastro do morador — LGPD art. 7º). Reusa a tabela
-- `consentimentos` existente; nenhuma alteração de schema é necessária lá.
