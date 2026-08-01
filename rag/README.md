# Coral Assist — RAG (chat com IA)

Backend do assistente do portal: responde perguntas de moradores com base **apenas**
no acervo do condomínio, citando a fonte, e dizendo "não sei" quando não encontra.

## Arquitetura

```
Navegador (assets/site.js)
   │  POST /api/chat  { pergunta }
   ▼
Cloudflare Pages Function (functions/api/chat.js)   ← guarda a chave da OpenAI
   │  1. embedding da pergunta (OpenAI)
   │  2. busca trechos parecidos (Supabase pgvector)
   │  3. resposta baseada nos trechos (OpenAI)
   ▼
   { resposta, fonte }
```

Ingestão (offline, você roda quando os documentos mudam):

```
rag/ingerir.py  →  lê .md/.txt  →  divide em trechos  →  embeddings (OpenAI)  →  Supabase
```

## Setup — passo a passo (uma vez)

### 1. Supabase
1. Crie um projeto em https://supabase.com (free tier serve).
2. No **SQL Editor**, rode o conteúdo de [`schema.sql`](schema.sql) (cria a extensão
   `vector`, a tabela `documentos` e a função `buscar_documentos`).
3. Em **Project Settings → API**, anote:
   - `Project URL` → `SUPABASE_URL`
   - `service_role` key (secreta) → `SUPABASE_SERVICE_KEY`

### 2. OpenAI
1. Gere uma chave em https://platform.openai.com/api-keys.
2. **Nunca** cole a chave em chat, commit ou arquivo versionado.

### 3. Preparar o acervo (o que entra no RAG)
Use o script [`preparar_corpus.py`](preparar_corpus.py), que varre o acervo inteiro
(todas as subpastas), converte os documentos textuais para `.md`, pula plantas/CAD/
imagens, de-duplica (DOCX no lugar do PDF equivalente) e sinaliza PDFs escaneados
(sem texto) num `_relatorio.txt` para OCR posterior.

```bash
pip install "markitdown[all]"
python rag/preparar_corpus.py --raiz "C:\Users\JOAOSA\Claude\Projects\Coral-Village"
```
Saída padrão: `rag/corpus/` (já ignorada pelo git). Depois **revise** os `.md` gerados,
principalmente a 1ª linha `FONTE:` (rótulo citável ao morador). PDFs listados no
`_relatorio.txt` como "sem texto" precisam de OCR antes de entrar.

- Só **texto** entra: convenção, regimento, manual, anexos, atas, contratos, comunicados.
- **Fonte citável:** a 1ª linha `FONTE: ...` de cada `.md` é o que o assistente cita.
- Ponto de partida pronto: `coral_village_knowledge_base_v2.md` (base curada existente) —
  copie para a pasta do corpus se quiser incluí-la.

### 4. Ingestão local
```bash
cd rag
python -m pip install -r requirements.txt
cp .env.example .env        # depois edite rag/.env com suas chaves reais
python ingerir.py --pasta corpus
```
Reindexação apaga e recarrega a tabela. Use `--nao-limpar` para só acrescentar.

### 5. Backend no Cloudflare Pages
1. Conecte o repositório `joaocss/coral-village-residence` ao Cloudflare Pages
   (framework: **None**; build command vazio; output: raiz `/`). A pasta
   `functions/` é detectada e vira as rotas de API automaticamente.
2. Em **Settings → Environment variables (Production)**, defina como *secret*:
   - `OPENAI_API_KEY`
   - `SUPABASE_URL`
   - `SUPABASE_SERVICE_KEY`
   - (opcional) `MODELO_CHAT`, `MODELO_EMBEDDING`, `ORIGEM_PERMITIDA`
3. Faça um novo deploy para os secrets valerem.

### 6. Ligar o chat no site
Em [`assets/site.js`](../assets/site.js), defina o endpoint:
```js
var API_CHAT = "/api/chat";
```
Com isso o widget passa a usar o RAG real; em falha de rede, cai para a base local
de demonstração. Rode `python build.py` na raiz não é necessário (site.js é asset).

## Trocar a chave (do João → do condomínio)
Só troque o secret `OPENAI_API_KEY` no painel do Cloudflare e redeploye.
Nada no site ou no código muda.

## Custo e abuso (ler antes de expor publicamente)
O endpoint é público e consome créditos da OpenAI a cada pergunta. Antes de divulgar
aos moradores, proteja contra abuso:
- **Rate limiting** no Cloudflare (regra por IP em `/api/chat`).
- **Turnstile** (CAPTCHA invisível da Cloudflare) no envio do chat.
- Limites já embutidos: pergunta ≤ 500 caracteres, resposta ≤ 600 tokens.
Modelo padrão `gpt-4o-mini` + `text-embedding-3-small` mantêm o custo baixo.
