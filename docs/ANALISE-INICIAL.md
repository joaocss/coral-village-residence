# Análise inicial do projeto

Data: 28/11/2026. Branch analisada: `melhorias-portal` (commit `08adc87`, em dia com `origin`).

Leitura completa de `src/index.js`, das 46 migrações em `db/`, de `rag/`, do `painel.html`, das páginas standalone, de `assets/site.js`, `sw.js` e `manifest.json`. Nenhum arquivo foi alterado. Os achados marcados como confirmados foram conferidos no código ou no site em produção; os marcados "a confirmar" dependem do que foi de fato aplicado no banco de produção, que não foi consultado.

## Visão geral

O produto tem três frentes: site público gerado por `build.py`, Coral Assist (RAG) e painel logado com cerca de 20 módulos ligáveis por condomínio. O backend é um Cloudflare Worker de 3.088 linhas que serve o site e a API; quase todos os dados são lidos pelo navegador direto do Supabase com a chave publishable, então a RLS é a barreira real de segurança.

Pontos fortes: RLS ligada nas 46 tabelas; `perfis` sem política de escrita (morador não troca o próprio papel); funções security definer com `search_path` fixo; filtro de nível do RAG aplicado no servidor; webhook do WhatsApp com HMAC correto quando o secret existe; `esc()` usado de forma consistente no painel; nenhum segredo real no código nem no histórico do git; documentação de arquitetura e de replicação acima da média.

Pontos fracos: não há nenhum teste (nem de banco, nem de API); 21 migrações estão fora da ordem documentada e algumas conflitam entre si; várias regras existem só no cliente (2FA, módulos ligados); o Worker e o painel são arquivos únicos grandes, com muita duplicação.

## Prioridade 0: exposto agora

1. **Planilha de orçamentos pública.** `https://coralvillage.com.br/docs/saas/orcamentos-saas.xlsx` responde 200 (testado em 28/11). O `.assetsignore` exclui `*.md` mas não a pasta `docs`. Correção: acrescentar `docs` ao `.assetsignore`.
2. **XSS em `definir-senha.html:80-94`.** O `error_description` do hash da URL vai para `innerHTML`. Um link `coralvillage.com.br/definir-senha#error=<img src=x onerror=...>` enviado ao síndico roda script no domínio verdadeiro e lê o token de sessão do localStorage (inclui o refresh token). Correção: usar `textContent`.
3. **Login desativado continua funcionando.** `papelDoUsuario` (`src/index.js:1058`) e `meu_papel()`/`minha_unidade()` (`db/politicas.sql:6-15`) ignoram `perfis.ativo`. Um porteiro ou síndico desligado segue com acesso enquanto o token valer, tanto pela API quanto pelo Supabase direto.
4. **Síndico pode rebaixar ou apagar o superadmin.** `/api/admin/atualizar` e `/api/admin/excluir` (`src/index.js:1150-1172`) não olham o papel do alvo; o superadmin só fica escondido na listagem. O subsíndico também consegue excluir o síndico.
5. **Enumeração de e-mails e oráculo de CPF.** `/api/senha/existe` é público, sem limite, e usa `ilike` com curinga não escapado: `a*@*`, `ab*@*`... revela os e-mails cadastrados letra por letra. `/api/cadastro/solicitar` aprova sozinho quando CPF, nome e unidade batem e vincula o login a quem enviou.
6. **Documentos do portal sem alcance no Storage.** `db/documentos-portal.sql:34` libera leitura do bucket a qualquer autenticado. O morador lista o bucket e baixa um documento de alcance "síndico" ou de outra unidade.
7. **Webhook do WhatsApp aberto sem o secret.** Se `WHATSAPP_APP_SECRET` não estiver configurado, a validação devolve `null` e o POST é processado (`src/index.js:2605-2626`), permitindo disparar mensagens pagas e chamadas à OpenAI. Conferir se o secret existe no Worker.

## Prioridade 1: alto

- **Reservas:** o morador insere reserva já com `status='confirmada'` e `valor=0` (`db/areas-reservas.sql:72-75`). Chamados e visitantes têm o mesmo padrão (`db/chamados.sql:43-50`, `db/portaria.sql:76-79`).
- **2FA só no cliente:** `exigirMfaSeNecessario` (`painel.html:4758`) pede o TOTP, mas nenhuma política exige `aal2`; com a senha, a API do Supabase entrega tudo. Se a checagem der erro, o código libera.
- **XSS pelas respostas da IA:** `limparHtml`/`textoDeHtml` (`assets/site.js:476-506`) fazem `innerHTML` numa div solta, o que já dispara `onerror`; `limparHtmlIa` (`painel.html:4553`) não trata tag sem `>`. Um trecho envenenado no corpus vira script no site.
- **E-mail com remetente oficial para qualquer endereço:** `/api/reserva/notificar` (`src/index.js:1463`) aceita qualquer logado e um `solicitante_email` livre; `/api/admin/notificar` monta HTML sem escapar.
- **Superadmin com ALL em tudo** (`db/superadmin-acesso-total.sql`), inclusive apagar `auditoria` e ler contratos e CPFs. E o laço só cobre as tabelas que existiam quando rodou.
- **Ingestão que abre em vez de fechar:** `NIVEL:` inválido vira `publico` (`rag/ingerir.py:103`).
- **Bucket `encomendas`** (fotos de etiqueta com nome e endereço) só vira privado em `encomendas-privado.sql`, que não está na ordem documentada. A confirmar em produção.

## Prioridade 2: médio

- Rate limit só no `/api/chat`; leitura de placa, triagem e ingestões sem limite nem teto de payload. Em `contratos/ingerir`, o DELETE vem antes dos embeddings: se a OpenAI falhar, o contrato some do RAG.
- Filtros PostgREST montados por concatenação (`src/index.js:603, 634, 1158, 1605`).
- Erros internos do Supabase e da OpenAI devolvidos ao cliente no campo `detalhe`, inclusive no chat público.
- Módulos desligados continuam acessíveis pela API: `modOn` só esconde a aba, nenhuma RLS consulta `modulos`. Isso importa para o modelo comercial.
- Minimização LGPD: portaria, jurídico e administradora leem CPF, telefone e biometria de todos os moradores. Dependente edita ou apaga o titular (`db/moradores-familia.sql:15-27`). Auditoria aceita `papel` e `descricao` forjados; consentimento pode ser editado pela gestão.
- Voto em enquete encerrada ou com opção de outra enquete (`db/enquetes-restricao.sql`).
- Push: papel gravado na inscrição (quem é rebaixado segue recebendo), qualquer logado apaga qualquer endpoint, logout não cancela a inscrição.
- Service worker com `CACHE = "coral-v1"` fixo desde o primeiro commit e `site.js`/`estilo.css` servidos do cache primeiro: depois de um deploy o usuário pode rodar HTML novo com JS velho.
- Cron diário reenvia o mesmo alerta todo dia e engole erros sem log.

## Dívida técnica

- **Sem testes.** Prioridade para pgTAP: perfil inativo perde acesso; isolamento entre unidades em moradores, cobranças, encomendas e Storage; morador não cria reserva confirmada; anon não lê `documentos` nem pela RPC; reaplicar todas as migrações em sequência sem erro.
- **Migrações:** 21 arquivos fora da ordem de `ARQUITETURA.md`; a check constraint de papéis é redefinida em quatro arquivos e reaplicar `modulos-e-papeis.sql` depois de `engenheiro-manutencao.sql` remove o papel `engenheiro`; `db/aplicar.py` roda sem transação.
- **Worker:** 46 blocos repetidos de OPTIONS/405, cerca de 15 cópias da chamada de chat da OpenAI, nenhum timeout, sem try/catch global. Divisão sugerida: tabela de rotas com papéis, e módulos `auth`, `supabase`, `openai`, `email`, `rag`, `push`, `whatsapp`, `cron` e um por domínio.
- **Painel:** 465 KB com cerca de 5.100 linhas de JS num só `<script>`; `xlsx.js` (880 KB) e `pdf.js` (320 KB) carregam para todo papel, morador incluído; três renderizadores de resposta de IA quase iguais e cinco cópias da lógica de câmera.
- **Celular e acessibilidade:** 18 tabelas sem rolagem horizontal; 3 de 227 labels com `for`; botão de excluir com cerca de 16 px; branco sobre `#E8604C` com contraste 3,8:1.
- **Dados no código:** a const `FINANCEIRO` (abril/2026) no Worker exige deploy para atualizar e duplica `financeiro_lancamentos`; README desatualizado (ainda cita GitHub Pages).

## Caminho para as lojas

**Play Store (primeiro).** O caminho mais curto é uma TWA (Trusted Web Activity) gerada com Bubblewrap ou PWABuilder: o app abre o próprio site em tela cheia pelo Chrome, então sessão, câmera e Web Push continuam funcionando e o front é reaproveitado inteiro. Falta:

- `/.well-known/assetlinks.json` com o SHA-256 da chave de assinatura (também resolve o link do convite e da redefinição de senha abrindo no app);
- manifest com `id`, `start_url` apontando para a área logada, ícone maskable próprio (o atual tem cantos transparentes), screenshots e página offline;
- versionar o cache do service worker a cada deploy;
- corrigir a Prioridade 0 antes de distribuir.

Atenção ao prazo: conta pessoal nova no Google Play precisa de teste fechado com pelo menos 12 testadores por 14 dias antes de liberar produção. Conta de organização (CNPJ e D-U-N-S) evita essa etapa.

**App Store (depois).** TWA não existe no iOS, e um app que só embrulha o site tende a ser recusado pela diretriz 4.2. O caminho realista é Capacitor (o mesmo front com acesso nativo a câmera, Keychain e push) ou app nativo. O que preparar desde já:

- centralizar a URL base da API em `assets/config.js` (hoje há `fetch("/api/...")` relativo, que quebra fora do domínio);
- tirar a dependência de `location.replace("painel.html")` e quebrar o painel em módulos por aba;
- push com FCM/APNs além do Web Push (`push_inscricoes` precisa de coluna de plataforma e token);
- Universal Links (`apple-app-site-association`) e deep link no convite;
- versionar a API (`/api/v1`) para não quebrar app já instalado;
- levar 2FA e módulos para a RLS, porque o app também só vai poder confiar no banco.

**Decisão em aberto: um app por condomínio ou um app para todos.** O modelo atual é Silo (um Supabase por condomínio). Publicar um app por cliente esbarra na diretriz 4.2.6 da Apple (app feito de template precisa ser enviado pela conta do próprio cliente) e na política de conteúdo repetitivo do Google Play. Um app único da plataforma, em que o usuário escolhe o condomínio no primeiro acesso, exige um registro de tenants (domínio ou código para URL do Supabase e do Worker), que `docs/saas/00-estrategia.md` já prevê para depois de 10 clientes. Para o Coral sozinho, um app com a marca Coral resolve; a escolha só precisa ser feita antes do segundo cliente, mas afeta o nome do pacote Android, que não muda depois de publicado.

## Ordem sugerida das correções

1. Lote 1, rápido e sem risco: `docs` no `.assetsignore`, `textContent` no `definir-senha`, conferir o secret do WhatsApp e bloquear quando faltar.
2. Lote 2, autorização: `ativo` no Worker e na RLS; checar papel do alvo em `admin/atualizar` e `admin/excluir`; rate limit, captcha e resposta neutra em `senha/existe` e `cadastro/solicitar`; Storage de `documentos-portal` por alcance.
3. Lote 3, regras no banco com os primeiros testes pgTAP: reservas, chamados, visitantes, enquetes, `buscar_documentos` sem execute para anon, superadmin sem auditoria e consentimentos, ingestão que rejeita nível inválido.
4. Lote 4, preparação da TWA: manifest, ícones, assetlinks, cache versionado, página offline, tabelas do painel no celular.
5. Lote 5, base para iOS: URL da API configurável, `/api/v1`, push nativo, divisão do painel e do Worker.

Antes do lote 2 vale uma consulta só de leitura no banco de produção para saber quais das 46 migrações estão aplicadas, porque vários achados dependem disso.
