# Coral Village Residence — Relatório de Manutenção (nível desenvolvedor)

> Guia de referência para **manter e evoluir** o portal. Vai módulo a módulo:
> tabelas, RLS, endpoints do Worker e funções do painel de cada um, mais os
> padrões do projeto, tarefas comuns e troubleshooting.
> Leia junto com **`ARQUITETURA.md`** (visão geral/infra) e **`PROVISIONAMENTO.md`**
> (clonar para outro condomínio). Última atualização: 05/08/2026.

---

## 1. Como o projeto é montado (modelo mental)

- **Front público**: 14 páginas **geradas** por `build.py` a partir de `pag_a/b/c.py` +
  `paginas.py`. Nunca edite os `.html` gerados — edite o Python e rode `python build.py`.
- **Área logada**: 3 páginas **standalone** (não passam pelo build) que falam direto com o
  Supabase pelo navegador: `entrar.html`, `painel.html`, `admin-sistema.html`
  (+ `definir-senha.html`). O grosso do sistema vive no **`painel.html`** (um arquivo com
  HTML + um `<script>` inline grande).
- **Backend**: o Worker `src/index.js` só entra quando é preciso: RAG/IA, service key,
  Admin API do Auth, ou envio de e-mail. **Todo o resto é CRUD direto no Supabase pelo
  painel, protegido por RLS.** Isso é chave: a segurança real está na **RLS**, não no front.
- **Banco**: Supabase (Postgres). Cada funcionalidade tem sua migração em `db/*.sql`.
  As migrações são **idempotentes** e rodadas no SQL Editor (ou `python db/aplicar.py`).

### Anatomia de um módulo

Um "módulo" do portal quase sempre é a soma de:

1. **Migração** `db/<modulo>.sql` — tabelas + RLS + (se houver) bucket. **Sempre** dá
   `insert into modulos(chave,...) on conflict do nothing` para o módulo aparecer no
   liga/desliga do superadmin.
2. **Aba no `painel.html`** — um `<div id="bloco-<x>" class="secao">` (HTML) + uma entrada
   no array `SECOES` dentro de `iniciar()` com `{ id, rotulo, mod: '<chave>', visivel: <regra de papel> }`
   + uma função `iniciar<X>()` chamada em `iniciar()` sob `if (mostrar('bloco-<x>'))`.
   A visibilidade final é `visivel && modOn('<chave>')`.
3. **(Opcional) endpoint no Worker** — só se precisar de IA, service key ou e-mail.

> **Regra de ouro:** ao criar um módulo, **registre-o em `modulos`** e faça a aba ser
> _gated_ por `modOn('<chave>')`. Foi um pedido explícito: todo módulo tem de ser
> ligável/desligável pelo superadmin.

---

## 2. Papéis e visibilidade

Papéis (`perfis.papel`): `morador`, `portaria`, `gestao` (conselho), `supervisor`,
`juridico`, `administradora`, `subsindico`, `sindico`, `superadmin`. A constraint está em
`db/modulos-e-papeis.sql`.

No `painel.html`, em `iniciar()`, calculam-se flags a partir de `PERFIL.papel`
(`ehGestor`, `ehMoradorComum`, `ehPortaria`, `admin = ehGestor||supervisor`, etc.) e o
array `SECOES` usa essas flags no campo `visivel`. Para expor uma aba a um papel, ajuste a
regra `visivel` da entrada correspondente. O `superadmin` é redirecionado para
`admin-sistema.html` logo no início de `iniciar()`.

Para **adicionar um papel novo**: (1) inclua na constraint em `db/modulos-e-papeis.sql`;
(2) adicione a `<option>` nos dois selects de criação de login e ao array `PAPEIS` em
`painel.html`; (3) trate a visibilidade nas `SECOES`; (4) se ele mexe em dados, escreva as
policies de RLS.

---

## 3. Referência módulo a módulo

> Formato: **chave do módulo** · aba · tabelas · RLS (quem pode) · endpoints · funções-chave
> no `painel.html` · migração.

### Núcleo (sem chave de módulo — sempre visível ao papel)
- **Moradores/Unidades/Funcionários** · abas "Moradores"/"Funcionários" · tabelas
  `unidades`, `moradores`, `funcionarios` · RLS: supervisor/síndico gerenciam, morador lê a
  própria unidade · funções `carregarUnidades`, `iniciarMoradoresPlus`, `carregarFuncionarios` ·
  `db/cadastro.sql` + `db/politicas.sql` + `db/seed-unidades.sql`.
- **Logins & papéis** · aba "Logins & papéis" (só síndico) · tabela `perfis` · via Worker
  `/api/admin/*` (Admin API + service key) · `carregarLogins`.

### `ocorrencias` · aba "Ocorrências"
- Tabelas `ocorrencias`, `ocorrencia_anexos` (bucket privado `ocorrencias`).
- RLS: portaria + síndico registram/leem; **morador não vê**; portaria lê só as próprias
  (`db/ocorrencias-portaria-propria.sql`).
- Worker: `/api/ocorrencia/notificar` (e-mail ao síndico).
- Painel: `iniciarOcorrencias`. Migração `db/ocorrencias.sql` (+ v2 + portaria-propria).

### `advertencias` · aba "Advertências e multas" (síndico)
- Tabelas `advertencias`, `advertencia_provas` (bucket privado `provas`; provas com `tipo`
  imagem/video/documento e `nome`), `documentos_morador`.
- Provas aceitam imagem/vídeo/arquivo; a coluna "Provas" abre por URL assinada (`verProvas`).
- Botão **"Encaminhar ao jurídico"** cria uma `juridico_solicitacoes` e chama
  `/api/juridico/notificar` (evento `encaminhado`).
- Worker: `/api/admin/notificar` (e-mail da advertência ao morador).
- Painel: `iniciarAdvertencias`, `carregarAdvertencias`, `encaminharJuridico`, `verProvas`.
- Migração `db/advertencias.sql` + `db/advertencia-provas-arquivo.sql`.

### `juridico` · aba "Jurídico" (jurídico + síndico)
- Tabela `juridico_solicitacoes` (status `nova→em_andamento→retornada→concluida→arquivada`).
- Fluxo ida-e-volta: síndico encaminha → jurídico edita/cria/**devolve** → síndico
  **dispara ao morador** (e-mail formal via `/api/admin/notificar`) e **imprime**. Cada
  transação notifica síndico+subsíndico+jurídico via `/api/juridico/notificar`
  (eventos `encaminhado`/`retornado`/`disparado`).
- O jurídico vê as **provas** do caso (`verProvasCaso`; RLS em `db/juridico-provas.sql`).
- Painel: `iniciarJuridico`, `carregarJuridico`, `salvarJuridico`, `dispararAoMorador`,
  `imprimirNotificacao`, `criarSolicitacaoJuridico`.
- Migração `db/juridico.sql` + `juridico-v2.sql` + `juridico-provas.sql`.

### `areas_reservas` · abas "Áreas & reservas" (gestão) e "Reservar área" (morador)
- Tabelas `areas_comuns` (valor opcional, `exige_horario`, `duracao_min`, `foto_caminho`,
  `criterio_reserva` varias/uma_bloqueia/intervalo + `intervalo_dias`), `reservas`
  (status solicitada/confirmada/recusada/cancelada). Bucket **público** `areas`.
- RLS: morador cria/cancela a própria (with check trava status em solicitada/cancelada —
  não se autoconfirma); síndico/portaria/supervisor gerenciam todas.
- Painel: `iniciarReservarMorador` (valida o critério de reserva no cliente),
  `iniciarAreasReservas`, `salvarArea`, `carregarReservasGestao`.
- Migração `db/areas-reservas.sql` + `areas-v2.sql`.

### `administradora` · aba "Administradora" + "Comunicados" (morador)
- Tabelas `comunicados` + `comunicado_alvos`; `documentos_portal` ganhou `alcance`
  (todos/sindico/selecionados) + `documento_portal_alvos`.
- RLS de leitura respeita o alcance (morador só vê o destinado a ele/à sua unidade).
- Worker: `/api/comunicado/enviar` (um e-mail por pessoa, em lotes de
  100; com `contar: true` só devolve a quantidade; com `email: false` só avisa no celular). Botão **"Gerar com
  IA"** usa `/api/ia/redigir`.
- Painel: `iniciarAdministradora`, `enviarComunicado`, `enviarDocumentoAlcance`,
  `carregarComunicadosMorador`, `redigirComIa`. Migração `db/administradora.sql`.

### `chamados` · aba "Chamados"
- Tabelas `chamados` (triagem IA: categoria/prioridade/status), `manutencao_preventiva`.
- Worker: `/api/chamados/triar` (IA classifica ao abrir).
- Painel: `iniciarChamados`, `abrirChamado`, `carregarChamados`, `carregarManutencao`.
- Migração `db/chamados.sql`.

### `encomendas` · aba "Encomendas & visitantes"
- Tabelas `encomendas` (rastreio, `foto_caminho`, `recebido_por`, retirada; bucket privado
  `encomendas`), `visitantes` (código curto, status autorizado/utilizado/cancelado).
- Worker: `/api/encomenda/notificar` (avisa o morador) e `/api/encomenda/ler-etiqueta`
  (**visão IA** lê a foto da etiqueta → rastreio/transportadora/unidade). A leitura começa sozinha quando a
  foto é escolhida ou tirada; uma foto nova troca o que veio da anterior e preserva o digitado.
  Quem pode usar: `PAPEIS_ENCOMENDA` em `src/index.js`, igual a quem vê o formulário no painel.
  O nome da etiqueta fica em `encomendas.destinatario` (`db/encomendas-destinatario.sql`). A unidade
  vem, nesta ordem, do bloco e apartamento lidos, do cadastro de moradores e das encomendas
  anteriores para o mesmo nome; só com o apartamento, a tela mostra os blocos para escolher.
- Painel: `iniciarPortaria`, `registrarEncomenda`, `lerEtiqueta`, `carregarEncomendas`,
  `gerarAutorizacao`, `carregarVisitantes`. Migração `db/portaria.sql` + `encomendas-v2.sql`.

### `visitas_portaria` · aba "Visitantes" (portaria, supervisor, síndico)
- Nasce desligado: a aba só aparece com `ativo = true` explícito (`VISITAS_ON`). Desligar o
  módulo esconde a aba e não apaga nada; a retenção continua rodando.
- Tabelas `pessoas_visitantes`, `visitas`, `fotos_a_apagar`; bucket privado `visitantes`.
  Regras do Regimento (arts. 11 e 13), autoria, horários e auditoria ficam em gatilhos.
- Gravação em três passos: `reservar_foto_visitante()` e envio da foto, pessoa, visita. O
  navegador nunca apaga arquivo: foto enviada e não usada vence na fila e o Worker remove.
- Morador: `visitas_da_minha_unidade()` (30 dias, sem foto e sem documento).
- Worker: `/api/visita/avisar` e `rodarRetencaoVisitas` (cron das 9h).
- Painel: `iniciarVisitas`, `vsBuscar`, `vsAbrirForm`, `vsAjustarForm`, `vsGravar`,
  `vsRenderDentro`, `vsAbrirFicha`, `vsGerarRelatorio`. Migrações `db/visitas-portaria.sql` e
  `db/visitas-correcoes.sql`, testes em `db/testes/visitas-*.test.sql`.
- Correções: gatilhos gravam o valor anterior e o novo em `visitantes_correcoes` (só a
  sindicância lê, ninguém altera). A auditoria não leva esses valores porque não se apaga.
- Troca de plantão: `db/visitas-plantao.sql` (`visitas_a_conferir`, `conferir_visita`, tabela
  `visitas_conferencias`), `vsRenderPlantao` no painel e `avisarTrocaDePlantao` no Worker. Se a
  escala mudar, ajuste `plantao_da_conferencia()` e os crons do `wrangler.jsonc`.
- Recorrentes: `db/visitas-recorrentes.sql` (tabela `visitantes_recorrentes`, coluna
  `visitas.recorrente_id`, gatilho `visitas_recorrente`, função `recorrentes_da_minha_unidade`).
  O gatilho `visitas_recorrente` precisa rodar antes de `visitas_regras`; a ordem é a
  alfabética dos nomes, então não renomeie. No painel: `vsCarregarRecorrentes`, `vsRecHtml`,
  `vsRecConfirmar`, `vsRecEntrar`, `vsRecGerenciar`. Sem a migration, `VS_REC_ON` fica falso e
  o cartão e a opção do formulário somem.
- `visitas-correcoes.sql` redefine `visitas_aplicar_retencao`, e `visitas-recorrentes.sql`
  redefine de novo essa função e `visitas_apos`. Se rodar `visitas-portaria.sql` outra vez,
  rode `visitas-correcoes.sql`, `visitas-recorrentes.sql` e `eventos-convidados.sql` em seguida,
  nessa ordem. Se rodar `seguranca-lote3.sql` outra vez, rode `eventos-convidados.sql` depois.
- Festas: `db/eventos-convidados.sql` (tabelas `eventos` e `convidados`, só leitura; gravação
  por `evento_salvar`, `evento_cancelar`, `evento_encerrar`, `convidado_chegada` e
  `convidado_extra`). O limite vem de `areas_comuns.max_convidados`, editável em Áreas &
  reservas. Redefine `visitantes_regras_morador`, `visitas_apos` e `visitas_aplicar_retencao`.
  No painel: `iniciarEventos`, `evRender`, `evSalvar`. A lista colada é separada por
  `assets/convidados.js`, com testes em `db/testes/convidados.test.mjs`. Sem a migration,
  `EV_ON` fica falso e o cartão não aparece.

### `mural` · aba "Mural"
- Tabelas `mural_posts`; `enquetes`+`enquete_opcoes`+`enquete_votos` (um voto por pessoa via
  `unique(enquete_id, usuario_id)`); `objetos_perdidos` (bucket público `comunidade`).
- RLS: todos os logados leem e votam; gestão/administradora publicam; portaria/gestão
  registram achados.
- Painel: `iniciarComunidade`, `carregarMural`, `carregarEnquetes`, `criarEnquete`,
  `carregarObjetos`. Migração `db/comunidade.sql`.

### `financeiro` · aba "Financeiro" (todos logados)
- **Sem tabela** — os números vêm da const `FINANCEIRO` no Worker (`/api/financeiro`).
- Worker: `/api/financeiro/perguntar` — assistente NL; monta contexto legível do
  demonstrativo + **agrega a inadimplência** lendo `cobrancas` com a service key.
- Painel: `iniciarFinanceiro`, `perguntarFinanceiro`. Migração `db/financeiro-assistente.sql`.
- **Para dar mais dados ao assistente**, edite a const `FINANCEIRO` (mais meses/itens) ou
  ligue-o a uma tabela de despesas.

### `cobranca` · aba "Cobrança" (gestão + morador)
- Tabelas `cobrancas` (competência/valor/vencimento/status/PIX/linha digitável/`id_externo`),
  `integracao_financeira` (config do provedor, linha única).
- RLS: morador vê as da própria unidade + 2ª via; gestão gerencia.
- Worker: `/api/cobranca/sincronizar` (**inerte** até `PSP_API_KEY`), `/api/cobranca/regua`
  (mensagem por IA, tom conforme atraso), `/api/cobranca/enviar` (e-mail).
- Painel: `iniciarCobranca`, `carregarCobrancas`, `lancarCobranca`, `abrirRegua`,
  `enviarRegua`, `carregarMinhasCobrancas`. Migração `db/cobrancas.sql`.
- **Conectar banco/PSP:** escolher o provedor no painel, setar `PSP_API_KEY` no Worker e
  implementar o provedor em `tratarCobrancaSincronizar` (concilia por `id_externo`).

### Contratos / Licenças / Base de Conhecimento (IA) / Monitoramento / Documentos
- `contratos`/`licencas`: `db/contratos-licencas.sql` + RAG de contratos
  (`db/contratos-rag.sql`, `/api/contratos/{ingerir,chat}`, nível `contrato`).
- `base_ia`: `db/base-conhecimento-ia.sql`, tabelas `ia_*`, ingestão incremental
  (`/api/ia/{ingerir,documentos,excluir,chat}`).
- `monitoramento`: `db/monitoramento.sql`, `/api/monitor/{acesso,dados}`, dashboard SVG.
- `documentos`: `documentos_portal` (com alcance) — leitura por todo logado conforme alcance.

### `whatsapp` · aba "WhatsApp" (subsíndico) — protótipo
- Webhook `/api/whatsapp` + utilitários. Bloqueado até verificação da empresa no Meta.

### Módulos & superadmin
- `admin-sistema.html`: login separado (só `superadmin`), lê/grava `modulos` (RLS: todos
  leem, só superadmin grava). O painel esconde as abas dos módulos com `ativo=false`.

---

## 4. Tarefas comuns de manutenção

| Tarefa | Como |
|---|---|
| Publicar mudança no site público | editar `pag_*.py`/`build.py` → `python build.py` → liberar `.html` novo no `.gitignore` → commit/push |
| Mexer no painel/Worker | editar `painel.html`/`src/index.js` → commit/push (deploy automático) |
| Criar módulo novo | migração com `insert into modulos` + aba `bloco-<x>` + `SECOES` (com `mod`) + `iniciar<X>()` gated por `modOn` |
| Atualizar o Coral Assist | editar `rag/corpus/*.md` → `python rag/ingerir.py --pasta corpus` |
| Dar mais dados ao assistente financeiro | editar a const `FINANCEIRO` no Worker (ou ligar a uma tabela) |
| Conectar banco/PSP na cobrança | provedor no painel + secret `PSP_API_KEY` + implementar `tratarCobrancaSincronizar` |
| Trocar chave OpenAI/Resend | atualizar o secret no painel do Worker (Cloudflare) — não mexe no código |
| Rodar uma migração | copiar o `db/*.sql` no SQL Editor do Supabase (idempotente) |

---

## 5. Testar localmente (padrão do projeto)

O painel fala com o Supabase real, então para testar sem tocar em produção usa-se um
**stub do `supabase`**:

1. Gerar uma cópia `_teste_painel.html` a partir de `painel.html`, substituindo os 4
   `<script src>` (config.js + supabase-js + xlsx + pdfjs) por um `<script>` que define
   `window.CVCONFIG`, `window.supabase.createClient` (mock _chainable_ com `.then`),
   `window.XLSX`, `window.pdfjsLib`. O mock devolve dados canned por tabela; parametrize por
   `?papel=` e `?off=` (módulos desligados).
2. Servir a pasta com `python -m http.server` via `preview_start` (launch.json em
   `Coral-Village/.claude` apontando `--directory ../coral-village-residence`) — navegar
   direto a `localhost` costuma ser bloqueado.
3. Chamar `iniciar()` e inspecionar o DOM/console. Apagar `_teste_painel.html` e o
   `launch.json` ao fim.

Validação estática sempre: `node --check src/index.js` e `node --check` no `<script>`
inline do painel (extraído por regex). **Lição:** globais de módulo no painel devem ser
`var` (não `let`) — `let` no topo do script pode dar TDZ quando uma função é chamada cedo.

---

## 6. Troubleshooting

| Sintoma | Causa provável | Ação |
|---|---|---|
| `relation "<tabela>" does not exist` / `column ... does not exist` | migração não rodada (ou parcial via "Run selected") | rodar o `db/*.sql` inteiro no SQL Editor |
| `violates check constraint "perfis_papel_check"` | papel novo sem a constraint atualizada | rodar `db/modulos-e-papeis.sql` |
| Aba não aparece para o papel certo | módulo desligado, ou regra `visivel` errada | ver `modulos` (superadmin) e a entrada em `SECOES` |
| Painel mostra versão antiga após deploy | cache do navegador | **Ctrl+Shift+R** |
| `/api/...` 403 | papel sem permissão no handler | conferir o `papel` e o gate do endpoint |
| E-mail não sai | `RESEND_API_KEY` ausente ou domínio/DNS | conferir secret + DKIM/SPF/DMARC no Resend |
| Assistente "não responde muita coisa" | dados finitos (um mês em `FINANCEIRO`) | alimentar mais dados; ver §3 `financeiro` |
| Deploy não sobe | build do Cloudflare falhou ou GitHub 5xx | reenviar o push; conferir Workers Builds |

---

Para **clonar o portal para outro condomínio**, ver **`PROVISIONAMENTO.md`**.
