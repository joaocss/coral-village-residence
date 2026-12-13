#!/bin/bash
# Restaura a copia do banco num Postgres de destino (um projeto Supabase novo, por exemplo).
# Uso: BACKUP_SENHA=... bash .github/backup/restaurar.sh banco-*.dump.gpg "URL_DO_DESTINO"
# Precisa de psql e pg_restore 17. O destino tem de ter as tabelas de auth e storage
# criadas pelo proprio Supabase (projeto novo ja vem assim); aqui entram so os dados delas.
set -euo pipefail
arquivo=${1:?arquivo .dump.gpg}; destino=${2:?URL do destino}
dir=$(cd "$(dirname "$0")" && pwd)
tmp=$(mktemp); lista=$(mktemp)
trap 'rm -f "$tmp" "$lista"' EXIT
bash "$dir/decifrar.sh" "$arquivo" > "$tmp"

# Sem disparar gatilhos nem conferir chaves estrangeiras durante a carga: a ordem das tabelas
# no arquivo nao segue as dependencias, e os gatilhos de public regravam auditoria.
export PGOPTIONS='-c session_replication_role=replica'

# O pg_dump nao leva extensoes; as colunas de vetor precisam dela.
psql "$destino" -v ON_ERROR_STOP=1 -qc 'create extension if not exists vector;'

# 1. contas (auth): as tabelas de public apontam para auth.users
pg_restore --dbname "$destino" --no-owner --no-privileges --exit-on-error \
  --data-only --schema=auth "$tmp"
# 2. tabelas, funcoes, politicas e dados de public
pg_restore --dbname "$destino" --no-owner --no-privileges --exit-on-error --schema=public "$tmp"
# 3. storage: linhas de buckets/objetos e politicas (as politicas usam funcoes de public).
#    Os bytes dos arquivos vem do backup do Storage, nao daqui.
pg_restore --list "$tmp" | grep -E '^[0-9]+; [0-9]+ [0-9]+ (TABLE DATA|POLICY) storage ' > "$lista"
pg_restore --dbname "$destino" --no-owner --no-privileges --exit-on-error --use-list "$lista" "$tmp"
echo "Restauracao terminada."
