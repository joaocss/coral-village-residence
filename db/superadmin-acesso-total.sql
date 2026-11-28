-- Coral Village Residence — Superadmin com ACESSO TOTAL (dev/vendedor do sistema).
-- Rode no SQL Editor do Supabase. Idempotente (pode rodar de novo).
--
-- As leituras/escritas do painel passam por RLS. As políticas existentes listam
-- papéis específicos (sindico/subsindico/gestao/...) e NÃO incluem 'superadmin',
-- então o superadmin veria seções vazias. Esta migration adiciona, em CADA tabela
-- do schema public com RLS ligada, uma política PERMISSIVA que libera tudo para
-- quem tem papel 'superadmin' — sem tocar nas políticas existentes (RLS permissiva
-- é OR: a nova só ACRESCENTA acesso ao superadmin, não tira de ninguém).
--
-- `perfis` é EXCLUÍDA de propósito: a política de perfis não pode chamar meu_papel()
-- (que lê perfis) sem recursão. O superadmin já lê o próprio perfil, e a gestão de
-- perfis dos outros passa pelo Worker (/api/admin, service key, que já libera superadmin).

do $$
declare
  t record;
begin
  for t in
    select tablename
    from pg_tables
    where schemaname = 'public'
      and rowsecurity = true
      and tablename <> 'perfis'
      -- prova de auditoria e de consentimento: superadmin so le (seguranca-lote3.sql)
      and tablename not in ('auditoria', 'consentimentos')
  loop
    execute format('drop policy if exists zz_superadmin_tudo on public.%I', t.tablename);
    execute format(
      'create policy zz_superadmin_tudo on public.%I for all to authenticated '
      || 'using (meu_papel() = %L) with check (meu_papel() = %L)',
      t.tablename, 'superadmin', 'superadmin'
    );
  end loop;
end $$;
