# Estratégia SaaS — Plataforma multi-segmento

> Documento vivo. Estende `00-estrategia.md` (que trata só de condomínio) para **vários segmentos**
> (condomínio, escola, salão/serviços). Base: Coral Village em produção + Fase 1 já feita
> (`assets/config.js` e `tenant.py` como fonte única do tenant). Decisões com o João em 03/08/2026.

---

## 1. A ideia central: 3 camadas, não 3 produtos

O erro caro seria fazer um sistema por segmento. O certo é **um motor só**, parametrizado por
duas camadas de configuração. Nunca se dá `fork` por segmento — parametriza-se.

```
┌─────────────────────────────────────────────────────────────┐
│  MOTOR (código único, serve todos)                           │
│  painel.html · src/index.js (Worker/API) · db/*.sql (RLS)    │
│  rag/ (ingestão + níveis) · auth + papéis · RAG-cita-fonte   │
│  documentos privados · registros/ocorrências · notificações  │
└─────────────────────────────────────────────────────────────┘
              ▲                              ▲
   ┌──────────┴──────────┐        ┌──────────┴──────────┐
   │  PACOTE DE SEGMENTO │        │  TENANT (cliente)   │
   │  segmentos/<seg>.json│        │  tenants/<slug>.json│
   │  - módulos ligados  │        │  - marca (cores/logo)│
   │  - vocabulário/labels│       │  - domínio          │
   │  - papéis do segmento│       │  - projeto/pool Supa │
   │  - esqueleto de corpus│      │  - plano + módulos   │
   └─────────────────────┘        │  - contatos         │
                                  └─────────────────────┘
```

- **Motor** — não muda por cliente nem por segmento. Oferece *capacidades genéricas*: login com
  papéis, RAG que cita a fonte, área logada, documentos privados com URL assinada, registros
  (ocorrências), notificações por e-mail/WhatsApp, conteúdo financeiro só para logados.
- **Pacote de segmento** — decide *quais capacidades ligam* e *como se chamam*. Um condomínio tem
  "unidades / moradores / advertências"; uma escola tem "turmas / alunos / responsáveis / ocorrência
  pedagógica"; um salão tem "clientes / agendamentos / serviços". Mesmo módulo, rótulos e papéis
  diferentes.
- **Tenant** — a instância de um cliente: marca, domínio, banco (silo ou pool), plano, contatos.

**Regra de ouro:** um segmento novo = um `segmentos/<seg>.json` novo (labels + papéis + módulos +
esqueleto de corpus). **Zero código novo** no caminho feliz.

---

## 2. Os módulos do motor (o "menu" que cada segmento monta)

| Capacidade do motor | Condomínio | Escola | Salão/Serviços |
| --- | --- | --- | --- |
| Portal público + IA (RAG cita fonte) | Coral Assist | Assistente da escola | FAQ/atendimento |
| Login + papéis | morador…síndico | responsável…direção | cliente…dono |
| Cadastro de pessoas/unidades | unidades + moradores | turmas + alunos + responsáveis | clientes |
| Documentos privados (área logada) | atas, plantas, manuais | circulares, cardápio, boletins | políticas, tabela |
| Registros/ocorrências | ocorrências da portaria | ocorrência pedagógica | histórico do cliente |
| Sanções | advertências/multas | advertência disciplinar | — |
| Financeiro só logado | taxa/demonstrativo | mensalidade/2ª via | — (ou pacotes) |
| Contratos + IA sobre contratos | ✔ (gestão) | ✔ (secretaria) | — |
| Agenda/reservas | áreas comuns | eventos/calendário | **agendamento (núcleo)** |
| Notificação e-mail/WhatsApp | ✔ | ✔ | ✔ (lembrete de horário) |

Onde o motor **ainda não** tem o módulo (ex.: agenda de agendamento do salão), isso vira item de
roadmap do motor — construído uma vez, reaproveitado por todos os salões.

---

## 3. A decisão que muda a economia: tenancy em camadas

O `00-estrategia.md` travou **Silo** (1 Supabase por cliente) para o condomínio — certo, por LGPD.
Mas Silo custa ~US$25/mês de Supabase por cliente. Isso **fecha** para condomínio/escola (ticket
alto) e **quebra** para salão (ticket baixo): não dá para vender um plano de R$99 se o custo fixo
já é R$135 só de banco.

Solução: **oferecer os dois modelos e escolher por segmento/plano.**

| Modelo | Como funciona | Isolamento | Custo/tenant | Para quem |
| --- | --- | --- | --- | --- |
| **Silo** | 1 projeto Supabase por cliente | Físico (LGPD forte) | ~US$25 + IA | Condomínio, escola, planos altos, qualquer cliente com muito PII |
| **Pool** | 1 Supabase compartilhado; isolamento por `tenant_id` + RLS (ou schema por tenant) | Lógico (RLS) | fração de US$25 (10–20 tenants/projeto) | Salão e serviços de ticket baixo, pouco PII |

Regras de bolso para não errar o modelo:

- **PII sensível de menores (escola) → Silo, sempre.** ECA + LGPD pedem isolamento e retenção
  próprios.
- **Cliente que exige "meus dados no meu banco" → Silo** (vira argumento de venda premium).
- **Salão/autônomo de baixo ticket → Pool**, senão o preço não fecha.
- O motor é **o mesmo**: no Pool, toda tabela ganha `tenant_id` e a RLS filtra por ele; no Silo,
  não precisa (o banco já é do cliente). O código lida com os dois via uma flag do tenant.

> Migração Pool→Silo é um caminho de upgrade natural (cliente cresceu / quer isolamento): exporta o
> `tenant_id`, cria projeto novo, importa. Vale ter isso no roadmap, não no dia 1.

---

## 4. Onde concentrar a infraestrutura

**Compartilhado (1 conta, serve todo mundo) — plano de controle:**

- **Cloudflare** — 1 conta, 1 Worker multi-tenant (roteia por hostname → tenant), assets do motor,
  KV com o registro de tenants. Domínios dos clientes apontam para o mesmo Worker.
- **OpenAI** — 1 chave no servidor. Custo atribuído por tenant (contar tokens por `tenant_id`).
- **Resend** — 1 conta. Domínio de envio compartilhado ou por cliente (premium).
- **Repo único (o motor)** + `segmentos/` + `tenants/` + `db/` com manifesto de migrações.

**Por cliente (isolado) — plano de dados:**

- **Supabase** — Silo (projeto próprio) ou Pool (partilha um projeto). É aqui que mora o PII.
- **Marca + corpus** — cores/logo + os documentos que alimentam a IA daquele cliente.

O princípio: **plano de controle centralizado e barato; plano de dados isolado e atribuível.**
Você administra tudo de um lugar (repo + Worker + registro), mas o dado de cada cliente fica no
seu próprio compartimento.

---

## 5. Custos (ref. US$ ~R$5,40)

**Fixo compartilhado:** Cloudflare Workers US$5 + Resend US$20 ≈ **R$140/mês** (dá para começar no
free). Diluído entre todos os clientes.

**Marginal por cliente:**

| Modelo | Banco | IA (uso real) | Total marginal/mês |
| --- | --- | --- | --- |
| **Silo** | US$25 (~R$135) | R$5–30 | **~R$150–180** |
| **Pool** (15/projeto) | ~US$1,7 (~R$9) | R$3–20 | **~R$15–35** |

Ou seja: um salão no Pool custa ~R$25/mês para operar → um plano de R$99 tem margem enorme.
Um condomínio no Silo custa ~R$165 → o plano precisa ser R$249+ para sobrar.

---

## 6. Precificação por segmento

Cada segmento tem custo e disposição-a-pagar diferentes. Não é um preço só.

### Condomínio (Silo) — já definido em `00-estrategia.md`
Fundador R$199 (primeiros ~5) → depois Essencial R$249 / Completo R$449 / Plus R$699 por faixa de
unidades. Implantação R$800–2.500.

### Escola (Silo) — ticket mais alto, mais valor percebido
Muitos usuários (responsáveis + professores), comunicação crítica, financeiro de mensalidade.

| Plano | Perfil | Mensalidade | Inclui |
| --- | --- | --- | --- |
| Básico | até ~150 alunos | R$349 | Portal + comunicados + documentos + IA (regimento/calendário) |
| Completo | 151–500 | R$649 | + responsáveis/alunos, ocorrência pedagógica, 2ª via/mensalidade |
| Institucional | 500+ | R$1.190 | + multi-unidade, contratos, suporte prioritário, domínio próprio |

Implantação R$1.500–4.000 (corpus maior, integração com secretaria).

### Salão / serviços (Pool) — ticket baixo, volume, autoatendimento
O valor principal é **IA de atendimento no WhatsApp** + agenda. Custo de operar ~R$25.

| Plano | Perfil | Mensalidade | Inclui |
| --- | --- | --- | --- |
| Essencial | autônomo/1 unidade | R$79 | Página + FAQ/IA no WhatsApp + catálogo de serviços |
| Pro | salão pequeno | R$149 | + agendamento online, lembretes, histórico do cliente |
| Multi | rede/franquia | R$299 | + várias unidades, relatórios, domínio próprio |

Implantação R$0–500 (autosserviço quase todo).

**Diferencial em todos:** portal bonito + IA que cita a fonte + transparência. Não competimos em
"boleto/ERP" (Superlógica etc.); competimos em **experiência + atendimento automático**.

---

## 7. Como gerenciar tudo com o Claude Code (o plano operacional)

A meta é você operar dezenas de clientes de segmentos diferentes **sem virar refém de trabalho
manual**. O Claude Code é o seu "console de operações": você descreve a intenção, ele executa
seguindo runbooks versionados.

### Estrutura de arquivos-alvo

```
motor/ (o repo atual, genérico)
  src/index.js            Worker multi-tenant (roteia por hostname)
  painel.html             painel único, mostra módulos conforme o pacote
  db/                     migrações + manifesto (ordem + idempotência)
  rag/                    ingestão por níveis
segmentos/
  condominio.json         labels, papéis, módulos, esqueleto de corpus
  escola.json
  salao.json
tenants/
  coral-village.json      { segmento:"condominio", supabase:{modo:"silo",ref:...},
                            dominio, plano, modulos, marca, contatos }
  colegio-x.json
  studio-y.json
docs/
  runbooks/               passo-a-passo que o Claude Code segue
```

### Operações do dia a dia (o que você pede, o Claude faz)

| Você diz | Claude Code executa |
| --- | --- |
| "Novo cliente: salão, marca X, domínio Y" | cria/anexa banco (pool), aplica migrações, semeia papéis, ingere corpus, escreve `tenants/studio-y.json`, publica rota |
| "Cliente Z quer o módulo de advertências" | liga a flag no `tenants/z.json`, aplica a migração do módulo, valida RLS |
| "Atualiza o corpus do cliente W" | roda a ingestão só do tenant W (níveis certos) |
| "Novo segmento: clínica" | monta `segmentos/clinica.json` (labels/papéis/módulos) a partir dos módulos existentes |
| "Cliente cresceu, migrar Pool→Silo" | segue o runbook de migração (export por tenant_id → projeto novo → import → repontar) |
| "Sobe uma alteração no motor" | aplica em todos (código único), roda smoke test por tenant |

### Guarda-corpos (para escalar sem quebrar)

- **Migrações idempotentes + rastreadas** (`db/` roda na ordem, sabe o que já aplicou por tenant).
- **Segredos nunca no repo** — sempre secrets do Worker / `.env` local gitignored.
- **Isolamento verificável** — teste automatizado que garante que o tenant A não lê dado do B
  (crítico no Pool).
- **Corpus e marca versionados por tenant**, mas fora do código do motor.
- **Um runbook por operação** — o Claude Code segue o runbook, não improvisa em produção.

---

## 8. Roadmap (a partir do que já está pronto)

| Fase | Entrega | Estado |
| --- | --- | --- |
| **1** | `config.js` + `tenant.py` como fonte única (clonar = trocar config) | ✅ feito |
| **1.2** | prosa das páginas de conteúdo → config (tirar texto do Coral do `pag_*.py`) | parcial |
| **1.3** | manifesto de migrações (`db/*.sql` idempotente + ordem + registro do aplicado) | a fazer |
| **2** | `provisionar.py` (Supabase Management API: cria projeto/anexa pool, migra, buckets, 1º admin, ingere corpus, injeta config, deploy) | a fazer |
| **3** | `segmentos/` — extrair o pacote **condominio** e criar **escola** e **salao** (labels + papéis + módulos) | a fazer |
| **4** | Worker **multi-tenant** + registro de tenants (KV: hostname → tenant) | após ~10 clientes |
| **5** | Suporte a **Pool** no motor (tenant_id + RLS por tenant) para o salão | junto da Fase 3 (salão) |
| **6** | Super-admin + billing (Asaas/Stripe) + medição de uso de IA por tenant | quando houver receita recorrente |

**Ordem recomendada de negócio:** vender o **2º condomínio** primeiro (motor já provado, menor
risco) para validar a clonagem real → só então investir no pacote **escola** (Silo, ticket alto) →
**salão** por último, porque exige o modelo Pool no motor (mais engenharia) apesar do ticket menor.

---

## 9. LGPD por segmento (o que muda)

- **Condomínio:** condomínio é Controlador, plataforma é Operadora (já mapeado no `00-estrategia.md`).
- **Escola:** dados de **menores** → base legal e cuidado reforçados (ECA + LGPD art. 14),
  consentimento dos responsáveis, retenção específica, **Silo obrigatório**.
- **Salão:** PII leve (nome/telefone/histórico), mas ainda LGPD — no **Pool**, o isolamento é por
  RLS, então o teste de isolamento entre tenants vira controle de segurança **crítico** (é o que
  substitui a parede física do Silo).
- Comum a todos: DPA/contrato de Operador, lista de subprocessadores (Supabase região SP, OpenAI
  sem retenção/treino, Cloudflare, Resend), direitos do titular, DPO, plano de incidente.
  **Não sou advogado — o DPA e a política passam por jurídico.**

---

## 10. Resumo executivo

1. **Um motor, dois níveis de config** (segmento + tenant). Nunca forkar por segmento.
2. **Tenancy em camadas:** Silo (condomínio/escola/premium) e Pool (salão/baixo ticket) — é o que
   faz o multi-segmento fechar financeiramente.
3. **Plano de controle centralizado** (Cloudflare + OpenAI + Resend + repo) **× plano de dados
   isolado** (Supabase por cliente).
4. **Preço por segmento**, não único: condomínio R$249–699, escola R$349–1.190, salão R$79–299.
5. **Claude Code como console de operações:** intenção → runbook → execução, com migrações
   idempotentes, segredos fora do repo e teste de isolamento no Pool.
6. **Sequência:** provar clonagem no 2º condomínio → pacote escola → suporte a Pool + salão.
