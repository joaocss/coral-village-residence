# Coral Village Residence — Arquitetura e Handoff Técnico

> Documento de referência para qualquer pessoa desenvolvedora dar continuidade ao
> projeto. Cobre o que é cada peça, onde fica, como funciona e como operar.
> Última atualização: 05/08/2026.

### Mapa da documentação

| Documento | Para quê |
|---|---|
| **`ARQUITETURA.md`** (este) | Visão geral: stack, infra, banco, Worker, RAG, deploy, segurança |
| **`MANUTENCAO.md`** | Manutenção nível dev: referência **módulo a módulo**, tarefas comuns, testes, troubleshooting |
| **`PROVISIONAMENTO.md`** | Runbook para **clonar o portal para outro condomínio** (passo a passo) |
| **`REPLICACAO-COMERCIAL.md`** | Estratégia de reuso/generalização comercial |
| **`MASCOTE.md`** | Especificação e prompt do mascote do Coral Assist |
| **`saas/`** | Estratégia SaaS, cronograma de onboarding, orçamentos |

---

## 1. Visão geral

Portal do condomínio **Coral Village Residence** (Barra dos Coqueiros/SE) com três
frentes integradas:

1. **Site institucional público** — 14 páginas estáticas geradas por build em Python.
2. **Coral Assist** — assistente de IA (RAG) que responde sobre o condomínio citando
   o artigo/documento de origem.
3. **Área logada** — autenticação por papéis, com um painel único (`painel.html`) que
   monta as abas conforme o papel do usuário e os **módulos ativos**. Cobre: moradores/
   funcionários, advertências/multas + jurídico, ocorrências, áreas comuns + reservas,
   chamados + manutenção, encomendas + visitantes, mural + enquetes + achados e perdidos,
   comunicados/documentos da administradora, contratos + licenças + base de conhecimento (IA),
   financeiro + cobrança, monitoramento e gestão de logins.

O portal é **modular**: cada módulo pode ser ligado/desligado por condomínio numa página
à parte (`admin-sistema.html`), acessível só ao papel **superadmin** (o "vendedor do
sistema"). Ver §7.

**IA além do RAG** (tudo na mesma conta OpenAI): redator de documentos, triagem de
chamados, leitura de etiqueta de encomenda por visão, assistente financeiro em linguagem
natural e régua de cobrança. Tudo roda com **custo próximo de zero** em camadas gratuitas
(Cloudflare Workers, Supabase, Resend) + uso da OpenAI por demanda.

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
├── painel.html            # Painel logado — monta as abas por papel + módulo (standalone)
├── admin-sistema.html     # Login do superadmin: liga/desliga de módulos (standalone)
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
│   ├── modulos-e-papeis.sql   # papéis novos + tabela `modulos` (liga/desliga)
│   ├── ...                     # demais migrações por módulo — lista e ORDEM completas em §6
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

Ponto de entrada `export default { fetch }`. Roteia por `url.pathname`. A maior parte
dos dados é lida/gravada **direto do painel pelo Supabase** (protegida por RLS); o Worker
existe para (a) o RAG e a IA, (b) o que exige a **service key** ou a **Admin API**, e (c)
envio de e-mail. Rotas:

| Grupo | Rota | Método | O que faz | Autorização |
|---|---|---|---|---|
| Coral Assist | `/api/chat` | POST | RAG público (embedding → pgvector → resposta citando artigo) | Público (logado libera nível `morador`) |
| Logins | `/api/admin/{listar,criar,atualizar,excluir}` | GET/POST | CRUD de logins/perfis (Admin API). **Oculta e bloqueia `superadmin`** | síndico/subsíndico |
| Advertência | `/api/admin/notificar` | POST | E-mail de advertência/multa (Resend) | síndico/subsíndico |
| Ocorrência | `/api/ocorrencia/notificar` | POST | E-mail ao síndico | portaria/síndico/subsíndico |
| Jurídico | `/api/juridico/notificar` | POST | E-mail do fluxo (encaminhado/retornado/disparado) a síndico+subsíndico+jurídico | síndico/subsíndico/jurídico |
| Administradora | `/api/comunicado/enviar` | POST | Comunicado por e-mail (todos/síndico/selecionados) | administradora/síndico |
| Redator IA | `/api/ia/redigir` | POST | Gera minuta (comunicado/ata/convocação/advertência/carta) | gestão/administradora/jurídico |
| Chamados | `/api/chamados/triar` | POST | Triagem IA (categoria+prioridade+resumo+sugestão, JSON) | autenticado |
| Encomendas | `/api/encomenda/notificar` | POST | Avisa o morador da encomenda (Resend) | portaria/gestão |
| Encomendas | `/api/encomenda/ler-etiqueta` | POST | **Visão IA**: lê a foto da etiqueta → rastreio/transportadora/unidade | portaria/gestão |
| Visitantes | `/api/visita/avisar` | POST | Push aos moradores da unidade quando a portaria registra a entrada (uma vez por visita, até 15 min depois, sem o nome do visitante) | portaria/supervisor/síndico |
| Financeiro | `/api/financeiro` | GET | Demonstrativo (const `FINANCEIRO` no Worker) | autenticado |
| Financeiro | `/api/financeiro/perguntar` | POST | Assistente NL sobre o demonstrativo + inadimplência das cobranças | autenticado |
| Cobrança | `/api/cobranca/sincronizar` | POST | **Ponto de conexão banco/PSP — inerte** até o secret `PSP_API_KEY` | supervisor/síndico |
| Cobrança | `/api/cobranca/regua` | POST | Gera a mensagem de cobrança por IA (tom conforme o atraso) | supervisor/síndico |
| Cobrança | `/api/cobranca/enviar` | POST | Envia a cobrança por e-mail (Resend) | supervisor/síndico |
| Contratos | `/api/contratos/{ingerir,chat}` | POST | Indexa/consulta contratos no RAG (nível `contrato`) | gestão |
| Base IA | `/api/ia/{ingerir,documentos,excluir,chat}` | GET/POST | Base de conhecimento incremental da gestão | gestão |
| Monitoramento | `/api/monitor/{acesso,dados}` | POST/GET | Loga acesso / agrega o dashboard | acesso: autenticado · dados: gestão |
| Logins | `/api/admin/ativar-moradores` | POST | Sem `itens`, mostra a situação do login de cada morador; com `itens` (`id` e `email`, até 10), cria o acesso e liga ao cadastro **sem enviar e-mail** | síndico/subsíndico/superadmin |
| Conta | `/api/conta/excluir` | POST | Registra o pedido de exclusão e avisa síndico e subsíndico | autenticado |
| IA | `/api/ia/sinalizar` | POST | Guarda a resposta marcada como errada | autenticado |
| Senha | `/api/senha/existe` | POST | "Esqueci a senha" — verifica e-mail cadastrado | Público |
| WhatsApp | `/api/whatsapp`, `/api/whatsapp/{testar,assinar,assinar-campo}` | GET/POST | Webhook + utilitários (protótipo) | webhook: Meta · resto: síndico |
| Legado | `/documentos/*` | GET | **Redireciona 302** para `documentos.html` | — |
| — | resto | — | Serve o site estático (`env.ASSETS.fetch`) | — |

**Autenticação server-side:** `usuarioDoToken()` valida o Bearer token no `/auth/v1/user`;
`papelDoUsuario()` lê `perfis.papel`; helpers `exigirAdmin()`/`papelGestao()`/`papelCobranca()`
restringem por papel. O front manda `Authorization: Bearer <access_token>` da sessão.

**Secrets do Worker** (Cloudflare → Settings → Variables and Secrets):
`OPENAI_API_KEY`, `SUPABASE_URL`, `SUPABASE_SERVICE_KEY`, `RESEND_API_KEY`.
Opcionais: `MODELO_CHAT`, `MODELO_EMBEDDING`, `ORIGEM_PERMITIDA`, `SITE_URL`.
**WhatsApp** (protótipo): `WHATSAPP_VERIFY_TOKEN`, `WHATSAPP_TOKEN`, `WHATSAPP_PHONE_ID`,
`WHATSAPP_APP_SECRET`, `WHATSAPP_API_VERSION`. **Cobrança** (quando conectar o banco/PSP):
`PSP_API_KEY` — enquanto ausente, `/api/cobranca/sincronizar` responde "não conectado".
**Retenção de visitantes** (opcionais): `VISITAS_RETENCAO_DIAS` (padrão 90, mínimo 30) e
`VISITAS_RETENCAO_AUTORIZACOES` (`1` também apaga pré-autorizações antigas; padrão desligado).
Mudar o prazo exige mudar a política, o RIPD, o aviso da portaria e o texto da ficha no painel.

**Agendamento** (`scheduled`, todo dia às 9h): alerta de vencimentos e `rodarRetencaoVisitas`,
que chama `visitas_aplicar_retencao` e apaga do Storage os arquivos da fila `fotos_a_apagar`.
Às 9h20, no mesmo agendamento: contratos de inquilino a vencer, chamados com mais de 72 h, defesas e
recursos de multa parados, lembrete de encomenda (até 10 aparelhos por dia) e limpeza de 90 dias das
respostas sinalizadas e dos pedidos de exclusão. São duas partes porque o plano gratuito da Cloudflare
corta em 50 chamadas por execução. Às 5h40 e 17h40 `avisarTrocaDePlantao`
lembra a portaria de conferir quem está sem saída; às 6h30 e 18h30 avisa também a sindicância,
se sobrou alguém. Só com o módulo `visitas_portaria` ligado.

---

## 6. Banco de dados (Supabase)

### Tabelas

| Tabela | Papel |
|---|---|
| `unidades` | 192 apartamentos (bloco_num/nome, andar, numero, identificador gerado; códigos externos DSC/GRUVI/Codify) |
| `moradores` | Pessoas por unidade (tipo proprietario/inquilino/dependente; cpf, email, telefone, principal, user_id) |
| `funcionarios` | Equipe própria/terceirizada |
| `perfis` | Papel de cada login. `id = auth.users.id`. Papéis: ver §7. Tem `unidade_id`, `email`, `ativo` |
| `modulos` | Módulos do portal (chave, rótulo, `ativo`, ordem). Liga/desliga pelo superadmin; o painel esconde as abas dos desligados |
| `advertencias` + `advertencia_provas` | Advertências/multas + provas (bucket `provas`; provas têm `tipo` imagem/video/documento e `nome`) |
| `juridico_solicitacoes` | Encaminhamentos de advertência/multa ao jurídico (status nova→em_andamento→retornada→concluida; `tipo`, `morador_id`, `resposta`) |
| `documentos_morador` | Docs anexados ao morador (bucket `docs-morador`) |
| `ocorrencias` + `ocorrencia_anexos` | Ocorrências da portaria (status aberta/tratando/fechada; bucket `ocorrencias`) |
| `documentos_portal` + `documento_portal_alvos` | Documentos na área logada, com **alcance** (todos/síndico/selecionados) e alvos por unidade (bucket `documentos-portal`) |
| `comunicados` + `comunicado_alvos` | Comunicados da administradora, mesmo modelo de alcance |
| `areas_comuns` + `reservas` | Áreas comuns (valor opcional, horário/duração, foto, critério de reserva) + agendamentos (bucket público `areas`) |
| `chamados` | Chamados do morador com triagem IA (categoria/prioridade/status/resposta) |
| `manutencao_preventiva` | Itens de manutenção com periodicidade e próxima data |
| `encomendas` | Entregas na portaria (rastreio, foto, recebido_por, retirada; bucket privado `encomendas`) |
| `visitantes` | Pré-autorização de visitante/prestador com código curto; `criado_por_nome` guarda quem autorizou |
| `pessoas_visitantes` + `visitas` | Quem entra pela portaria (nome, foto, documento) e cada entrada/saída com unidade e quem liberou. Autoria e horários vêm do banco |
| `visitantes_correcoes` | Valor anterior e novo de cada correção em visita ou cadastro de visitante; sai junto com a pessoa e na retenção |
| `visitantes_recorrentes` | Liberação que fica valendo para quem vem com frequência: pessoa, unidade, quem autorizou e validade (até 90 dias). A entrada vira uma linha comum de `visitas`, com `recorrente_id` |
| `eventos` + `convidados` | Festa da unidade e a lista de nomes com a hora de chegada, sem foto nem documento. Só leitura; grava por função. Some 90 dias depois do evento |
| `visitas_conferencias` | Conferência de quem ficou sem saída na troca de plantão (6h e 18h): continua dentro ou já saiu |
| `fotos_a_apagar` | Reservas de envio e fila de arquivos do bucket `visitantes` a remover pelo Worker |
| `mural_posts` | Mural de avisos (fixável) |
| `enquetes` + `enquete_opcoes` + `enquete_votos` | Votações (um voto por pessoa via `unique(enquete_id, usuario_id)`) |
| `objetos_perdidos` | Achados e perdidos (foto no bucket público `comunidade`) |
| `cobrancas` | Cobranças por unidade (competência/valor/vencimento/status/PIX/linha digitável/`id_externo`) |
| `financeiro_resumos` | Fechamento do mês (receita, saldo, observação, `publicado`). A transparência e o assistente usam o último publicado |
| `condominio_config` | Valores do condomínio por chave. Hoje só `cota`, que limita a multa; só o superadmin muda |
| `feriados` | Feriados de 2026 a 2028 para contar dias úteis (recurso de multa, encomenda). Completar antes de 2029 |
| `ia_sinalizacoes` + `pedidos_exclusao` | Respostas da IA marcadas como erradas e pedidos de exclusão de conta |
| `integracao_financeira` | Config do provedor de banco/PSP (linha única; credencial fica no Worker) |
| `monitor_perguntas` + `monitor_acessos` | Telemetria de uso do assistente e acessos |
| `ia_documentos` + `ia_versoes` + `ia_trechos` | Base de conhecimento (IA) incremental da gestão |
| `documentos` | **Vetores do RAG** (conteudo, fonte, documento, nivel_acesso, contrato_id, embedding vector(1536)) |

### Buckets de Storage

- **Privados** (URL assinada via `createSignedUrl`, RLS por `meu_papel()`): `provas`,
  `docs-morador`, `ocorrencias`, `documentos-portal`, `contratos`, `encomendas`, `visitantes`
  (só JPEG até 2 MB; envio só no caminho devolvido por `reservar_foto_visitante()`).
- **Públicos** (miniaturas/fotos exibidas direto): `areas`, `comunidade`.
  A escrita continua restrita à gestão/portaria por RLS; só a leitura é pública.

### Funções e RLS

- `meu_papel()` — retorna `perfis.papel` do usuário logado (`security definer`, evita
  recursão na RLS de `perfis`).
- `minha_unidade()` — retorna `perfis.unidade_id` (para o morador ver a própria unidade).
- `minha_situacao()`, `minha_moradia()`, `morando_desde()`: separam o proprietário que aluga
  (`dono_fora`) de quem mora (`residente_alugado`). Sem `moradores.nao_reside` marcado, todos são `comum`.
- `moradores_lista(unidade)`: lista sem CPF nem e-mail para portaria, jurídico e administradora, que não
  leem mais a tabela `moradores`.
- `advertencia_manifestar(id, texto)`: defesa ou recurso do morador, uma vez cada, dentro do prazo.
- `buscar_documentos(embedding, qtd, limite, niveis[])` — busca vetorial EXATA (sem
  índice ANN, pois com poucas linhas o ivfflat erra), filtrando por `nivel_acesso`.
- **Regra de ouro:** a política da tabela `perfis` **não** pode chamar `meu_papel()`
  (recursão infinita) — usa só `id = auth.uid()`.

### Matriz de acesso (resumo)

| Recurso | publico | morador | portaria | gestão/síndico | outros |
|---|---|---|---|---|---|
| Site + Coral Assist (nível publico) | ✅ | ✅ | ✅ | ✅ | — |
| Própria unidade / família | — | ✅ | — | ✅ (todas) | — |
| Documentos do portal (por alcance) | — | ✅ (destinados a ele) | ✅ | ✅ | administradora gerencia |
| Ocorrências | — | ❌ | registra + lê | vê tudo, edita, exclui | — |
| Advertências / multas | — | vê as da unidade | — | gerencia + encaminha ao jurídico | — |
| Jurídico (casos) | — | — | — | cria/dispara/imprime | **jurídico** analisa/devolve, vê provas |
| Áreas & reservas | — | reserva a própria | vê reservas | cadastra áreas + gerencia | supervisor idem |
| Chamados | — | abre/cancela os seus | — | gerencia + manutenção | — |
| Encomendas / visitantes | — | vê as suas, libera visitantes e cria eventos com lista | registra + confere; marca a chegada dos convidados | idem | — |
| Registro de visitas (módulo `visitas_portaria`) | — | vê as da unidade e os recorrentes liberados, sem foto nem documento | registra entrada e saída; cadastra, renova e encerra recorrente | síndico/subsíndico também corrige, preserva e exclui | supervisor igual à portaria |
| Mural / enquetes / achados | — | lê + vota | registra achados | publica/cria | administradora publica |
| Comunicados | — | recebe os destinados | — | envia | **administradora** envia |
| Financeiro (assistente) | — | ✅ (logado) | ✅ | ✅ | — |
| Cobrança | — | vê as suas + 2ª via | — | gerencia + régua | — |
| Logins & papéis | — | — | — | só síndico/subsíndico | — |
| Liga/desliga de módulos | — | — | — | — | só **superadmin** (`admin-sistema.html`) |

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
db/ocorrencias-portaria-propria.sql
db/documentos-portal.sql
db/contratos-licencas.sql
db/contratos-rag.sql
db/base-conhecimento-ia.sql
db/monitoramento.sql
db/modulos-e-papeis.sql      # papéis juridico/administradora/superadmin + tabela `modulos`
db/areas-reservas.sql
db/juridico.sql
db/juridico-v2.sql
db/juridico-provas.sql
db/administradora.sql
db/chamados.sql
db/portaria.sql
db/encomendas-v2.sql
db/financeiro-assistente.sql
db/comunidade.sql
db/cobrancas.sql
db/advertencia-provas-arquivo.sql
... (demais arquivos de db/ na ordem em que entraram no git)
db/seguranca-acesso.sql      # perfil ativo + alcance valendo tambem no bucket
db/seguranca-lote3.sql       # o que o morador grava (reservas, chamados, visitantes, família, votos),
                             # auditoria e consentimento como prova, RPCs da IA só para o Worker
db/seguranca-mfa.sql         # quem ativou o 2FA só tem acesso com a sessão em aal2 (também no Worker)
db/seguranca-lote4.sql
db/visitas-portaria.sql      # registro de visitantes; o módulo nasce desligado
db/visitas-correcoes.sql     # antes e depois das correções; redefine a retenção, rode depois da anterior
db/visitas-plantao.sql       # conferência de visitantes na troca de plantão
db/visitas-recorrentes.sql   # visitantes recorrentes; redefine a retenção e visitas_apos
db/eventos-convidados.sql    # festas com lista e autorização com período; redefine de novo as duas, rode por último
db/melhorias-ciclo-1.sql     # trava de reserva, auditoria por gatilho, papéis do supervisor
db/ciclo-2-antes.sql         # aluguel, rito da multa, encomendas, fechamento do mês; ANTES de publicar o código
db/ciclo-2-depois.sql        # fecha a leitura direta de moradores; DEPOIS de publicar e de todos recarregarem
                             # Reaplicou um arquivo anterior? Rode de novo os três últimos, nesta ordem.
```

**Testes do banco:** `bash db/testes/rodar.sh` sobe um Postgres do Supabase descartável no
Docker, aplica todas as migrações na ordem em que entraram no git e roda os testes pgTAP de
`db/testes/*.test.sql`. Não toca no banco de produção. Rode antes de aplicar qualquer
migração nova em produção.

Aplicar pelo **SQL Editor do Supabase** (copiar/colar) ou por `python db/aplicar.py <arquivo.sql>`
(exige `DATABASE_URL` em `db/.env`). Todas idempotentes (`if not exists`, `add column if
not exists`, `drop policy if exists`), então reexecutar é seguro. **Regra ao criar módulo
novo:** a migração dele deve dar `insert into modulos (...) on conflict do nothing` para
aparecer no liga/desliga, e a aba no `painel.html` deve ser _gated_ por `modOn('<chave>')`.

---

## 7. Autenticação, papéis, módulos e convite

- **Login:** `entrar.html` usa `supabase-js` com a chave publishable.
- **Papéis** (`perfis.papel`, constraint em `db/modulos-e-papeis.sql`):

  | Papel | O que faz |
  |---|---|
  | `morador` | Vê a própria unidade, reserva áreas, abre chamados, recebe comunicados, vê cobranças/2ª via, vota, pré-autoriza visitantes |
  | `portaria` | Ocorrências, encomendas, visitantes, achados e perdidos |
  | `gestao` | Conselho — leitura ampla (contratos, licenças, monitoramento, financeiro) |
  | `supervisor` | Cadastro de moradores/funcionários, áreas, chamados, cobrança |
  | `juridico` | Recebe encaminhamentos de multa, analisa, edita/cria, devolve ao síndico, vê as provas |
  | `administradora` | Comunicados e documentos por alcance |
  | `subsindico` | Mesmo acesso do síndico |
  | `sindico` | Vê tudo, gerencia logins, dispara/imprime notificações |
  | `superadmin` | **Vendedor do sistema** — só `admin-sistema.html` (liga/desliga módulos); **oculto** da gestão de logins do síndico |

- **Módulos (liga/desliga por condomínio):** tabela `modulos` (uma linha por módulo, com
  `ativo`). A página `admin-sistema.html` (login separado, só `superadmin`) alterna cada
  módulo. No `painel.html`, o início lê `modulos` e cada aba é filtrada por `modOn('<chave>')`
  — se a tabela não existir ainda, tudo fica ligado (retrocompatível). O `superadmin` é
  criado direto no banco (não pelo painel) e o `/api/admin/*` o **filtra e bloqueia**.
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
| Backup e restauração | `docs/BACKUP.md` |
| Testes a cada envio | `.github/workflows/verificar.yml` |
| Nova migração de banco | criar `db/*.sql` → rodar no SQL Editor |
| Migrar arquivos ao bucket | `python db/subir-documentos.py` |
| Trocar chave da OpenAI/Resend | atualizar o secret no painel do Worker (não mexe no código) |

---

## 10. Segurança — estado e resíduos

- **RLS ligada** em todas as tabelas de dados; acesso por papel.
- **Buckets privados** + URL assinada (nunca link público de arquivo sensível).
- **Repositório privado** (fecha vazamento de PDFs pelo GitHub, inclusive histórico).
- **Service key / chave OpenAI** só em secrets e `.env` locais.
- **Regra de ouro do Worker:** ele fala com o banco pela **service key**, que ignora a
  RLS. Logo, a autorização de rota é responsabilidade do Worker — token válido **não** é
  autorização. Toda rota da área logada passa por `exigirPerfilAtivo()` (perfil existente
  em `perfis` **e** `ativo = true`) ou por um gate de papel (`papelGestao`, `exigirAdmin`,
  `papelCobranca`), que hoje também herdam a checagem de `ativo` via `papelDoUsuario()`.
- **Nunca** escrever política nova como `to authenticated using (true)`: "tem token" não é
  "é morador". Um token do Supabase Auth criado direto na API com a chave publishable não
  tem linha em `perfis`. Use `perfil_ativo()` (ver `db/seguranca-acesso.sql`).
- **Alcance de documento vale para o arquivo, não só para a linha.** A política de
  `storage.objects` do bucket `documentos-portal` espelha a de `documentos_portal`; ao criar
  bucket novo com escopo por papel/unidade, replicar o mesmo espelhamento.

**Corrigido em 21/09/2026** (`db/seguranca-acesso.sql` + `src/index.js`), achados de uma
revisão de acesso:

| Brecha | Efeito | Correção |
|---|---|---|
| `perfis.ativo` nunca era verificado | login revogado seguia com o papel e o acesso de antes | `meu_papel()`/`minha_unidade()` exigem `ativo`; `papelDoUsuario()` devolve null |
| Rotas do Worker gated só por token válido (`/api/financeiro`, chamados, veículos, reservas, push) | qualquer identidade autenticada lia taxa condominial, saldo, receita e despesas por fornecedor | `exigirPerfilAtivo()` em todas elas (403) |
| `/api/chat` elevava para o nível `morador` com qualquer token | acervo restrito exposto a conta sem cadastro aprovado | elevação só com perfil ativo |
| `storage_docs_portal_ler` liberava o bucket inteiro a qualquer autenticado | morador comum listava e baixava (URL assinada) documento de alcance `sindico` | política do bucket espelha o `alcance` |
| `unidades`, `documento_portal_alvos` com `using (true)` | leitura por token sem perfil | passam a exigir `perfil_ativo()` |

- **Resíduo conhecido:** `POST /api/senha/existe` responde **sem autenticação** se um e-mail
  tem login no condomínio (e se está ativo). Serve à mensagem amigável do `entrar.html`, mas
  permite enumerar moradores. Decidir entre proteger com Turnstile ou uniformizar a resposta.
- **Verificar no painel do Supabase:** *Authentication → Providers → Email →* "Allow new users
  to sign up" deve estar **desligado**. O portal só cria login por convite; com o signup
  aberto, qualquer pessoa obtém um token válido pela chave publishable — as correções acima
  neutralizam o efeito, mas o signup aberto não tem uso legítimo aqui.
- **Pendência histórica:** rotacionar a chave OpenAI e a senha do banco que apareceram em
  prints antigos (higiene).

---

## 11. Roadmap / pendências

**Feito desde a v1** (05/08): módulos liga/desliga + superadmin; jurídico (fluxo ida-e-volta
com provas); administradora (comunicados/documentos por alcance); áreas comuns + reservas;
chamados + manutenção; portaria (encomendas com leitura de etiqueta por IA + visitantes);
mural/enquetes/achados e perdidos; financeiro (assistente NL) e cobrança/inadimplência
(semipronta); redator de documentos por IA.

**Pendências / próximos passos:**
- **Conectar banco/PSP** na cobrança: escolher provedor (Asaas/Gerencianet/Inter) no painel,
  pôr o secret `PSP_API_KEY` e implementar o provedor em `tratarCobrancaSincronizar` (hoje
  inerte). Puxaria saldo/baixas por `id_externo`.
- **Financeiro com histórico:** hoje a const `FINANCEIRO` no Worker é de um mês só. Alimentar
  mais meses ou ligar o assistente às despesas/cobranças lançadas para responder tendências.
- **WhatsApp:** protótipo validado; falta a **verificação da empresa no Meta** para entregar
  no Brasil (bloqueio administrativo, não de código).
- **Manuais** (morador e gestão) e **slide de apresentação** — atualizar com os módulos novos.
**A executar (levantado em 21/09/2026):**

1. **Aplicar `db/seguranca-acesso.sql`** no SQL Editor — fecha as brechas da §10. Fazer
   ANTES de subir documento de alcance `sindico`, senão o arquivo no bucket segue aberto.
2. **Merge da correção na `main`** — o Workers Builds publica sozinho.
3. **Conferir o signup do Supabase** (§10): *Authentication → Providers → Email* deve estar
   com "Allow new users to sign up" desligado.
4. **`python db/subir-documentos.py`** — sobe os documentos de manutenção e financeiro.
5. **Reingerir o Regimento Interno alterado** no RAG. O acervo indexado tem a versão
   anterior, e é dela que sai o horário errado da confraria:
   `python rag/remover_documento.py --listar` → remover o antigo → colocar o novo em
   `rag/corpus/` → `python rag/ingerir.py --pasta rag/corpus --nao-limpar`.
6. **Mascote do Coral Assist** — gerar pela `MASCOTE.md` e salvar em
   `imagens/coral-assist-mascote.png`.

**Resíduo aberto** (§10): `POST /api/senha/existe` responde sem autenticação se um e-mail
tem login no condomínio — decidir entre Turnstile ou resposta uniforme.
- Integrações externas: DSC (boletos), GRUVI (reservas), Codify (facial). Condfy é o sistema
  concorrente hoje em uso — este portal cobre o mesmo escopo e adiciona os diferenciais de IA.
- Fotos faltantes de áreas; `apple-touch-icon` do logo novo.

Para estratégia de reuso comercial e generalização, ver **`docs/REPLICACAO-COMERCIAL.md`**.
