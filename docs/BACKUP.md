# Backup do portal

O plano gratuito do Supabase não faz backup automático. Este repositório faz o seu: todo dia uma cópia cifrada do banco (schemas `public`, `auth` e `storage`) e, aos domingos, uma cópia cifrada dos arquivos do Storage (fotos, provas, documentos). As cópias ficam como artefato do GitHub Actions por 30 dias. Sem a senha de cifra, ninguém abre o arquivo, nem o GitHub.

Os scripts estão em `.github/backup/` e rodam também na sua máquina. O fluxo está em `.github/workflows/backup.yml`. A pasta `.github` não vai para o site: está no `.assetsignore`.

## O que fica de fora

- Configuração do Supabase Auth (Site URL, modelos de e-mail, provedores), segredos do Worker e configuração da Cloudflare. Estão no painel de cada serviço e em `docs/`.
- Os bytes dos arquivos do Storage só entram na cópia de domingo. A cópia diária guarda apenas as linhas (`storage.objects`).
- Histórico de 30 dias no máximo. Quem quiser guardar mais deve baixar o artefato e arquivar em outro lugar.

## Ligar o backup (uma vez só)

### 1. Trocar a branch padrão do GitHub para `melhorias-portal`

Workflow agendado só roda na branch padrão. Hoje a padrão é a `main`, que está atrasada: a produção sai da `melhorias-portal`. Sem trocar, o backup diário nunca dispara.

1. No GitHub: repositório > Settings > General > Default branch.
2. Clique no ícone de troca, escolha `melhorias-portal` e confirme.

Não faça push na `main` antiga. Qualquer push nela publica o site na Cloudflare, com o código velho por cima do atual.

### 2. Criar os segredos

GitHub: Settings > Secrets and variables > Actions > New repository secret. Crie estes quatro, com estes nomes exatos:

| Nome | Valor | De onde vem |
|---|---|---|
| `BACKUP_DB_URL` | URL do banco pelo Session pooler | Supabase: botão Connect > Session pooler > URI. Troque `[YOUR-PASSWORD]` pela senha do banco |
| `BACKUP_SENHA` | senha de cifra do backup | Gere uma longa: `openssl rand -base64 32` |
| `SUPABASE_URL` | `https://ghavsszbgdpzdvzwyafu.supabase.co` | Supabase: Project Settings > API |
| `SUPABASE_SERVICE_KEY` | chave `service_role` (secreta) | Supabase: Project Settings > API Keys |

Pontos de atenção:

- A URL tem de ser a do **Session pooler** (host `aws-0-…pooler.supabase.com`, porta 5432, usuário `postgres.<id-do-projeto>`). A conexão direta do Supabase é só IPv6 e o GitHub usa IPv4: com a direta, o backup falha com "network is unreachable".
- Guarde a `BACKUP_SENHA` também no seu gerenciador de senhas. Se ela se perder, as cópias não abrem, e o GitHub não mostra o valor depois de salvo.
- Se esquecer a senha do banco, o Supabase deixa redefinir (Project Settings > Database). Isso muda a `BACKUP_DB_URL` e qualquer `db/.env` que use a senha antiga.
- Sem `BACKUP_DB_URL` ou `BACKUP_SENHA`, o fluxo termina com um aviso amarelo e sem erro, sem copiar nada. Sem `SUPABASE_URL` ou `SUPABASE_SERVICE_KEY`, faz só o banco.

### 3. Rodar a primeira vez à mão

Actions > Backup > Run workflow (deixe "Copiar também os arquivos do Storage" marcado). Quando terminar, o artefato `backup-…` aparece no fim da página da execução, com os arquivos `banco-….dump.gpg` e `storage-….tar.gpg`. Baixe e faça o teste de restauração abaixo uma vez para confirmar que sua `BACKUP_SENHA` abre as cópias.

Se uma execução falhar, o GitHub avisa por e-mail quem salvou o agendamento por último.

## Restaurar

Precisa de `gpg`, `psql` e `pg_restore` na versão 17 (no Mac: `brew install gnupg postgresql@17`).

1. Baixe o artefato (Actions > execução > Artifacts), descompacte e escolha o `banco-….dump.gpg` mais recente.
2. Crie um projeto Supabase novo (ou use o atual, se for só desfazer um estrago) e pegue a URL do Session pooler dele.
3. Digite a senha sem deixá-la no histórico do terminal e restaure:

```bash
read -rs BACKUP_SENHA; export BACKUP_SENHA
bash .github/backup/restaurar.sh banco-AAAAMMDD-HHMMSS.dump.gpg "URL_DO_PROJETO_NOVO"
```

O script restaura, nesta ordem, os dados de `auth` (contas), o `public` inteiro (tabelas, funções, políticas e dados) e os dados e políticas do `storage`. Ele supõe que o projeto novo tem as tabelas de `auth` e `storage` que o Supabase cria sozinho.

4. Arquivos do Storage: decifre e extraia, e depois envie os arquivos de volta aos buckets, pelo painel do Supabase ou pela API de Storage. O `buckets.json` dentro do tar diz quais buckets existiam e se eram públicos.

```bash
bash .github/backup/decifrar.sh storage-AAAAMMDD-HHMMSS.tar.gpg | tar -xf -
```

5. Reaponte o Worker e o `assets/config.js` para o projeto novo, se mudou de projeto (ver `docs/PROVISIONAMENTO.md`).

### Teste de restauração local

Para ver a cópia abrir e restaurar sem tocar em projeto nenhum, precisa de Docker. O script sobe um Postgres do Supabase descartável (container `coral-restauro`), restaura nele, mostra as linhas por tabela e apaga o container:

```bash
read -rs BACKUP_SENHA; export BACKUP_SENHA
bash .github/backup/testar-restauracao.sh banco-AAAAMMDD-HHMMSS.dump.gpg
```

Compare a contagem de `auth.users`, `public.moradores` e `storage.objects` com a do projeto.

## Como o backup se protege

- Cifra: `gpg` simétrico com AES256. A senha vai por descritor de arquivo, nunca por argumento de comando. Depois de cifrar, o script confere que a senha certa abre o arquivo e que uma senha errada falha.
- Nada em texto puro vai para o artefato nem para o log. O arquivo bruto só existe numa pasta temporária da máquina do GitHub, que é descartada no fim.
- O fluxo tem `permissions: contents: read`, não usa `set -x` e as actions estão fixadas na versão maior oficial (`@v4`).
- O `pg_dump` é o do Postgres 17, igual ao do Supabase.
