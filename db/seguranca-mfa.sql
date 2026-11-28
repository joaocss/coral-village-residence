-- Coral Village Residence: verificacao em duas etapas valendo no banco.
-- Rode DEPOIS de seguranca-acesso.sql. Idempotente: pode ser reexecutado.
--
-- O painel pede o codigo TOTP, mas isso era so na tela: com a senha, uma chamada
-- direta a API do Supabase (sessao aal1) recebia todos os dados. Agora, quem tem
-- fator verificado so recebe papel, unidade e perfil ativo com a sessao em aal2.
-- Quem nao ativou o 2FA continua como antes.

create or replace function sessao_mfa_ok()
returns boolean language sql stable security definer set search_path = public as $$
  select coalesce(auth.jwt() ->> 'aal', 'aal1') = 'aal2'
      or not exists (
        select 1 from auth.mfa_factors f
        where f.user_id = auth.uid() and f.status = 'verified');
$$;

create or replace function meu_papel()
returns text language sql stable security definer set search_path = public as $$
  select papel from perfis where id = auth.uid() and ativo and sessao_mfa_ok();
$$;

create or replace function minha_unidade()
returns bigint language sql stable security definer set search_path = public as $$
  select unidade_id from perfis where id = auth.uid() and ativo and sessao_mfa_ok();
$$;

create or replace function perfil_ativo()
returns boolean language sql stable security definer set search_path = public as $$
  select exists (select 1 from perfis where id = auth.uid() and ativo) and sessao_mfa_ok();
$$;
