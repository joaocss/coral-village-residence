# Provisionamento — Clonar o portal para outro condomínio

> Runbook **operacional** (executável por um dev) para colocar um condomínio novo no ar.
> Complementa `docs/saas/01-cronograma-onboarding.md` (visão de processo) com os passos
> técnicos exatos. Ver também `ARQUITETURA.md` e `MANUTENCAO.md`.
> Última atualização: 05/08/2026.

## Modelo: Silo (1 projeto Supabase por condomínio)

Cada cliente tem **seu próprio projeto Supabase** (isolamento físico de dados — LGPD). O
**código é o mesmo** (motor único: `painel.html`, `src/index.js`, `db/`, `rag/`); muda só a
**configuração/marca/dados** do tenant. Duas estratégias de hospedagem:

- **Um Worker por cliente** (mais simples): fork/deploy separado com o `config.js` do cliente
  e secrets próprios. Recomendado no início.
- **Um Worker multi-tenant** (escala): resolver o tenant pelo domínio — evolução futura
  (ver `docs/saas/02-multi-segmento.md`).

Este runbook cobre o caminho **um Worker por cliente**.

---

## O que muda por tenant (mapa)

| Camada | Arquivo/lugar | O que trocar |
|---|---|---|
| Config front | `assets/config.js` | `SUPABASE_URL`, `SUPABASE_KEY` (publishable), `CONDOMINIO`, `DOMINIO`, `WHATSAPP_ADMIN`, `TEL_PORTARIA` |
| Config build | `tenant.py` | identidade, endereço/CNPJ, síndico/subsíndico, `GESTAO`, `CONSELHO_*` |
| Marca | `estilo.css` (`:root`), `logo*.svg/png`, `favicon.*`, `apple-touch-icon.png` | cores e logotipos |
| Conteúdo | `pag_a/b/c.py` | textos institucionais (o que for específico do condomínio) |
| IA (RAG) | `rag/corpus/*.md` | documentos do novo condomínio (Regimento, Convenção, manuais…) |
| Banco | novo projeto Supabase | rodar todas as migrações + carregar as unidades |
| Secrets | Worker (Cloudflare) | chaves do tenant (ver abaixo) |
| Hardcoded no Worker | `src/index.js` | contatos/telefones nos prompts, `from` do e-mail, `FINANCEIRO` (ver passo 6) |

---

## Passo a passo

### 1. Supabase do cliente (~30 min)
1. Criar um **projeto Supabase novo** (região São Paulo). Anotar a **URL**, a **publishable
   key** (client-side) e a **service key** (secret).
2. No **SQL Editor**, rodar as migrações **na ordem** de `ARQUITETURA.md §6` — começar por
   `rag/schema.sql`, `db/cadastro.sql`, `db/politicas.sql` e seguir a lista até a última.
   Todas são idempotentes.
3. **Unidades do condomínio:** não use o `db/seed-unidades.sql` (é específico do Coral —
   Bali/Capri/Maldivas). Opções:
   - adaptar um script de seed com os blocos/andares/unidades do novo condomínio; ou
   - subir pela tela **Moradores → Importar planilha** (.xlsx/.csv) depois do deploy.
4. **Auth → URL Configuration:** Site URL = `https://<dominio-do-cliente>`; Redirect URLs
   inclui `https://<dominio>/**` e `https://<dominio>/definir-senha`.
5. **Auth → SMTP:** configurar o Resend como SMTP (para convites/reset). Customizar o
   template "Invite user" com o link `{{ .SiteURL }}/definir-senha?token_hash={{ .TokenHash }}&type=invite`
   (ver `ARQUITETURA.md §7`).

### 2. Config e marca (~30 min)
1. **`assets/config.js`** — trocar `SUPABASE_URL`/`SUPABASE_KEY`/`CONDOMINIO`/`DOMINIO` e os
   contatos. (A `STORAGE_KEY` deriva sozinha da URL — não editar.)
2. **`tenant.py`** — identidade, endereço/CNPJ, gestão e conselhos.
3. **`estilo.css`** — as variáveis em `:root` (cores da marca). Trocar `logo*.svg`,
   `logo.png/webp`, `favicon.ico/svg`, `apple-touch-icon.png`.
4. `python build.py` para regerar as páginas.

### 3. IA / corpus (~30 min + processamento)
1. Colocar os documentos do novo condomínio em `rag/corpus/*.md` (Regimento, Convenção,
   manuais, FAQ). Cabeçalho opcional `FONTE:`/`NIVEL:` por arquivo.
2. Ajustar `rag/.env` para o **Supabase do cliente** (URL + service key) e a chave OpenAI.
3. `python rag/ingerir.py --pasta corpus`.

### 4. Valores ainda hardcoded no Worker (⚠️ conferir)
Hoje alguns dados do tenant estão embutidos em `src/index.js`. Ao clonar, revise/troque:
- **Telefones nos prompts da IA** — `(79) 98149-4415` (administração) e `(79) 99105-8273`
  (portaria) aparecem em várias `INSTRUCAO_*` e em textos de e-mail.
- **Remetente dos e-mails** — `Coral Village Residence <nao-responda@coralvillage.com.br>`
  (precisa de um domínio verificado no Resend do cliente).
- **URLs de fallback** — `https://coralvillage.com.br` (várias já usam `env.SITE_URL`; defina
  o secret **`SITE_URL`** e prefira-o).
- **`FINANCEIRO`** — a const com o demonstrativo é do Coral; zerar/substituir pelos dados do
  cliente (ou ligar a uma fonte de dados).
> **Melhoria recomendada** (reduz erro de clonagem): mover esses literais para um único
> objeto `TENANT`/secrets no Worker. Enquanto não feito, use este checklist.

### 5. Secrets do Worker (novo deploy)
`OPENAI_API_KEY`, `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, `RESEND_API_KEY`, `SITE_URL`.
Opcionais: `MODELO_CHAT`, `ORIGEM_PERMITIDA`. Só quando for ativar: WhatsApp,
`PSP_API_KEY` (cobrança/banco) e `ACESSO_API_KEY` (controle de acesso/facial — aba
Integrações; provedor + base_url ficam em `integracao_acesso`, a credencial no secret).

### 6. Deploy e domínio (~30 min)
1. Novo Worker no Cloudflare (ou nova conexão de repo). Push dispara o build.
2. **Custom Domain** `<dominio>` no Worker; apontar o DNS (nameservers no Cloudflare).
3. DNS de e-mail do Resend: **DKIM**, **SPF**, **MX** (subdomínio `send.`) e **DMARC**.

### 7. Acessos iniciais
1. **Superadmin** (vendedor): criar o usuário no Auth e
   `insert into perfis(id,nome,email,papel,ativo) select id,'Administrador do Sistema',email,'superadmin',true from auth.users where email='<email>' on conflict (id) do update set papel='superadmin';`
   Entrar em `https://<dominio>/admin-sistema` e **ligar/desligar os módulos** conforme o
   plano contratado.
2. **Primeiro síndico:** criar o login (via SQL/Auth) e setar `papel='sindico'`. A partir daí
   ele cria os demais logins pelo painel (aba Logins & papéis).

### 8. Verificação (checklist)
- [ ] Home pública e Coral Assist respondendo (nível público).
- [ ] Login funciona; síndico vê as abas dos módulos ativos.
- [ ] `admin-sistema` liga/desliga um módulo e a aba some/aparece.
- [ ] Reserva, chamado, encomenda, comunicado e cobrança criam e listam.
- [ ] E-mail de teste sai (advertência/comunicado) sem cair no spam.
- [ ] RLS: um morador de teste **não** vê dados de outra unidade.

---

## Tempo e custo
Onboarding técnico: ~2–3h por cliente (fora o corpus). Custo/cliente estabiliza em
~R$150–180/mês (Supabase + OpenAI por uso; Cloudflare/Resend compartilhados). Preço e
estratégia comercial: `docs/saas/00-estrategia.md` e `docs/REPLICACAO-COMERCIAL.md`.
