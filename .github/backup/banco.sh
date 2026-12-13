#!/bin/bash
# Copia dos schemas public, auth e storage do Supabase, cifrada.
# Precisa de BACKUP_DB_URL (URL do Session pooler: a conexao direta e so IPv6 e o
# GitHub usa IPv4), BACKUP_SENHA e pg_dump 17 no PATH.
# Uso: bash .github/backup/banco.sh pasta-de-saida
set -euo pipefail
saida=${1:?pasta de saida}
: "${BACKUP_DB_URL:?BACKUP_DB_URL vazio}"
dir=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$saida"
bruto=$(mktemp)
trap 'rm -f "$bruto" "$bruto.erro"' EXIT

# Sem set -x: a URL tem senha. -Fc comprime e deixa restaurar so parte.
pg_dump --dbname "$BACKUP_DB_URL" --format=custom --no-owner --no-privileges \
  --schema=public --schema=auth --schema=storage > "$bruto" 2> "$bruto.erro" \
  || { sed 's#postgres\(ql\)\?://[^ ]*#<url>#g' "$bruto.erro"; echo "pg_dump falhou"; exit 1; }

nome="banco-$(date -u +%Y%m%d-%H%M%S).dump.gpg"
bash "$dir/cifrar.sh" "$bruto" "$saida/$nome"
