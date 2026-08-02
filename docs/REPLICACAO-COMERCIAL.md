# Replicação comercial e generalização

> Como transformar o portal do Coral Village num **produto vendável** para outros
> condomínios (cada um com suas particularidades) e, além disso, como **reaproveitar os
> módulos fora do nicho de condomínio**. Documento de estratégia + plano de execução.

---

## 1. Princípio central: separar o "motor" do "específico do cliente"

O sistema de hoje mistura três camadas que precisam ser **separadas** para virar produto:

1. **Motor (genérico, reutilizável):** autenticação por papéis, RLS por papel, RAG que
   cita a fonte, portal público + área logada, ocorrências/tickets, documentos privados
   com URL assinada, notificações por e-mail, build de site estático.
2. **Domínio "condomínio" (reutilizável entre condomínios):** unidades/blocos, moradores,
   advertências/multas, portaria, taxas, áreas comuns, reservas.
3. **Específico do Coral Village (não reutilizável):** nomes dos blocos (Bali/Capri/
   Maldivas), 192 unidades, taxas (R$395), CNPJ, logos, textos, corpus de documentos,
   integrações (DSC/GRUVI/Condfy), domínio.

**Meta:** empurrar tudo que é do item 3 para **configuração** (dados), não código. O
código vira o item 1 + 2, igual para todos os clientes.

---

## 2. Duas estratégias de replicação

### Opção A — "Fork por cliente" (rápido, recomendado para os primeiros clientes)

Cada condomínio ganha a **própria instância**: um repositório (a partir de um template),
um projeto Supabase, um Worker e um domínio. As particularidades ficam num arquivo de
configuração + dados semeados.

- **Prós:** simples, isolamento total (dado de um cliente nunca vaza para outro), zero
  risco multi-tenant, cada cliente pode ter customização pesada.
- **Contras:** manutenção multiplica (corrigir um bug = aplicar em N repos); provisionar é
  manual. Escala bem até ~10–20 clientes com automação de provisionamento.

### Opção B — "Multi-tenant único" (escalável, para quando houver volume)

Uma única instância serve todos os condomínios. Cada tabela ganha `condominio_id`
(ou schema por cliente no Postgres). O domínio/subdomínio identifica o tenant.

- **Prós:** um só deploy, um só banco, manutenção única, onboarding automatizável.
- **Contras:** exige rigor absoluto na RLS (todo dado filtrado por `condominio_id` +
  papel); um erro de política vaza entre clientes; migrações mais delicadas.
- **Como fazer:** adicionar `condominio_id` em todas as tabelas; `meu_condominio()` como
  função `security definer`; toda policy passa a exigir `condominio_id = meu_condominio()`;
  o Worker resolve o tenant pelo host/subdomínio e injeta nas queries.

### Recomendação por fase

| Fase | Clientes | Estratégia |
|---|---|---|
| Validação | 1–5 | **Opção A** com template + checklist manual |
| Crescimento | 5–20 | Opção A + **provisionamento automatizado** (script/CLI que cria repo, projeto Supabase, Worker e semeia dados) |
| Escala | 20+ | Migrar para **Opção B** (multi-tenant) |

---

## 3. Camada de configuração — o que extrair para dados

Criar um **`config/condominio.json`** (ou tabela `configuracao`) que centralize tudo que
hoje está hardcoded. Alvos concretos no código atual:

| Hoje (hardcoded) | Extrair para config |
|---|---|
| Nome, CNPJ, endereço, CEP (build.py, rodapé, RAG) | `nome`, `cnpj`, `endereco` |
| Logos e favicon (`logo-*.svg`, cores no `estilo.css`) | `branding` (logos + paleta) |
| Blocos e unidades (`seed-unidades.sql`) | `blocos[]`, gerador de unidades |
| Taxas (R$395, 15x 72,89) e regras (guia.html) | `taxas`, `regras` |
| Áreas comuns e reservas (estrutura/reservas) | `areas_comuns[]` |
| Telefones úteis, administradora, garantidora | `contatos` |
| Wi-Fi das áreas comuns | `wifi[]` |
| Domínio, Site URL do Supabase, canonical | `dominio` |
| Chaves publishable/URL do Supabase (painel.html, definir-senha.html, site.js) | `supabase` |
| Web3Forms access key, e-mail de contato | `formulario` |
| Corpus do RAG (`rag/corpus/`) | pasta de corpus por cliente |
| Papéis e labels | `papeis[]` (já genérico) |

**Regra prática:** se o `build.py` e os `pag_*.py` lerem esse JSON, gerar o site de um novo
condomínio vira "trocar o config + trocar o corpus + rodar o build". Hoje muitos desses
valores estão espalhados — o primeiro trabalho de produtização é **centralizá-los**.

---

## 4. Particularidades de cada condomínio — como acomodar

Cada cliente varia em pontos previsíveis. O produto precisa parametrizar:

- **Estrutura física:** nº de blocos, nomes, andares, unidades por andar, PCD → um
  **gerador de unidades** a partir do config (substitui o `seed-unidades.sql` fixo).
- **Taxas e cobrança:** valor, vencimento, garantidora (DSC ou outra), multas/juros.
- **Áreas comuns e reservas:** quais existem, taxas, horários, app de reserva (GRUVI ou
  outro).
- **Integrações:** ERP/administradora, boletos, controle de acesso facial, app de morador.
  Modelar como **conectores plugáveis** (interface comum, implementação por fornecedor).
- **Documentos:** cada condomínio tem convenção/regimento/atas próprios → **corpus por
  cliente** (o pipeline do RAG já é agnóstico; só troca a pasta de corpus).
- **Papéis:** o conjunto (morador, portaria, gestão, síndico...) tende a servir a maioria;
  deixar os **labels** e a visibilidade de blocos configuráveis.

---

## 5. Checklist para instanciar um novo condomínio (Opção A)

1. Criar repo a partir do **template** (`coral-village-residence` limpo de conteúdo).
2. Preencher `config/condominio.json` (§3) + trocar logos/paleta.
3. Criar projeto Supabase; rodar as migrações na ordem do handoff (§6 do ARQUITETURA).
4. Gerar/semear unidades a partir do config.
5. Montar o corpus (converter os documentos do cliente em `.md`, rodar `ingerir.py`).
6. Criar o Worker no Cloudflare, apontar o domínio, setar os 4 secrets.
7. Configurar Auth (Site URL + Redirect), template de convite, SMTP/Resend, DNS
   (SPF/DKIM/DMARC).
8. Criar o 1º login síndico; validar convite, RAG, ocorrências e documentos.

Automatizável num script/CLI de provisionamento — é o passo que destrava a Opção A em
escala.

---

## 6. Custos e precificação

**Custo por cliente (ordem de grandeza):** camadas gratuitas cobrem um condomínio típico.
- Cloudflare Workers: free tier generoso.
- Supabase: free até certo volume (banco + storage 1 GB + auth). Acima disso, plano pago
  por projeto — no multi-tenant, dilui num só projeto.
- OpenAI: embeddings + chat são centavos/mês em uso normal (o `gpt-4o-mini` é barato).
- Resend: free até 3k e-mails/mês; domínio verificado.

**Modelo de receita sugerido:** mensalidade por condomínio (SaaS), com faixas por nº de
unidades; setup inicial (migração de documentos + configuração). A margem é alta porque o
custo de infra é baixo — o valor está no **portal + IA documental + gestão pronta**.

---

## 7. Transcender o nicho — os módulos são genéricos

Tirando a linguagem "condomínio", o que existe é uma **plataforma de portal + IA
documental + gestão de ocorrências com papéis**. Os blocos reutilizáveis:

| Módulo do Coral | Generalização | Mercados |
|---|---|---|
| RAG que cita artigo/fonte | "Assistente que responde sobre os SEUS documentos, citando a origem" | Escritórios de advocacia, RH (políticas internas), escolas (regimento), clínicas (protocolos), franquias (manuais) |
| Auth + papéis + RLS | Controle de acesso multi-perfil pronto | Qualquer app com níveis de acesso |
| Portal público + área logada | Site institucional + área de membros | Associações, sindicatos, igrejas, clubes |
| Ocorrências + anexos + notificação | Sistema de tickets/registros com mídia e e-mail | Suporte, manutenção predial, zeladoria, ouvidoria |
| Documentos privados + URL assinada | Repositório de documentos por perfil | Contabilidade, jurídico, cooperativas |
| Convite por e-mail + definir senha | Onboarding de usuários | Qualquer SaaS |

**Como reaproveitar de forma simples:** empacotar o "motor" (§1, item 1) como um **starter
kit** — mesma stack (Cloudflare Worker + Supabase + OpenAI + Resend), com a camada de
domínio trocável. Para um mercado novo, troca-se o vocabulário (unidades→turmas,
moradores→alunos; ou unidades→salas, moradores→pacientes), o corpus e o branding — o motor
não muda.

**Produto genérico embrionário:** "**Portal + IA documental para organizações com
membros**". Condomínio é o primeiro vertical; escola, clínica, associação e sindicato são
os próximos, com o mesmo núcleo.

---

## 8. Roadmap de produtização (ordem sugerida)

1. **Extrair configuração** (§3) — tirar o específico do Coral do código. É o passo que
   habilita todo o resto.
2. **Gerador de unidades/estrutura** a partir do config (fim do `seed` fixo).
3. **Corpus por cliente** (o RAG já é agnóstico — formalizar a pasta por cliente).
4. **Template de repositório** limpo + **CLI de provisionamento** (Opção A em escala).
5. **Conectores plugáveis** para integrações (ERP, boletos, facial, app de reserva).
6. **Camada de tema/branding** (paleta + logos por config no `estilo.css`/build).
7. Quando houver volume: **migração para multi-tenant** (Opção B) com `condominio_id`.
8. Em paralelo: **piloto fora do nicho** (ex.: uma escola ou associação) reusando o motor,
   para validar a generalização.

---

## 9. Próximos passos práticos (quando retomarmos)

- Fazer um **inventário de hardcodes** (buscar no código todos os valores do Coral) e
  desenhar o schema do `config/condominio.json`.
- Refatorar `build.py`/`pag_*.py` para lerem o config (prova de conceito com 1 página).
- Criar o **repo template** e o script de provisionamento mínimo.
- Escolher o **2º vertical** (condomínio B real ou um piloto fora do nicho) para validar a
  separação motor × domínio × específico.

O sistema atual já é uma base sólida: a arquitetura (Worker + Supabase + RLS por papel +
RAG citando fonte) é exatamente a que se quer para um produto multi-cliente. O trabalho de
produtização é sobretudo **separar e parametrizar**, não reescrever.
