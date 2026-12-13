#!/bin/bash
# Cifra ENTRADA em SAIDA (gpg simetrico, AES256) com a senha de BACKUP_SENHA.
# A senha vai por descritor de arquivo, nunca por argumento. Depois de cifrar,
# confere que a senha certa abre o arquivo e que uma senha errada falha.
# Uso: BACKUP_SENHA=... bash .github/backup/cifrar.sh entrada saida.gpg
set -euo pipefail
entrada=${1:?entrada}; saida=${2:?saida}
: "${BACKUP_SENHA:?BACKUP_SENHA vazio}"

gpg --batch --yes --quiet --pinentry-mode loopback --passphrase-fd 3 \
  --symmetric --cipher-algo AES256 --compress-algo none \
  --output "$saida" "$entrada" 3< <(printf '%s' "$BACKUP_SENHA")

dir=$(cd "$(dirname "$0")" && pwd)
bash "$dir/decifrar.sh" "$saida" > /dev/null || { echo "Conferencia falhou: a senha certa nao abriu $saida"; exit 1; }
if BACKUP_SENHA="${BACKUP_SENHA}-errada" bash "$dir/decifrar.sh" "$saida" > /dev/null 2>&1; then
  echo "Conferencia falhou: senha errada abriu $saida"; exit 1
fi
echo "Cifrado e conferido: $(basename "$saida") ($(wc -c < "$saida" | tr -d ' ') bytes)"
