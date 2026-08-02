# Coral Village Residence — Arquitetura e Handoff Técnico

> Documento de referência para qualquer pessoa desenvolvedora dar continuidade ao
> projeto. Cobre o que é cada peça, onde fica, como funciona e como operar.
> Última atualização: 02/08/2026.

---

## 1. Visão geral

Portal do condomínio **Coral Village Residence** (Barra dos Coqueiros/SE) com três
frentes integradas:

1. **Site institucional público** — 14 páginas estáticas geradas por build em Python.
2. **Coral Assist** — assistente de IA (RAG) que responde sobre o condomínio citando
   o artigo/documento de origem.
3. **Área logada** — autenticação por papéis, painel de gestão (moradores, funcionários,
   advertências/multas, ocorrências da portaria, documentos privados, logins).

Tudo roda com **custo próximo de zero** em camadas gratuitas (Cloudflare Workers,
Supabase, Resend) + uso mínimo da OpenAI.

### Duas pastas irmãs

| Pasta | O que é | É repositório? |
|---|---|---|
| `coral-village-residence/` | Site + Worker + banco (migrações) + RAG. **É o produto.** | Sim — `joaocss/coral-village-residence` (**privado**) |
| `Coral-Village/` | Acervo de ~330 documentos oficiais (PDF/DOCX/XLSX) — fonte bruta para o corpus. | Não |

---

## 2. Stack e infraestrutura

| Camada | Tecnologia | Papel |
|---|---|---|
| Hospedagem + backend | **Cloudflare Worker** (`coral-village-residence`) | Serve o site estático e roda a API (`/api/*`) |
| Banco de dados | **Supabase** (Postgres + `pgvector`) | Dados relacionais, vetores do RAG, RLS por papel |
| Autenticação | **Supabase Auth** | Login, convites, papéis |
| Arquivos | **Supabase Storage** (buckets privados) | Provas, documentos do morador, anexos de ocorrência, documentos do portal |
| IA | **OpenAI** | Embeddings (`text-embedding-3-small`) + chat (`gpt-4o-mini`) |
| E-mail transacional | **Resend** (`@coralvillage.com.br`) | Convites, advertências, notificação de ocorrências |
| Formulário de contato | **Web3Forms** | Envio do form público sem backend próprio |
| Domínio | **coralvillage.com.br** | Registrado na Hostinger, DNS no Cloudflare |

**Contas** (ver memória/credenciais fora do repo):
- Cloudflare: `joao.sena.ufs@gmail.com` (Worker + DNS).
- Supabase: projeto **`ghavsszbgdpzdvzwyafu`** (nome "coral-village").
- GitHub: `joaocss/coral-village-residence` (privado).
- Domínio registrado na conta Hostinger `tarcisiomalta31@gmail.com`.

**Chave publishable do Supabase** (pública, client-side, pode versionar):
`sb_publishable_ufwM9EdPN6Ay7OZDfwSbfA_VqIHXd6I`. A **service key** e a **chave OpenAI**
NUNCA vão para o front nem para o Git — ficam em secrets do Worker e em `.env` locais.

---

## 3. Estrutura de pastas e arquivos

```
coral-village-residence/
├── build.py               # Gera os .html a partir dos módulos Python
├── pag_a.py               # Conteúdo: index, o-condominio
├── pag_b.py               # Conteúdo: normas, reservas, guia, documentos
├── pag_c.py               # Conteúdo: contato, coral-assist, transparencia, area-morador, governanca...
├── paginas.py             # Mapa arquivo->(titulo, descricao, corpo)
├── estilo.css             # CSS único do site
├── *.html                 # GERADOS pelo build (não editar à mão)
├── entrar.html            # Login (standalone, NÃO passa pelo build)
├── painel.html            # Painel logado (standalone)
├── definir-senha.html     # Define senha via convite (standalone)
├── assets/site.js         # JS do site público (menu, busca, chat, portões, sessão)
├── imagens/               # Fotos (jpg + webp)
├── documentos/            # PDFs/ZIPs — NÃO servidos ao público (.assetsignore); migrados ao bucket
├── src/index.js           # O Worker (API + static assets)
├── wrangler.jsonc         # Config do Worker
├── .assetsignore          # O que o Worker NÃO serve como site
├── db/                    # Migrações SQL + utilitários Python
│   ├── cadastro.sql           # unidades, moradores, funcionarios, perfis
│   ├── seed-unidades.sql      # 192 unidades (Bali/Capri/Maldivas)
│   ├── politicas.sql          # RLS + meu_papel()/minha_unidade()
│   ├── advertencias.sql       # advertencias + provas + docs do morador + buckets
│   ├── moradores-familia.sql  # RLS: morador gere a própria família + tipo 'dependente'
│   ├── ocorrencias.sql        # papel portaria + ocorrencias + anexos + bucket
│   ├── ocorrencias-v2.sql     # status + autor denormalizado
│   ├── documentos-portal.sql  # documentos_portal + bucket privado
│   ├── aplicar.py             # Aplica .sql via DATABASE_URL (db/.env)
│   └── subir-documentos.py    # Migra documentos/ -> bucket privado
├── rag/                   # Coral Assist (ingestão)
│   ├── schema.sql             # Tabela `documentos` (vetores) + função buscar_documentos()
│   ├── ingerir.py             # Lê corpus, fatia, embedda, grava no Supabase
│   ├── preparar_corpus.py     # Converte o acervo bruto em .md
│   ├── corpus/                # .md do corpus (gitignored) — 13 arquivos
│   ├── requirements.txt
│   └── .env                   # OPENAI_API_KEY, SUPABASE_URL, SUPABASE_SERVICE_KEY (gitignored)
└── docs/                  # Este documento e o de replicação comercial
```

### O `.gitignore` é uma allowlist

O padrão é `/*` ignorado, liberando explicitamente só o que deve ir ao repo. **Ao
adicionar um arquivo novo que precisa ser versionado, é preciso liberá-lo no
`.gitignore`.** Corpus (`rag/corpus/`) e `.env` ficam de fora de propósito.

---

## 4. Build do site estático

O site público é **gerado**, não editado à mão. Fluxo:

```
build.py + pag_a/b/c.py + paginas.py  --python build.py-->  *.html (14 páginas)
```

- **`build.py`** define `CABECALHO`, `RODAPE`, `montar_nav()`, `foto()`, o widget do
  Coral Assist e a função `gravar()`. Grava com `newline="\n"` (LF) e injeta a chave
  do Web3Forms.
- **`paginas.py`** mapeia `arquivo -> (titulo, descricao, corpo)`. O corpo vem de
  variáveis nos `pag_*.py`.
- O **menu** e as páginas ativas vêm de `MENU` e `PAGINAS_MENU` em `build.py`.

**Adicionar uma página nova:** criar a variável de corpo num `pag_*.py`, registrar em
`paginas.py`, (opcional) adicionar ao `MENU`, rodar `python build.py`, liberar o novo
`.html` no `.gitignore` e commitar.

**Páginas standalone** (`entrar.html`, `painel.html`, `definir-senha.html`) **não passam
pelo build** — são HTML+JS diretos que falam com o Supabase pelo browser.

---

## 5. O Worker (`src/index.js`)

Ponto de entrada `export default { fetch }`. Roteia por `url.pathname`:

| Rota | Método | O que faz | Autorização |
|---|---|---|---|
| `/api/chat` | POST | RAG do Coral Assist (embedding → busca pgvector → resposta citando artigo) | Público |
| `/api/admin/listar` | GET | Lista perfis/logins | síndico/subsíndico |
| `/api/admin/criar` | POST | Cria login (convite por e-mail ou senha) + perfil | síndico/subsíndico |
| `/api/admin/atualizar` | POST | Muda papel / unidade / ativo de um login | síndico/subsíndico |
| `/api/admin/excluir` | POST | Apaga auth user + perfil | síndico/subsíndico |
| `/api/admin/notificar` | POST | E-mail de advertência/multa (Resend) | síndico/subsíndico |
| `/api/ocorrencia/notificar` | POST | E-mail ao síndico ao registrar ocorrência (Resend) | portaria/síndico/subsíndico |
| `/documentos/*` | GET | **Redireciona 302** para `documentos.html` (evita 404 de links antigos) | — |
| resto | — | Serve o site estático (`env.ASSETS.fetch`) | — |

**Autenticação server-side:** `usuarioDoToken()` valida o Bearer token no `/auth/v1/user`
do Supabase; `papelDoUsuario()` lê `perfis.papel`; `exigirAdmin()` restringe a
síndico/subsíndico. O front manda `Authorization: Bearer <access_token>` da sessão.

**Secrets do Worker** (Cloudflare → Settings → Variables and Secrets):
`OPENAI_API_KEY`, `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, `RESEND_API_KEY`.
Opcionais: `MODELO_CHAT`, `MODELO_EMBEDDING`, `ORIGEM_PERMITIDA`.

---

## 6. Banco de dados (Supabase)

### Tabelas

| Tabela | Papel |
|---|---|
| `unidades` | 192 apartamentos (bloco_num/nome, andar, numero, identificador gerado; códigos externos DSC/GRUVI/Codify) |
| `moradores` | Pessoas por unidade (tipo proprietario/inquilino/dependente; cpf, email, telefone, principal, user_id) |
| `funcionarios` | Equipe própria/terceirizada |
| `perfis` | Papel de cada login. `id = auth.users.id`. Papéis: morador, portaria, gestao, supervisor, subsindico, sindico. Tem `unidade_id`, `email`, `ativo` |
| `advertencias` + `advertencia_provas` | Advertências/multas + provas (bucket `provas`) |
| `documentos_morador` | Docs anexados ao morador (bucket `docs-morador`) |
| `ocorrencias` + `ocorrencia_anexos` | Ocorrências da portaria (status aberta/tratando/fechada, autor denormalizado; bucket `ocorrencias`) |
| `documentos_portal` | Documentos oficiais na área logada (bucket `documentos-portal`) |
| `documentos` | **Vetores do RAG** (conteudo, fonte, documento, nivel_acesso, embedding vector(1536)) |

### Buckets privados de Storage

`provas`, `docs-morador`, `ocorrencias`, `documentos-portal` — todos privados. Acesso
por **URL assinada** (`createSignedUrl`) gerada no client autenticado; RLS em
`storage.objects` restringe por `meu_papel()`.

### Funções e RLS

- `meu_papel()` — retorna `perfis.papel` do usuário logado (`security definer`, evita
  recursão na RLS de `perfis`).
- `minha_unidade()` — retorna `perfis.unidade_id` (para o morador ver a própria unidade).
- `buscar_documentos(embedding, qtd, limite, niveis[])` — busca vetorial EXATA (sem
  índice ANN, pois com poucas linhas o ivfflat erra), filtrando por `nivel_acesso`.
- **Regra de ouro:** a política da tabela `perfis` **não** pode chamar `meu_papel()`
  (recursão infinita) — usa só `id = auth.uid()`.

### Matriz de acesso (resumo)

| Recurso | publico | morador | portaria | gestão/síndico |
|---|---|---|---|---|
| Site público + Coral Assist (nível publico) | ✅ | ✅ | ✅ | ✅ |
| Própria unidade / família | — | ✅ | — | ✅ (todas) |
| Documentos do portal | — | ✅ | ✅ | ✅ |
| Ocorrências | — | ❌ | registra + lê | vê tudo, edita status, exclui |
| Advertências | — | vê as da unidade | — | gerencia |
| Logins & papéis | — | — | — | só síndico/subsíndico |

### Ordem de aplicação das migrações

```
rag/schema.sql
db/cadastro.sql
db/seed-unidades.sql
db/politicas.sql
db/advertencias.sql
db/moradores-familia.sql
db/ocorrencias.sql
db/ocorrencias-v2.sql
db/documentos-portal.sql
```

Aplicar pelo **SQL Editor do Supabase** (copiar/colar) ou por `python db/aplicar.py <arquivo.sql>`
(exige `DATABASE_URL` em `db/.env`). As migrações são idempotentes (`if not exists`,
`drop policy if exists`).

---

## 7. Autenticação, papéis e convite

- **Login:** `entrar.html` usa `supabase-js` com a chave publishable.
- **Papéis:** definidos em `perfis.papel`. O `painel.html` mostra blocos conforme o papel.
- **Criação de login:** pelo painel (síndico) → Worker `/api/admin/criar` com a service
  key + Supabase Admin API. Duas modalidades: convite por e-mail (a pessoa define a
  senha) ou senha manual/gerada.
- **Fluxo de convite resistente a scanner de link** (importante): o Supabase manda o
  e-mail com link `{{ .SiteURL }}/definir-senha?token_hash={{ .TokenHash }}&type=invite`
  (template "Invite user" customizado no dashboard). A página `definir-senha.html` chama
  `supabase.auth.verifyOtp({ token_hash, type })` no **clique** — o scanner do Gmail (que
  só faz GET, não roda JS) não consome o token de uso único. Sem isso, dava `otp_expired`.
- **URL Configuration no Supabase Auth:** Site URL = `https://coralvillage.com.br`;
  Redirect URLs inclui `https://coralvillage.com.br/**`.

---

## 8. Coral Assist (RAG)

**Pipeline de resposta** (`/api/chat` no Worker):
1. Embedding da pergunta (OpenAI).
2. `buscar_documentos` no Supabase (pgvector) filtrando `niveis=['publico']`.
3. Monta contexto com os trechos (cada um rotulado com a fonte, ex.: `Regimento Interno · Art. 45`).
4. Chat (`gpt-4o-mini`) responde **só** com base nos trechos, **citando o artigo/§/inciso**
   no corpo. Sem trecho relevante → responde `{resposta:null}` (o site diz "não sei").

**Ingestão** (`rag/ingerir.py`):
- Lê `.md` do `corpus/` (cabeçalho opcional `FONTE:` e `NIVEL:`).
- Documentos jurídicos (≥3 linhas iniciando com `Art. N`) são **fatiados por artigo** e o
  `fonte` recebe o número (`rotular_trechos()`). Demais docs: fatiamento por tamanho.
- Gera embeddings em lote e grava na tabela `documentos` (limpa antes, salvo `--nao-limpar`).

**Manutenção do corpus:** editar/adicionar `.md` em `rag/corpus/` e rodar
`python ingerir.py --pasta corpus`. O corpus não é versionado (fica local).

---

## 9. Deploy e operações

- **Deploy:** push para o GitHub dispara o **Cloudflare Workers Builds** (auto-deploy).
  Funciona com o repo **privado** (GitHub App). Leva ~1–2 min.
- **Branches:** `main` é produção; `melhorias-portal` é a branch de trabalho, mantida em
  sincronia (fast-forward) com a `main`. Fluxo usual: commit na `melhorias-portal` →
  merge ff na `main` → push das duas.
- **`.assetsignore`** define o que **não** é servido como site: `.git`, `src`, `rag`,
  `db`, `*.py`, `*.md`, `documentos/` etc. (o `.git` de ~93 MB estourava o limite; os PDFs
  saíram do público).
- **E-mail (deliverability):** domínio verificado no Resend; DNS no Cloudflare com
  **DKIM** (`resend._domainkey`), **SPF** e **MX** no subdomínio `send.`, e **DMARC**
  (`_dmarc TXT v=DMARC1; p=none; ...`). Sem DMARC, o Gmail joga no spam.
- **Terminal do dono:** Windows PowerShell 5.1 (não aceita `&&`) — usar Git Bash para git.

### Runbook rápido

| Tarefa | Como |
|---|---|
| Publicar mudança no site | editar `pag_*.py`/`build.py` → `python build.py` → commit/push |
| Editar Worker ou páginas standalone | editar `src/index.js`/`painel.html` → commit/push |
| Atualizar o Coral Assist | editar `rag/corpus/*.md` → `python rag/ingerir.py --pasta corpus` |
| Nova migração de banco | criar `db/*.sql` → rodar no SQL Editor |
| Migrar arquivos ao bucket | `python db/subir-documentos.py` |
| Trocar chave da OpenAI/Resend | atualizar o secret no painel do Worker (não mexe no código) |

---

## 10. Segurança — estado e resíduos

- **RLS ligada** em todas as tabelas de dados; acesso por papel.
- **Buckets privados** + URL assinada (nunca link público de arquivo sensível).
- **Repositório privado** (fecha vazamento de PDFs pelo GitHub, inclusive histórico).
- **Service key / chave OpenAI** só em secrets e `.env` locais.
- **Resíduo conhecido:** os números do demonstrativo financeiro em `transparencia.html`
  ainda ficam no HTML público (revelados por sessão no client). Blindagem real = mover o
  demonstrativo para PDF na área logada e tirar os números do HTML.
- **Pendência histórica:** rotacionar a chave OpenAI e a senha do banco que apareceram em
  prints antigos (higiene).

---

## 11. Roadmap / pendências

- Migrar o financeiro da transparência para a área logada (ver §10).
- Perfis de visibilidade configuráveis pelo síndico (mostrar/ocultar seções).
- Integrações: DSC (boletos), GRUVI (reservas), Codify (facial), Condfy (já linkado).
- Fotos faltantes de áreas comuns; `apple-touch-icon` do logo novo.
- Financeiro/atas como documentos mensais no portal.

Para estratégia de reuso comercial e generalização, ver **`docs/REPLICACAO-COMERCIAL.md`**.
