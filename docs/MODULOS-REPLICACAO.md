# Catálogo de módulos — replicação por partes

> Como levar **partes** do Coral Village para outro projeto: escolher algumas
> funcionalidades e deixar outras de fora, sem quebrar o resto. Cada módulo é
> descrito pelas suas 4 "peças" (banco · Worker · painel · storage) e pelo que ele
> **depende**. Para clonar o sistema inteiro para outro condomínio, use
> [PROVISIONAMENTO.md](PROVISIONAMENTO.md); para entender cada módulo por dentro,
> [MANUTENCAO.md](MANUTENCAO.md); a arquitetura geral está em [ARQUITETURA.md](ARQUITETURA.md).

## Como o sistema é montado (mental model)

Toda funcionalidade é uma fatia vertical com até 4 peças:

| Peça | Onde vive | O que faz |
|---|---|---|
| **Banco** | `db/<modulo>.sql` | tabelas + RLS (deny-by-default) |
| **Worker** | `src/index.js` (handler + rota) | endpoints `/api/...` (e-mail, IA, integrações) |
| **Painel** | `painel.html` (`bloco-<modulo>` + `iniciar<Modulo>()`) | a UI da gestão/morador |
| **Storage** | bucket do Supabase | arquivos/fotos privados (URL assinada) |

O **liga/desliga** de cada módulo é a linha na tabela `modulos` + a entrada em `SECOES`
(gated por `modOn(chave)`). Desligar um módulo esconde a aba; **não** remove o código nem
as tabelas. Para *não incluir* um módulo em outro projeto, basta não copiar as 4 peças dele.

---

## 1) Núcleo mínimo (obrigatório em qualquer projeto)

Sem isto nada funciona — é a fundação de identidade, acesso e RLS.

| Peça | Arquivos |
|---|---|
| Banco | `db/cadastro.sql` (unidades, moradores, perfis) · `db/politicas.sql` (funções `meu_papel()`, `minha_unidade()` + RLS base) · `db/modulos-e-papeis.sql` (tabela `modulos` + toggle) · `db/seed-unidades.sql` (dados iniciais) |
| Worker | helpers de auth (`usuarioDoToken`, `papelDoUsuario`, `cabecalhoServico`, `responderJson`, `tratarOptions`) · `/api/admin/*` (gestão de logins) · `/api/senha/existe` |
| Painel | `iniciar()`, tela de login (`entrar.html`, `definir-senha.html`), `SECOES` + `montarAbas()`, helper `api()`, `admin-sistema.html` (superadmin liga/desliga módulos) |
| Config | `tenant.py` + `assets/config.js` (identidade/segredos do tenant) · `build.py`/`paginas.py` (gerador do site) |

**Papéis** (o conjunto vem do núcleo): `morador, portaria, gestao, supervisor, juridico,
administradora, subsindico, sindico` + `superadmin`. Num projeto novo, mantenha só os papéis
que usar — cada `bloco-*` decide sua visibilidade por papel em `SECOES`.

---

## 2) Catálogo de módulos (à la carte)

Cada linha é uma funcionalidade independente. "Depende de" lista o que precisa existir antes.

| Módulo (`chave`) | Banco | Worker (`/api/...`) | Painel (`bloco-*`) | Bucket | Depende de |
|---|---|---|---|---|---|
| **Ocorrências** (`ocorrencias`) | `ocorrencias.sql`, `ocorrencias-v2.sql`, `ocorrencias-portaria-propria.sql` | `ocorrencia/notificar` | `bloco-ocorrencias` | — | núcleo |
| **Advertências/multas** (`advertencias`) | `advertencias.sql`, `advertencia-provas-arquivo.sql` | — | `bloco-adv` | `advertencia-provas` | núcleo |
| **Jurídico** (`juridico`) | `juridico.sql`, `juridico-v2.sql`, `juridico-provas.sql` | `juridico/notificar`, `admin/notificar` | `bloco-juridico` | — | advertências |
| **Áreas & reservas** (`areas_reservas`) | `areas-reservas.sql`, `areas-v2.sql`, `reservas-notificacao.sql` | `reserva/notificar` | `bloco-areas`, `bloco-reservar` | `areas` (fotos) | núcleo |
| **Chamados + manutenção** (`chamados`) | `chamados.sql` | `chamados/triar` (IA) | `bloco-chamados` | — | núcleo |
| **Portaria: encomendas & visitantes** (`encomendas`) | `portaria.sql`, `encomendas-v2.sql`, `encomendas-privado.sql`, `encomendas-destinatario.sql` | `encomenda/notificar`, `encomenda/ler-etiqueta` (IA visão) | `bloco-portaria` | `encomendas` (privado) | núcleo |
| **Mural + enquetes + achados** (`mural`) | `comunidade.sql`, `enquetes-restricao.sql` | — | `bloco-mural` | — | núcleo |
| **Comunicados + docs da administradora** (`administradora`) | `administradora.sql`, `administradora-dashboard.sql` | `comunicado/enviar` | `bloco-administradora`, `bloco-comunicados` | — | núcleo |
| **Documentos do portal** (`documentos`) | `documentos-portal.sql`, `documentos-categoria.sql` | — | `bloco-docs` | `documentos` | núcleo |
| **Contratos + IA** (`contratos`) | `contratos-licencas.sql`, `contratos-rag.sql` | `contratos/chat`, `contratos/ingerir` | `bloco-contratos` | `contratos` | núcleo + RAG |
| **Licenças** (`licencas`) | `contratos-licencas.sql` | — | `bloco-licencas` | — | núcleo |
| **Base de conhecimento (IA)** (`base_ia`) | `base-conhecimento-ia.sql` | `ia/ingerir`, `ia/documentos`, `ia/excluir`, `ia/chat` | `bloco-ia` | — | núcleo + RAG |
| **Cobrança/inadimplência** (`cobranca`) | `cobrancas.sql` | `cobranca/regua` (IA), `cobranca/enviar`, `cobranca/sincronizar` (PSP, inerte) | `bloco-cobranca` | — | núcleo |
| **Assistente financeiro (IA)** (`financeiro`) | — (dados no Worker, const `FINANCEIRO`) | `financeiro`, `financeiro/perguntar` (IA) | `bloco-financeiro` | — | núcleo |
| **Monitoramento** (`monitoramento`) | `monitoramento.sql` | `monitor/acesso`, `monitor/dados` | `bloco-monitor` | — | núcleo |
| **WhatsApp (IA)** (`whatsapp`) | — | `whatsapp`, `whatsapp/testar`, `whatsapp/assinar*` | `bloco-whatsapp` | — | Coral Assist |
| **Integração de acesso/facial** (`integracoes`) | `integracao-acesso.sql` | `acesso/sincronizar` (inerte) | `bloco-integracoes` | `moradores-fotos` | núcleo + foto do morador |
| **Auditoria** (`auditoria`) | `auditoria.sql` | — | `bloco-auditoria` | — | núcleo (opcional em todos) |

### Coral Assist (RAG público) — não é um `modulo` toggle, é uma base

O assistente do site vive fora da tabela `modulos`: Worker `/api/chat` + `responderRag()` +
pgvector no Supabase + corpus em `rag/`. Reusado por WhatsApp, Contratos e Base de Conhecimento.
Para levar a IA a outro projeto, copie `rag/`, os endpoints `/api/chat`, o prompt e o
esquema pgvector; o resto é conteúdo (corpus).

---

## 3) Camadas transversais (opcionais, cortam vários módulos)

Não são "abas": ligam em cima do que já existe.

| Camada | Peças | Depende de |
|---|---|---|
| **Foto/identificação do morador** | `db/morador-foto.sql` (bucket `moradores-fotos` privado) · caixa `mf-*` no cadastro + card `dm-*` · `db/consentimentos.sql` | núcleo + cadastro |
| **LGPD** | `privacidade.html` (`pag_lgpd.py`) · `db/consentimentos.sql` · `docs/LGPD-RIPD.md`, `docs/LGPD-PLANO-INCIDENTE.md` · campos `encarregado`/`email_privacidade` no `tenant.py` | núcleo |
| **PWA (instalável + push)** | `manifest.json`, `sw.js`, ícones · `db/push-subscriptions.sql` · `/api/push/chave|inscrever|cancelar` + `enviarPushParaPapeis` · botão `pushInit()` | núcleo (push exige VAPID) |
| **Anti-bot (Turnstile)** | `verificarTurnstile()` + `/api/turnstile/site` no Worker · widget em `assets/site.js` | Coral Assist (exige chaves Turnstile) |
| **2FA (MFA/TOTP)** | `bloco-seguranca` + `exigirMfaSeNecessario()` (usa `sb.auth.mfa`) | só Supabase Auth |
| **Auditoria** | `db/auditoria.sql` + helper `registrarAuditoria()` (fire-and-forget) | núcleo |

Todas seguem o padrão **inerte**: sem o segredo/tabela, a peça não quebra o sistema — só
fica desligada (push sem VAPID, Turnstile sem chave, auditoria sem tabela, PSP sem key).

---

## 4) Grafo de dependências (resumo)

```
núcleo (cadastro + politicas + modulos)
 ├─ ocorrencias
 ├─ advertencias ─→ juridico
 ├─ areas_reservas (→ reservas p/ morador)
 ├─ chamados
 ├─ encomendas (portaria)          [+ foto do morador p/ visitante/facial]
 ├─ mural (+ enquetes)
 ├─ administradora (+ dashboard: lê moradores/reservas/chamados/cobrancas)
 ├─ documentos
 ├─ contratos ─→ (RAG)             licencas
 ├─ base_ia ─→ (RAG)
 ├─ cobranca / financeiro
 ├─ monitoramento
 ├─ whatsapp ─→ (Coral Assist)
 └─ integracoes (acesso/facial) ─→ foto do morador

transversais: foto+consentimento · LGPD · PWA/push · Turnstile · MFA · auditoria
```

Regra prática: **um módulo nunca depende de outro módulo "irmão"**, só do núcleo — exceto
os pares explícitos acima (jurídico←advertências, reservas←áreas, dashboard-administradora
lê tabelas de outros módulos, WhatsApp/Contratos/Base←Coral Assist).

---

## 5) Receita: levar UM módulo para outro projeto

1. **Banco:** rode os `.sql` do módulo no Supabase do projeto de destino (ver coluna "Banco").
   As RLS usam `meu_papel()`/`minha_unidade()` — garanta que o **núcleo** já foi aplicado.
2. **Worker:** copie os handlers e as rotas `/api/...` do módulo para o `src/index.js` de destino
   (e os secrets que ele use — ex.: `RESEND_API_KEY` p/ e-mail, `OPENAI_API_KEY` p/ IA).
3. **Painel:** copie o `<div id="bloco-<modulo>">` e a função `iniciar<Modulo>()`; adicione a
   linha em `SECOES` (com a regra de visibilidade por papel) e a chamada `if (mostrar(...)) ...`.
4. **Storage:** crie o bucket (se houver) com o `.sql` do módulo (buckets nascem privados).
5. **Toggle:** insira a linha em `modulos` (ou deixe ligado por padrão — sem a linha, `modOn`
   retorna ligado por retrocompatibilidade).
6. **Teste** com o harness de stub do Supabase (ver MANUTENCAO.md → "Testar com stub").

## 6) Montar um projeto novo escolhendo módulos

1. Comece pelo **núcleo mínimo** (seção 1) + `tenant.py`/`config.js` do novo cliente.
2. Escolha os módulos da seção 2 que fazem sentido para o segmento (condomínio ≠ escola ≠ salão).
3. Ligue as camadas transversais que quiser (LGPD é recomendada sempre que houver PII).
4. Respeite as dependências da seção 4 (ex.: não leve `juridico` sem `advertencias`).
5. Rode as migrações na ordem: núcleo → módulos → transversais.

> Para o segmento/tenant como configuração (não como fork), ver a estratégia em
> `docs/saas/` — a ideia é **parametrizar** (`segmentos/<seg>.json` + `tenants/<slug>.json`),
> nunca duplicar o código por cliente.
