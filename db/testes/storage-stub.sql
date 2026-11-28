-- Imitacao minima do que o Supabase cria fora das migracoes (storage, auth.jwt, 2FA),
-- so para o banco de teste local.
-- A imagem supabase/postgres cria o schema vazio; quem cria as tabelas em producao
-- e o servico de Storage.
create table if not exists storage.buckets (
  id text primary key, name text, public boolean default false,
  file_size_limit bigint, allowed_mime_types text[], owner uuid,
  created_at timestamptz default now(), updated_at timestamptz default now()
);
create table if not exists storage.objects (
  id uuid primary key default gen_random_uuid(),
  bucket_id text references storage.buckets(id),
  name text, owner uuid, metadata jsonb,
  created_at timestamptz default now(), updated_at timestamptz default now(), last_accessed_at timestamptz
);
create or replace function storage.foldername(name text) returns text[] language sql immutable as $$
  select (string_to_array(name, '/'))[1:greatest(array_length(string_to_array(name, '/'), 1) - 1, 0)]
$$;
alter table storage.objects enable row level security;
alter table storage.objects owner to postgres;
alter table storage.buckets owner to postgres;
grant usage on schema storage to postgres, anon, authenticated, service_role;
grant all on storage.objects, storage.buckets to postgres, anon, authenticated, service_role;

-- Imitacao do que o servico de Auth cria em producao e a imagem de teste nao tem:
-- auth.jwt() (claims da sessao) e a tabela de fatores do 2FA.
create or replace function auth.jwt() returns jsonb language sql stable as $$
  select coalesce(nullif(current_setting('request.jwt.claim', true), ''),
                  nullif(current_setting('request.jwt.claims', true), ''))::jsonb
$$;
create table if not exists auth.mfa_factors (
  id uuid primary key default gen_random_uuid(), user_id uuid not null,
  factor_type text default 'totp', status text not null default 'unverified',
  created_at timestamptz default now()
);
grant usage on schema auth to postgres, authenticated, anon;
grant all on auth.mfa_factors to postgres;
grant select on auth.mfa_factors to authenticated;
