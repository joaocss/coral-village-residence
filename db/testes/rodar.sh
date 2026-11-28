#!/bin/bash
# Sobe um Postgres do Supabase descartavel no Docker, aplica todas as migracoes
# (na ordem em que entraram no git, mais as novas passadas como argumento) e roda
# os testes pgTAP de db/testes/*.test.sql. Nao toca no banco de producao.
#
# Uso: bash db/testes/rodar.sh [db/migracao-nova.sql ...]
set -u
cd "$(dirname "$0")/../.."
NOME=coral-teste-db
IMAGEM=public.ecr.aws/supabase/postgres:17.6.1.171

docker rm -f "$NOME" >/dev/null 2>&1
docker run -d --name "$NOME" -e POSTGRES_PASSWORD=postgres "$IMAGEM" >/dev/null || exit 1
for i in $(seq 1 60); do
  docker exec "$NOME" pg_isready -U postgres -h localhost >/dev/null 2>&1 && break
  sleep 2
done
sleep 4

psql_como() { docker exec -i "$NOME" psql -U "$1" -d postgres -v ON_ERROR_STOP=1 -q; }

psql_como supabase_admin < db/testes/storage-stub.sql || exit 1

falhas=0
ORDEM=(rag/schema.sql $(git log --diff-filter=A --format= --name-only --reverse -- ':(glob)db/*.sql'))
for f in "${ORDEM[@]}" "$@"; do
  [ -f "$f" ] || continue
  if ! saida=$(psql_como postgres < "$f" 2>&1); then
    echo "migracao falhou: $f"; echo "$saida" | grep -m3 ERROR; falhas=1
  fi
done

for t in db/testes/*.test.sql; do
  saida=$(psql_como postgres < "$t" 2>&1)
  echo "$saida" | grep -E "^ *(ok|not ok)"
  if echo "$saida" | grep -qE "^ *not ok|ERROR|Looks like"; then
    echo "$saida" | grep -E "ERROR|Looks like|#" ; falhas=1
  fi
done

docker rm -f "$NOME" >/dev/null
[ $falhas -eq 0 ] && echo "tudo certo" || { echo "houve falhas"; exit 1; }
