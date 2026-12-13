#!/bin/bash
# Decifra ARQUIVO.gpg para a saida padrao (redirecione ou passe pelo pg_restore/tar).
# Uso: BACKUP_SENHA=... bash .github/backup/decifrar.sh arquivo.gpg > arquivo
set -euo pipefail
: "${BACKUP_SENHA:?BACKUP_SENHA vazio}"
gpg --batch --quiet --pinentry-mode loopback --passphrase-fd 3 --decrypt "${1:?arquivo}" \
  3< <(printf '%s' "$BACKUP_SENHA")
