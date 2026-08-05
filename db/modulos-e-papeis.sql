-- Coral Village Residence — Módulos (liga/desliga) + novos papéis.
-- Rode DEPOIS de cadastro.sql e politicas.sql (usa meu_papel()).
--
-- (1) Amplia os papéis: 'juridico' (recebe encaminhamentos de multa do síndico),
--     'administradora' (envia comunicados e documentos por alcance) e 'superadmin'
--     (vendedor do sistema: liga/desliga módulos numa página à parte; NUNCA aparece
--     na gestão de logins do síndico).
-- (2) Cria a tabela `modulos`: cada linha é um módulo do portal que pode ser
--     habilitado/desabilitado por condomínio (modelo silo: 1 Supabase por cliente).

-- ------------------------------------------------------------------
-- (1) Papéis
-- ------------------------------------------------------------------
alter table perfis drop constraint if exists perfis_papel_check;
alter table perfis add constraint perfis_papel_check
  check (papel in ('morador','gestao','supervisor','subsindico','sindico',
                   'portaria','juridico','administradora','superadmin'));

-- ------------------------------------------------------------------
-- (2) Módulos do portal
-- ------------------------------------------------------------------
create table if not exists modulos (
  chave         text primary key,          -- identificador estável (usado no painel)
  rotulo        text not null,             -- nome exibido ao vendedor
  descricao     text,
  ativo         boolean not null default true,
  ordem         int not null default 0,
  atualizado_em timestamptz not null default now()
);

alter table modulos enable row level security;

-- Todo autenticado LÊ (o painel precisa saber quais módulos mostrar);
-- só o superadmin GRAVA (liga/desliga).
drop policy if exists modulos_ler on modulos;
create policy modulos_ler on modulos for select to authenticated using (true);
drop policy if exists modulos_gerir on modulos;
create policy modulos_gerir on modulos for all to authenticated
  using (meu_papel() = 'superadmin')
  with check (meu_papel() = 'superadmin');

-- Semente idempotente dos módulos existentes + novos.
insert into modulos (chave, rotulo, descricao, ordem, ativo) values
  ('ocorrencias',    'Ocorrências',              'Registro de ocorrências pela portaria e gestão',        10,  true),
  ('advertencias',   'Advertências e multas',    'Advertências, multas e documentos do morador',          20,  true),
  ('areas_reservas', 'Áreas comuns e reservas',  'Cadastro de áreas comuns e agendamento de reservas',    30,  true),
  ('contratos',      'Contratos',                'Gestão de contratos e assistente de contratos (IA)',    40,  true),
  ('licencas',       'Licenças',                 'Controle de licenças e vencimentos',                    50,  true),
  ('base_ia',        'Base de Conhecimento (IA)','Base de conhecimento com IA para a gestão',             60,  true),
  ('documentos',     'Documentos',               'Documentos oficiais do portal',                         70,  true),
  ('monitoramento',  'Monitoramento',            'Painel de acessos e uso do assistente',                 80,  true),
  ('whatsapp',       'WhatsApp',                 'Integração do assistente com o WhatsApp',               90,  true),
  ('juridico',       'Jurídico',                 'Encaminhamentos jurídicos de multas',                   100, true),
  ('administradora', 'Administradora',           'Comunicados e documentos da administradora',            110, true)
on conflict (chave) do nothing;
