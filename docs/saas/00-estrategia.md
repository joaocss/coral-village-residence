# Estratégia SaaS — Plataforma de gestão condominial

> Documento vivo. Base: Coral Village Residence (em produção). Decisões tomadas com o João em 03/08/2026.
> Versão visual (Artifact): https://claude.ai/code/artifact/7e2a3fe5-c495-4aef-a45b-65e25b0c32f2
>
> **Extensão multi-segmento** (condomínio + escola + salão): ver `02-multi-segmento.md`
> (Artifact: https://claude.ai/code/artifact/29ac5469-394c-4c5f-b78f-84ac883dc2cf).

## Decisões travadas

| Tema | Decisão | Motivo |
| --- | --- | --- |
| **Multi-tenancy** | **Silo** — 1 projeto Supabase por condomínio | Segurança/LGPD: isolamento físico dos dados, raio de explosão contido, export/delete triviais |
| **Preço** | **Entrada baixo** ("Preço de Fundador") para ganhar clientes rápido; custo mensal deve ser coberto pelos primeiros 3–5 clientes | Tração inicial; validar antes de escalar |
| **Ordem de execução** | Começar pela **Fase 1** (config única + template) | Maior alavancagem técnica para clonar o produto |

## O ativo: motor vs. conteúdo

O código já é, na prática, **um motor genérico + a marca do Coral**. Virar produto = separar os dois.

- **Motor (não muda por cliente):** `painel.html`, `src/index.js` (Worker/API), `db/*.sql` (schema+RLS), `rag/` (ingestão/embeddings/níveis).
- **Conteúdo/marca (muda sempre):** `pag_*.py` (páginas de conteúdo), `estilo.css` (cores/logo), corpus da IA, config do condomínio (nome, telefones, domínio, projeto Supabase).

### O que hoje é "do Coral" (auditoria)
- Projeto Supabase `ghavsszbgdpzdvzwyafu`: em `assets/site.js`, `entrar.html`, `definir-senha.html`, `painel.html`.
- Domínio `coralvillage.com.br`: em ~18 arquivos (canonical/og + build.py + Worker).
- Nome, telefones ((79) 98149-4415 / 99105-8273): em quase todos.
- Cores da marca: `estilo.css` (`:root` — coral #E8604C, turquesa #17706F, marinho #10333D).

## Arquitetura-alvo (Silo)

- **1 Supabase por condomínio** (Postgres/Auth/Storage/pgvector). Escolher região **São Paulo/AWS** quando possível (LGPD).
- **Worker:** começar com **1 Worker por cliente** (deploy do template com env próprio + domínio — zero código de roteamento). Ao passar de ~10 clientes, unificar num Worker multi-tenant com **registro de tenants** (KV: hostname → projeto).
- **Compartilhado:** OpenAI (embeddings + chat) e Resend (e-mail), com chaves no servidor.

## LGPD (papéis e pendências)

- **Cada condomínio é o Controlador** dos dados dos moradores; **a plataforma é Operadora**.
- **Já feito (forte):** minimização (busca de morador não passa pela IA; financeiro/contratos atrás de login; RLS real); isolamento por Silo.
- **Pendente (jurídico/processo):**
  - DPA / contrato de Operador com cada condomínio (finalidade, segurança, subprocessadores).
  - Lista de subprocessadores: Supabase (região SP), OpenAI (API com retenção zero/não-treinamento), Cloudflare, Resend.
  - Base legal (execução de contrato + obrigação legal do condomínio) e registro de finalidade por dado.
  - Direitos do titular (acesso/correção/portabilidade/exclusão); retenção e descarte; Encarregado (DPO); plano de resposta a incidente + notificação ANPD.
  - **Não sou advogado:** DPA e política de privacidade passam por jurídico com foco em LGPD.

## Custos (produção, ref. USD ~R$5,40)

**Por condomínio (marginal):** Supabase Pro US$25 + OpenAI US$1–5 (+ domínio próprio opcional) ≈ **R$150/mês**.
**Compartilhado (fixo):** Cloudflare Workers US$5 + Resend US$20 ≈ **R$140/mês** (dá para ficar no free no início).

| Clientes | Custo total/mês | Custo por cliente |
| --- | --- | --- |
| 1 | ~R$290 | R$290 |
| 3 | ~R$590 | ~R$197 |
| 5 | ~R$890 | ~R$178 |
| 20 | ~R$3.140 | ~R$157 |

## Precificação

**Preço de Fundador (primeiros ~5 clientes):** plano único **R$199/mês**, implantação simbólica (R$0–300), **travado por 12 meses**. Cobre o custo já com 3 clientes (3×199 = R$597 ≈ custo R$590) e sobra margem com 5 (5×199 = R$995 vs R$890).

**Preço-alvo (após validar), por nº de unidades:**

| Plano | Faixa | Mensalidade | Inclui |
| --- | --- | --- | --- |
| Essencial | até ~60 un | R$249 | Portal + área do morador, documentos, ocorrências, Coral Assist |
| Completo | 61–150 un | R$449 | + moradores/import, advertências/multas/relatórios, transparência gated |
| Plus/IA | 151+ un | R$699 | + contratos/licenças, IA sobre contratos, domínio próprio, suporte prioritário |

Implantação (após fundadores): R$800–2.500 (migração + corpus + marca + domínio).
**Mercado:** Superlógica/Condofy/uCondo cobram por unidade ou pacotes de ERP financeiro. Diferencial nosso: **portal bonito + IA + transparência**, não boleto.

## Backlog de replicação (ordem de alavancagem)

1. **config.js único do tenant** (Supabase URL/anon key, nome, telefones, domínio, cores). — *Fase 1, em andamento*
2. **Separar motor de conteúdo** (dados do condomínio viram config/JSON).
3. **Manifesto de migrações** (script idempotente que roda `db/*.sql` na ordem).
4. **`provisionar.py`** (Supabase Management API: cria projeto, migra, buckets, 1º síndico, ingere corpus, injeta config, deploy).
5. **Registro de tenants** + Worker multi-tenant (só após ~10 clientes).
6. **Painel super-admin** + billing (Asaas/Stripe).
