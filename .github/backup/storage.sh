#!/bin/bash
# Copia dos arquivos do Storage (todos os buckets), em tar cifrado.
# Precisa de SUPABASE_URL, SUPABASE_SERVICE_KEY e BACKUP_SENHA, e node 18+.
# Uso: bash .github/backup/storage.sh pasta-de-saida
set -euo pipefail
saida=${1:?pasta de saida}
dir=$(cd "$(dirname "$0")" && pwd)
mkdir -p "$saida"
trabalho=$(mktemp -d)
trap 'rm -rf "$trabalho"' EXIT

node "$dir/storage.mjs" "$trabalho/storage"
tar -C "$trabalho" -cf "$trabalho/storage.tar" storage
nome="storage-$(date -u +%Y%m%d-%H%M%S).tar.gpg"
bash "$dir/cifrar.sh" "$trabalho/storage.tar" "$saida/$nome"
