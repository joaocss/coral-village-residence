# Cronograma de execução + Onboarding de cliente

> Como sair do estado atual (1 portal) para vender e entregar o 2º, 3º… condomínio.
> Modelo: **Silo** (1 Supabase por cliente). Ver decisões em `00-estrategia.md`.

## Parte A — Cronograma de preparação (antes do 1º cliente novo)

Sequência que entrega valor cedo e não constrói plataforma antes da hora.

### Fase 1 — Tornar o projeto clonável  ⏳ EM ANDAMENTO
Objetivo: subir um "condomínio demo" do zero em menos de 1 dia.
- [x] **1.1 `config.js` único do tenant** — Supabase URL/anon key, nome, telefones, domínio, STORAGE_KEY. Lado navegador. ✅
- [~] **1.2 Separar motor de conteúdo** — **feito:** `tenant.py` (lado build) com identidade, contatos e pessoas da gestão; cabeçalho/rodapé de todas as páginas e a página de Governança leem dele (rebuild = saída idêntica, git diff zero). **Pendente:** o corpo (prosa) das páginas de conteúdo (transparência, guia, o-condomínio, etc.) ainda tem texto específico do Coral em `pag_*.py`.
- [ ] **1.3 Manifesto de migrações** — `db/MIGRATIONS.md` + script que roda todos os `.sql` na ordem certa, idempotente.
- [ ] **1.4 Corpus por tenant** — pasta de corpus separada por cliente; ingestão aponta para a do cliente.
- [ ] **Marco:** provisionar um condomínio-demo completo a partir do template.

> **Para clonar hoje, edite:** `assets/config.js` (runtime), `tenant.py` (identidade/contatos/pessoas), `estilo.css` (cores/logo), o corpus da IA, e crie o projeto Supabase próprio. Falta parametrizar a prosa das páginas de conteúdo.

### Fase 0 — Hardening jurídico/operacional (em paralelo, sem código)
- [ ] Supabase **Pro** (backups diários, sem pausa) no projeto de produção.
- [ ] **MFA** nos consoles (Supabase, Cloudflare, OpenAI, Resend, GitHub).
- [ ] **Política de Privacidade** e **DPA/contrato de Operador** modelo (revisão jurídica).
- [ ] Definir **retenção** de dados (ocorrências, ex-morador) e rotina de descarte.
- [ ] Nomear **Encarregado (DPO)** e escrever o **plano de resposta a incidente**.

### Fase 2 — Piloto real + automação (ao fechar o 1º cliente novo)
- [ ] Fechar 1 cliente piloto com **Preço de Fundador** (R$199/mês, implantação simbólica).
- [ ] Rodar o **onboarding manual** (Parte B) e cronometrar cada etapa.
- [ ] Escrever o **`provisionar.py`** com base no que doeu no manual.

### Fase 3 — Plataforma (com 3–5 clientes)
- [ ] Worker multi-tenant + registro de tenants (KV hostname→projeto).
- [ ] Painel **super-admin** (status/uso de todos os clientes).
- [ ] **Billing** recorrente (Asaas/Stripe) + cobrança da implantação.

## Parte B — Runbook de onboarding (executar ao fechar um cliente)

Meta: **cliente no ar em 1 dia útil** (fora o tempo de coletar conteúdo). Marque o tempo real de cada passo para automatizar depois.

### 0. Comercial e dados (antes de tocar em código)
- [ ] Contrato assinado + **DPA** anexo.
- [ ] Coletar do síndico: nome do condomínio, nº de blocos/unidades, telefones/WhatsApp, e-mail da administração, logo, cores da marca (se houver), documentos normativos (regimento, convenção, manuais) e a planilha de moradores/unidades.
- [ ] Definir domínio: subdomínio da plataforma (grátis) ou domínio próprio do cliente.

### 1. Infra do tenant (Silo) — ~30 min
- [ ] Criar **novo projeto Supabase** na região São Paulo. Guardar URL, anon key e service key.
- [ ] Rodar as migrações na ordem (`db/MIGRATIONS.md`): schema, políticas (RLS), seed de unidades, ocorrências, advertências, documentos, contratos, RAG.
- [ ] Criar os **buckets** privados (provas, docs-morador, documentos-portal, ocorrencias, contratos).
- [ ] Ativar **SMTP (Resend)** no Auth do projeto para os convites por e-mail.

### 2. Config e marca — ~30 min
- [ ] Preencher o **`config.js`** do cliente (Supabase URL/anon key, nome, telefones, domínio, cores).
- [ ] Ajustar a **marca** (logo, favicon, cores em `estilo.css`).
- [ ] Gerar as páginas de conteúdo do condomínio (governança/transparência/guia/normas) com os dados dele.

### 3. Dados e IA — ~30 min + processamento
- [ ] Importar **moradores/unidades** (import em massa por planilha, no painel).
- [ ] Criar o **1º login de síndico** (via API admin / painel) e enviar convite.
- [ ] Colocar o **corpus** do cliente (regimento/convenção/manuais) e **ingerir** (embeddings). Valores financeiros → nível `morador`.
- [ ] Anexar contratos (a IA de contratos indexa sozinha ao salvar).

### 4. Deploy e verificação — ~30 min
- [ ] Deploy do Worker (1 por cliente no início) + **domínio/subdomínio** apontado no Cloudflare.
- [ ] Configurar os **secrets** do Worker (OpenAI, Supabase service key, Resend, SITE_URL, ORIGEM_PERMITIDA).
- [ ] **Checklist de fumaça:** login do síndico, criar login de morador, registrar ocorrência, abrir documento, perguntar taxa (deslogado ≠ logado), gerar relatório, área financeira só logado.

### 5. Entrega
- [ ] Handover: manual rápido do painel para o síndico + credenciais.
- [ ] Registrar o cliente no controle interno (planilha/registro de tenants).

## Riscos e lembretes
- **Login é caminho crítico:** qualquer mudança em `config.js`/session key deve manter o comportamento do Coral idêntico e ser testada antes do deploy.
- **Free tier não serve** para cliente pagante (Supabase pausa/limita) — usar Pro.
- **PDF escaneado** não é lido pela IA de contratos (precisa OCR) — avisar no onboarding.
