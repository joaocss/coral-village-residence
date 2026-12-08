# Plano: cadastro de visitantes pela portaria e app na Play Store

Escrito em 08/12/2026, sobre a branch `melhorias-portal` (commit local `fc18682`). Revisado no mesmo dia para incluir o Regimento Interno (seção 1.4) e a reserva de foto (seção 2.3). Quem executa lê este arquivo e o código; não há outro contexto. Prioridade do João: primeiro o cadastro de visitantes pela portaria, depois o app.

Como ler: a seção 3 traz as tarefas do executor, na ordem. A seção 7 traz as decisões que só o João toma; cada uma tem um padrão que vale se ele não responder, então nenhuma tarefa fica travada esperando resposta.

## 1. Situação atual (conferida no código)

### 1.1 O que existe de visitantes

| Peça | Onde | O que faz hoje |
|---|---|---|
| Tabela `visitantes` | `db/portaria.sql:45-63` | Uma linha por pré-autorização do morador: nome, documento (texto livre), tipo, validade, código curto, status `autorizado/utilizado/cancelado`. Não tem foto, horário de entrada ou saída, nem quem atendeu na portaria |
| RLS de `visitantes` | `db/portaria.sql:65-83` | Morador lê, cria e altera as da própria unidade; portaria, supervisor, síndico e subsíndico fazem tudo |
| Trava do morador | `db/seguranca-lote3.sql:103-127`, substituída em `db/seguranca-lote4.sql:114-136` | Morador só cria como `autorizado`, depois só cancela; validade máxima de 90 dias (usa `current_date`, que no banco é UTC) |
| Tela do morador | `painel.html:1584-1599` (formulário) e `6250-6268` (`gerarAutorizacao`) | Gera o código no navegador (`codigoCurto`, `painel.html:5997`) e grava. Não grava `morador_id` nem o nome de quem autorizou, só `criado_por` (uuid) |
| Tela da portaria | `painel.html:1601-1609` e `6274-6307` (`renderVisitantes`) | Lista com busca por nome ou código. "Registrar entrada" só troca o status para `utilizado` (`painel.html:6296`): não fica registro de hora, porteiro ou foto |
| Aba | `painel.html:1857` e `1905` | `bloco-portaria`, módulo `encomendas`, visível para morador, portaria, supervisor, síndico, subsíndico e superadmin |
| Testes | `db/testes/seguranca-lote3.test.sql:78-84`, `db/testes/seguranca-lote4.test.sql:53-54` | Cobrem só a trava do morador |

Conclusão: o que existe é uma lista de autorizações. O pedido (porteiro cadastra o visitante com foto, unidade, quem liberou, horários) não tem nada pronto.

### 1.2 Peças que servem de molde

| Peça | Onde | Uso neste plano |
|---|---|---|
| Foto de encomenda em bucket privado com URL assinada | `db/encomendas-privado.sql:9-21`, `painel.html:6053-6060` (envio) e `6225-6231` (exibição) | Mesmo padrão para a foto do visitante |
| Câmera no navegador | `painel.html:6134-6156` (`getUserMedia` com alternativa de arquivo) | Reaproveitar o padrão; para visitante, somar `capture` no campo de arquivo |
| Redução de foto sem EXIF | `painel.html:6187-6194` (`reduzirFoto`, devolve data URL) | Criar variante que devolve Blob |
| Foto do morador com consentimento | `db/morador-foto.sql:8-18`, `painel.html:2054-2073` | Só referência; visitante usa outra base legal (seção 2.5) |
| Papel e unidade na RLS | `db/seguranca-mfa.sql:17-30` (versão vigente de `meu_papel`, `minha_unidade`, `perfil_ativo`) | Toda política nova usa essas funções |
| Trava de valores por gatilho | `db/seguranca-lote3.sql:11-21` (`sessao_sem_gestao`, `mudou_alem_de`) | Mesmo estilo nos gatilhos novos |
| Auditoria | `db/auditoria.sql:12-33`, autor preenchido no banco em `db/seguranca-lote3.sql:171-191` | Gravar por gatilho, não pela tela (ver 1.3) |
| Portaria lê moradores | `db/ocorrencias.sql:70-72` (`moradores_portaria_ler`) | Permite sugerir os moradores da unidade em "quem liberou" |
| Push | `src/index.js:3040-3074` (só por papel), inscrições com `usuario_id` em `db/push-subscriptions.sql:7-15` | Falta envio por unidade; a tarefa 7 acrescenta |
| Cron diário | `wrangler.jsonc:34`, `src/index.js:3185-3187` | Ganha a rotina de retenção (tarefa 5) |
| Teto e limite por rota | `src/index.js:3131-3165` | A rota nova entra na lista de limite |
| Módulos | `db/modulos-e-papeis.sql:22-40`, leitura no painel em `painel.html:1840-1847` | Chave nova serve de interruptor da função |
| Superadmin | `db/superadmin-acesso-total.sql:15-35` | Cria política só nas tabelas que existiam quando rodou. Tabela nova precisa citar `superadmin` nas próprias políticas (como `db/veiculos.sql:46-49`) |
| Testes de banco | `db/testes/rodar.sh:25-31` | Aplica as migrations na ordem em que entraram no git; migration ainda sem commit vai como argumento |
| Teste do painel sem produção | `docs/MANUTENCAO.md:196-213` | Cópia do painel com `supabase` simulado |

### 1.3 Problemas encontrados que afetam o desenho

1. **A auditoria gravada pela tela não chega ao banco.** `registrarAuditoria` (`painel.html:6889-6894`) chama `sb.from("auditoria").insert(...)` sem `await` nem `.then`. No supabase-js 2.112.1 que o painel carrega (`assets/vendor/supabase.js`), a requisição só sai quando alguém consome a promessa. Testei com o arquivo do projeto e um `fetch` simulado: sem `await`, zero requisições; com `await`, uma. São 25 chamadas no painel nessa situação. Consequência para este plano: a auditoria das visitas é feita por gatilho no banco. A correção da função é a decisão D11.
2. **Push só por papel.** Não há como avisar "os moradores da unidade X" (`src/index.js:3062`).
3. **`current_date` no banco é UTC.** Entre 21h e meia-noite de Aracaju o banco já está no dia seguinte. As regras novas de validade usam `(now() at time zone 'America/Maceio')::date`.
4. **Apagar linha não apaga arquivo.** O arquivo do Storage só sai pela API de Storage; apagar em `storage.objects` por SQL deixa o arquivo (e o Supabase passou a recusar esse delete direto). A exclusão de fotos precisa passar pelo Worker.
5. **Documentação desatualizada.** `docs/ARQUITETURA.md:219` e `docs/MANUTENCAO.md:130` ainda dizem que o bucket `encomendas` é público.
6. **Política de privacidade** (`pag_lgpd.py:40`) cita só "visitantes pré-autorizados", não fala de foto de visitante nem de prazo para dados de portaria (`pag_lgpd.py:67-72`). O RIPD (`docs/LGPD-RIPD.md:26`) diz "curto prazo operacional", sem número.
7. **Roteiro do app** (`docs/APP-ANDROID.md:100`) não declara foto e documento de visitante e não trata a exigência de exclusão de conta (seção 5).
8. **Commit local sem push.** `fc18682` está só na máquina. O próximo push leva esse commit junto para produção (decisão D10).

### 1.4 O que o Regimento Interno já manda

Fonte: `rag/corpus/regimento-interno.md:150-170` (o corpus fica fora do git, só na máquina do João).

| Artigo | Regra | Efeito no sistema |
|---|---|---|
| Art. 11, item 1 (linha 151) | De todo prestador de serviço e empregado de empreiteira a portaria registra nome completo, documento de identificação, unidade responsável e horário de entrada e saída | Para visita do tipo `prestador`, documento e nome completo deixam de ser opcionais (decisão D13) |
| Art. 11, item 2 (linha 152) | A saída do prestador é registrada até as 18h; o descumprimento é comunicado na hora ao síndico ou à gestão | Destaque na tela de prestador sem saída depois das 18h de Aracaju; aviso automático à gestão é a decisão D14 |
| Art. 13, §§ 1º e 2º (linhas 158-159) | Entregador não entra, nem com autorização do morador. Exceção: caso justificado, autorizado antes pelo síndico ou pela administração e registrado no sistema | O tipo `entrega` só serve para a exceção e exige autorização da administração e justificativa (decisão D15) |
| Art. 15, alínea a (linha 165) | A portaria pode exigir a apresentação de documento e a autorização do morador de qualquer visitante | Apresentar não é registrar: para visitante comum o número segue opcional, e a visita ganha a marca "documento conferido" |
| Art. 15, alíneas b a e (linhas 166-169) | Finalidade (controle de entrada e segurança), base legal (legítimo interesse, LGPD art. 7º, IX), guarda só pelo período necessário, sem compartilhamento | A base legal da seção 2.5 já está aprovada no Regimento; a política e o aviso passam a citá-lo |

O João pediu documento "não obrigatório, porém bom ter". Isso convive com o art. 15 para o visitante comum e conflita com o art. 11 para o prestador. O plano segue o Regimento e deixa a palavra final com o João (D13).

## 2. Solução recomendada

### 2.1 Resumo

Manter `visitantes` como está (é a pré-autorização do morador) e criar duas tabelas: `pessoas_visitantes` (a pessoa: nome, foto, documento opcional) e `visitas` (cada entrada: unidade, quem liberou e por qual meio, porteiro, entrada, saída). A portaria ganha a aba "Visitantes" no painel, pensada para o balcão: buscar, conferir a foto, registrar. A função nasce desligada por um módulo novo (`visitas_portaria`), então banco e código podem ir para produção antes de a portaria começar a usar.

Por que não ampliar `visitantes`: ela mistura "autorização" com "pessoa". Um visitante que volta dez vezes viraria dez cópias de nome, documento e foto, sem lugar para a foto única nem para apagar a pessoa de uma vez. As políticas e os gatilhos dela foram escritos para o morador gravar; pôr foto e documento ali obrigaria a reabrir regras que já passaram por dois lotes de segurança. Separar custa uma migration aditiva e não muda nada do que está no ar.

Ligação entre as duas: a visita aponta para a autorização (`visitas.autorizacao_id`) quando o visitante veio pré-autorizado, e o banco marca a autorização como `utilizado` na mesma transação.

### 2.2 Fluxo do porteiro

Tela única, com a busca em foco ao abrir. Funciona em celular (uma coluna) e computador.

| Situação | Passos |
|---|---|
| Visitante novo | Busca o nome, não acha, toca "Novo visitante". Tira a foto, digita o nome, escolhe a unidade (bloco em 3 botões e depois o número), informa quem liberou e como, toca "Registrar entrada" |
| Visitante que volta | Busca por nome ou documento, toca no resultado, confere a foto na tela com a pessoa, escolhe unidade e quem liberou (a última unidade vem sugerida), registra. Não fotografa de novo |
| Pré-autorizado | Busca pelo código ou nome; a autorização aparece no grupo "Autorizados pelo morador" com unidade e quem autorizou já preenchidos. Falta só a foto (se a pessoa for nova) e o toque de registrar |
| Saída | Lista "Dentro agora", botão "Registrar saída" em cada linha. Um toque |
| Sem documento | Visitante comum: campo opcional, o registro passa sem ele; se o porteiro viu o documento, marca "Documento conferido" e nada mais é guardado. Prestador: o banco recusa sem tipo e número do documento e sem nome completo (Regimento, art. 11) |
| Prestador | Igual ao visitante, com documento obrigatório. Na lista "Dentro agora", prestador sem saída depois das 18h (hora de Aracaju) fica em destaque, com o lembrete de avisar o síndico |
| Entregador | Não entra e não é registrado aqui: a encomenda fica na portaria (aba Encomendas). A tela diz isso ao escolher "Entrega". Só a exceção autorizada pelo síndico ou pela administração é registrada, com o nome de quem autorizou, a justificativa e o documento |
| Sem câmera, recusa de foto ou menor | Escolhe o motivo em "Sem foto" (lista fixa). O banco só aceita pessoa sem foto se o motivo vier |
| Sem internet | O painel não grava. A tela mantém o que foi digitado e mostra "Sem conexão: anote no livro e registre depois". Quando voltar, o porteiro registra marcando "Registro tardio" e informando a hora real (o banco aceita até 48 horas para trás) |

"Quem liberou" é sempre um nome em texto, obrigatório. Se a unidade tiver moradores cadastrados, eles aparecem como botões que preenchem o nome; em 28/11 havia 4 moradores para 192 unidades, então o caminho normal é digitar. O meio é uma lista: interfone, telefone, WhatsApp, pessoalmente, pré-autorização, administração. "Administração" é para prestador do condomínio, único caso em que a unidade pode ficar vazia.

Fila offline no aparelho fica para a fase 2: guardaria foto e documento de terceiros no celular da portaria, o que pede cuidado próprio.

### 2.3 Modelo de dados

`pessoas_visitantes`

| Coluna | Regra |
|---|---|
| `id` | bigserial |
| `nome` | obrigatório, 2 a 120 caracteres |
| `documento_tipo` | `rg`, `cpf`, `cnh`, `outro`; opcional para visitante, exigido pelo gatilho da visita quando o tipo é `prestador` ou `entrega` |
| `documento_numero` | mesma regra; gatilho deixa só letras e números, em maiúsculas; até 20 |
| `menor` | boolean, padrão false |
| `foto_caminho` | caminho no bucket `visitantes`; só aceita caminho reservado (ver "Reserva de foto" abaixo) |
| `sem_foto_motivo` | `menor`, `recusou`, `sem_camera`, `falha_envio`, `outro` |
| `observacao` | texto curto |
| `preservar_ate` | date; só síndico, subsíndico e superadmin alteram; a retenção pula a pessoa enquanto a data não passar |
| `ultima_visita_em` | mantida por gatilho |
| `criado_por`, `criado_por_nome`, `criado_em`, `atualizado_em` | preenchidos no banco |

Restrições: `foto_caminho is not null or sem_foto_motivo is not null`; se `menor`, então sem foto e sem documento (decisão D4). Sem índice único no documento: erro de digitação não pode travar o balcão; a tela avisa quando o número já existe.

`visitas`

| Coluna | Regra |
|---|---|
| `id` | bigserial |
| `pessoa_id` | obrigatório, `on delete cascade` |
| `unidade_id` | referência a `unidades`; só pode ser nula se `liberacao_meio = 'administracao'` |
| `tipo` | `visitante`, `prestador`, `entrega` (os mesmos de `visitantes`). `prestador` e `entrega` exigem pessoa com documento e nome com pelo menos duas palavras, e não aceitam pessoa marcada como menor. `entrega` exige ainda `liberacao_meio = 'administracao'` e `observacao` preenchida |
| `documento_conferido` | boolean, padrão false: o porteiro viu o documento, sem guardar o número |
| `liberado_por_nome` | obrigatório, 2 a 120 |
| `liberado_por_morador_id` | opcional, `on delete set null`; se vier, o morador tem de ser da unidade |
| `liberacao_meio` | `interfone`, `telefone`, `whatsapp`, `presencial`, `pre_autorizacao`, `administracao` |
| `autorizacao_id` | referência a `visitantes`, `on delete set null`; se vier, o meio é `pre_autorizacao` |
| `acompanhantes` | 0 a 20 |
| `entrada_em` | `now()` do banco; só aceita valor do cliente com `registro_tardio`, até 48 h atrás e nunca no futuro |
| `saida_em` | nula ou maior ou igual à entrada |
| `registro_tardio` | boolean |
| `observacao` | texto curto |
| `registrado_por`, `registrado_por_nome` | do login, preenchidos no banco |
| `saida_registrada_por`, `saida_registrada_por_nome` | idem, na saída |
| `avisado_em` | preenchido pelo Worker quando avisa o morador |
| `criado_em` | banco |

`fotos_a_apagar` (fila): `id`, `bucket`, `caminho` (único), `apagar_apos timestamptz`, `reservado_por uuid`, `criado_em`. RLS ligada sem política; o navegador nunca lê nem grava nela direto.

Reserva de foto. A regra que o desenho garante: **todo arquivo do bucket `visitantes` tem uma pessoa apontando para ele ou uma linha em `fotos_a_apagar`**. Não existe foto solta.

1. Antes de enviar a foto, o painel chama a função `reservar_foto_visitante()`. Ela gera o caminho no banco (`pessoas/<uuid>.jpg`), grava a linha na fila com `apagar_apos = now() + 2 horas` e `reservado_por = auth.uid()`, e devolve o caminho.
2. A política de envio do bucket só aceita arquivo cujo nome esteja reservado por quem envia. Sem reserva, o Storage recusa; não há como criar arquivo sem linha na fila, nem chamando a API direto.
3. Ao gravar a pessoa com aquele `foto_caminho`, um gatilho confere que a reserva existe e ainda não venceu e apaga a linha da fila: a foto passa a pertencer à pessoa. Caminho sem reserva ou com reserva vencida é recusado ("Foto expirada, tire outra").
4. Se a gravação falhar ou o porteiro desistir, a linha continua na fila. O Worker remove do Storage o que tem `apagar_apos` vencido há mais de 1 hora (a folga impede que ele apague uma foto que está sendo vinculada naquele instante) e só então apaga a linha. No pior caso a foto de um cadastro abandonado dura cerca de 27 horas.
5. Pessoa apagada ou foto trocada: um gatilho põe o caminho antigo na fila com `apagar_apos = now()`.

`visitantes` (existente): ganha só `criado_por_nome text`, preenchido pelo gatilho do morador, para a portaria saber quem autorizou sem ler `perfis`. Linhas antigas são preenchidas por um `update` a partir de `perfis`.

Migração do que existe: nenhuma linha de `visitantes` vira visita. As antigas não têm hora de entrada nem foto; inventar isso seria pior do que deixá-las como histórico de autorizações.

### 2.4 Permissões

| Quem | `pessoas_visitantes` | `visitas` | Bucket `visitantes` |
|---|---|---|---|
| Portaria, supervisor | lê, cria, altera (não mexe em `preservar_ate`) | lê, cria; depois só registra saída e observação | lê; envia só em caminho reservado |
| Síndico, subsíndico, superadmin | tudo, inclusive apagar | tudo, inclusive corrigir e apagar | lê; envia só em caminho reservado |
| Morador | nada | só pela função `visitas_da_minha_unidade` | nada |
| Conselho, jurídico, administradora, engenheiro, anônimo | nada | nada | nada |

O morador não recebe política nas tabelas. A função `visitas_da_minha_unidade(p_dias)` (security definer, só para `authenticated`, exige `meu_papel() = 'morador'` e `minha_unidade()` preenchida) devolve dos últimos 30 dias: entrada, saída, tipo, nome do visitante, quem liberou, meio e acompanhantes. Não devolve documento nem foto. Serve de conferência: o morador vê se alguém entrou em nome da unidade dele.

Ninguém apaga arquivo pelo navegador: o bucket não tem política de delete. A foto sai pelo Worker, a partir da fila.

Auditoria: gatilhos gravam em `auditoria` a entrada, a saída, a correção feita pela gestão e a exclusão de pessoa. A descrição leva o número da pessoa e a unidade, nunca o nome nem o documento (a auditoria não se apaga, então nome ali furaria a retenção).

### 2.5 LGPD

| Ponto | Posição do plano |
|---|---|
| Base legal | Legítimo interesse do condomínio na segurança de moradores e do patrimônio (LGPD, art. 7º, IX; https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709.htm), já declarado no Regimento Interno, art. 15, alíneas b e c. O registro de prestador cumpre ainda o art. 11 do Regimento. Consentimento não serve: quem está no portão querendo entrar não consente livremente. O teste de legítimo interesse entra no RIPD |
| Foto é dado sensível? | Foto para conferência visual pelo porteiro é dado pessoal comum. Vira biométrico (art. 5º, II e art. 11) se passar por reconhecimento facial. Regra do plano: a foto de visitante não vai para reconhecimento facial nem para IA. A integração de `db/integracao-acesso.sql` não toca nessas fotos |
| Minimização | Número do documento digitado: opcional para visitante (basta marcar "documento conferido"), obrigatório para prestador e para a entrega excepcional, porque o Regimento manda (D13). Foto do documento fica fora (decisão D1): RG e CNH trazem filiação, data de nascimento e assinatura, e a foto do rosto já cumpre a função de identificar |
| Transparência (art. 9º e art. 10, § 2º) | Aviso impresso na portaria (texto na tarefa 8) e seção nova na política de privacidade |
| Retenção | 90 dias contados da última visita da pessoa; visitas com mais de 90 dias saem mesmo de quem continua vindo (decisão D2). Vale também para autorizações antigas se o João aceitar (D9) |
| Exclusão de fato | Rotina diária no Worker: uma função SQL apaga as linhas vencidas, o gatilho enfileira as fotos e o Worker remove os arquivos pela API de Storage. Foto de cadastro não concluído também está na fila desde antes do envio (reserva, seção 2.3) e sai em até cerca de 27 horas. Pedido do titular: síndico ou subsíndico apaga a pessoa no painel; o arquivo some na rodada seguinte (até 24 h) |
| Preservação | `preservar_ate` segura a pessoa e as visitas dela quando houver ocorrência em apuração (exercício regular de direitos, art. 7º, VI) |
| Menores | Sem foto e sem documento; criança acompanhada entra como "acompanhantes" do adulto. Art. 14 (melhor interesse) e Enunciado CD/ANPD nº 1/2023, que admite as bases do art. 7º desde que prevaleça o melhor interesse (https://www.gov.br/anpd/pt-br/assuntos/deliberacoes-do-conselho-diretor-1/cds-ano-2023/cd-11-2023-votos.pdf) |
| Operadores | Supabase (banco e arquivos) e Cloudflare, os mesmos de hoje. Nenhum dado de visitante vai para OpenAI ou outro serviço |
| Direitos do titular | Mesmo canal do Encarregado (`tenant.py`, `email_privacidade`); a política passa a dizer que o visitante também pode usá-lo |

### 2.6 O que fica para depois (fase 2)

Fila offline no aparelho; foto do documento; relatório de prestadores que saíram depois das 18h; esconder a opção "Entrega" de vez na pré-autorização do morador; autorização recorrente (diarista com validade de 30 dias hoje vira `utilizado` na primeira entrada); mover os cartões de pré-autorização da aba de encomendas para a aba Visitantes; lista de pessoas barradas; placa do veículo do visitante; fechamento automático de visita sem saída; exportar relatório; aviso por e-mail ou WhatsApp; restringir a visão do morador quando a unidade está alugada (risco R4).

## 3. Tarefas do executor

Regras para todas: identificadores e comentários em português sem acento, no estilo do arquivo; globais do painel com `var` (lição em `docs/MANUTENCAO.md:213`); toda chamada ao supabase-js com `await` ou `.then`; nada de commit, push, acesso ao Supabase de produção ou leitura de `rag/.env`. Ao fim de cada tarefa, entregar a lista de arquivos e os comandos git para o João.

### Tarefa 1. Migration `db/visitas-portaria.sql`

Arquivo novo. Depende de: nada. Idempotente (`if not exists`, `drop policy if exists`, `create or replace`).

Conteúdo, nesta ordem:

1. Módulo: `insert into modulos (chave, rotulo, descricao, ordem, ativo) values ('visitas_portaria', 'Visitantes (portaria)', ..., 16, false) on conflict (chave) do nothing`. Nasce desligado.
2. Tabelas `pessoas_visitantes`, `visitas` e `fotos_a_apagar` conforme a seção 2.3 (`fotos_a_apagar.caminho` com índice único), com índices em `visitas (unidade_id, entrada_em desc)`, `visitas (pessoa_id)`, `visitas (entrada_em)`, parcial `visitas (entrada_em) where saida_em is null`, `pessoas_visitantes (documento_numero)` e `pessoas_visitantes (lower(nome))`.
3. `alter table visitantes add column if not exists criado_por_nome text` e o `update` que preenche as linhas antigas a partir de `perfis`.
4. `create or replace function visitantes_regras_morador()`: copiar a versão de `db/seguranca-lote4.sql:115-136` inteira e acrescentar, no INSERT do morador, `new.criado_por_nome := (select nome from perfis where id = auth.uid())`. Trocar `current_date` pela data de Aracaju. Não reaplicar o lote 4.
5. Gatilho `pessoas_visitantes_regras` (before insert or update): normaliza o documento; no INSERT por sessão `authenticated` força `criado_por`, `criado_por_nome`, `criado_em`; atualiza `atualizado_em`; recusa mudança de `preservar_ate` por quem não é síndico, subsíndico ou superadmin; recusa apagar o documento de pessoa que já tem visita de tipo `prestador` ou `entrega`.
6. Gatilho `visitas_regras` (before insert or update), só para sessão `authenticated`:
   - INSERT: força `registrado_por`, `registrado_por_nome`, `criado_em`, `avisado_em := null`; sem `registro_tardio`, força `entrada_em := now()` e `saida_em := null`; com `registro_tardio`, exige `entrada_em` entre `now() - 48 h` e `now()`; se `liberado_por_morador_id` vier, o morador tem de ser da unidade; se `autorizacao_id` vier, a autorização tem de estar `autorizado`, dentro da validade (data de Aracaju) e ser da mesma unidade, senão `raise exception` com mensagem em português; se `tipo` for `prestador` ou `entrega`, a pessoa precisa ter `documento_tipo` e `documento_numero`, nome com pelo menos duas palavras e `menor = false` (mensagem citando o art. 11 do Regimento); se `tipo = 'entrega'`, exige `liberacao_meio = 'administracao'`, `autorizacao_id` nulo e `observacao` com pelo menos 5 caracteres (mensagem citando o art. 13). Essas regras de tipo valem para toda sessão `authenticated`, inclusive síndico.
   - UPDATE por portaria ou supervisor: só mudam `saida_em` e `observacao`, e `saida_em` só sai de nulo; ao preencher, o banco grava `saida_registrada_por` e o nome. Síndico, subsíndico e superadmin passam.
7. Gatilho `visitas_apos` (after insert or update): no INSERT atualiza `pessoas_visitantes.ultima_visita_em`, marca a autorização como `utilizado` e grava auditoria (`registrar`, `visita`); no UPDATE grava `baixar` quando a saída é preenchida e `atualizar` nas demais mudanças. Descrição sem nome e sem documento.
8. Reserva e fila de fotos (seção 2.3, "Reserva de foto"):
   - Função `reservar_foto_visitante()`, security definer, `search_path = public`: exige `meu_papel()` em portaria, supervisor, síndico, subsíndico ou superadmin; gera `'pessoas/' || gen_random_uuid() || '.jpg'`; insere em `fotos_a_apagar` com `bucket = 'visitantes'`, `apagar_apos = now() + interval '2 hours'` e `reservado_por = auth.uid()`; devolve o caminho. `revoke execute` de `public` e `anon`, `grant` a `authenticated`.
   - Função `foto_visitante_reservada(p_caminho text)`, security definer, stable: verdadeiro se existe linha na fila com aquele caminho, `reservado_por = auth.uid()` e `apagar_apos > now()`. Usada pela política de envio do bucket (a fila não tem política, então a política não consegue lê-la sem essa função).
   - Gatilho `pessoas_visitantes_vincular_foto` (before insert or update of `foto_caminho`), security definer: quando `new.foto_caminho` não é nulo e mudou, apaga da fila a linha com aquele caminho, `reservado_por is not null` e `apagar_apos > now()`; se não apagou nenhuma, `raise exception 'Foto expirada ou não reservada. Tire outra foto.'`.
   - Gatilho `pessoas_visitantes_fila_foto` (after delete or update of `foto_caminho`), security definer: insere o caminho antigo em `fotos_a_apagar` com `apagar_apos = now()` e `reservado_por` nulo; no delete grava auditoria (`excluir`, `visitante_pessoa`).
9. RLS das duas tabelas conforme a seção 2.4, com `superadmin` citado nas listas. `fotos_a_apagar` com RLS ligada e sem política. `revoke truncate` das três para `anon` e `authenticated`.
10. Função `visitas_da_minha_unidade(p_dias int default 30)` conforme 2.4, teto de 90 dias; `revoke execute ... from public, anon` e `grant execute ... to authenticated`.
11. Função `visitas_aplicar_retencao(p_dias int)`, security definer, execute só para `service_role`: recusa `p_dias < 30`; apaga visitas com `entrada_em` anterior ao corte de pessoas sem `preservar_ate` vigente; apaga pessoas sem visita depois do corte (ou nunca visitadas e criadas antes do corte) e sem `preservar_ate` vigente; devolve as contagens em json. Parâmetro extra `p_autorizacoes boolean default false`: se verdadeiro, apaga também linhas de `visitantes` com status diferente de `autorizado` ou validade vencida, criadas antes do corte (decisão D9).
12. Bucket: `insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types) values ('visitantes', 'visitantes', false, 2097152, array['image/jpeg']) on conflict (id) do nothing`. Políticas em `storage.objects`: `storage_visitantes_ler` (select) para portaria, supervisor, síndico, subsíndico e superadmin; `storage_visitantes_enviar` (insert) com `with check (bucket_id = 'visitantes' and foto_visitante_reservada(name))`. Sem update e sem delete: sem `upsert`, o mesmo caminho não recebe segundo arquivo.

Pronto quando: `bash db/testes/rodar.sh db/visitas-portaria.sql` aplica o arquivo sem "migracao falhou" para ele; aplicar duas vezes seguidas não dá erro (testar acrescentando o arquivo duas vezes na linha de comando); os testes antigos seguem passando.

### Tarefa 2. Testes `db/testes/visitas-portaria.test.sql`

Arquivo novo, no molde de `db/testes/seguranca-lote4.test.sql` (transação desfeita, `pg_temp.entrar`, `set local role authenticated`). Depende de: tarefa 1.

Casos mínimos (cada um vira um `ok`):

1. Morador não lê `pessoas_visitantes` nem `visitas` (contagem zero) e não insere (erro de RLS).
2. Conselho (`gestao`), jurídico e conta sem perfil não leem nada.
3. Portaria insere pessoa com foto; pessoa sem foto e sem motivo é recusada; pessoa `menor` com foto ou documento é recusada.
4. Portaria insere visita mandando `registrado_por` de outro usuário e `entrada_em` de ontem sem `registro_tardio`: o banco grava o próprio uid e `now()`.
5. `registro_tardio` com 72 h é recusado; com 2 h passa.
6. Visita sem unidade é recusada, salvo com meio `administracao`.
7. `liberado_por_morador_id` de outra unidade é recusado.
8. Visita com autorização vencida, cancelada ou de outra unidade é recusada; com autorização válida passa e a autorização fica `utilizado`.
9. Portaria registra saída; depois não consegue alterar a saída, a unidade nem quem liberou; não apaga visita nem pessoa.
10. Síndico corrige a unidade e apaga a pessoa; as visitas somem em cascata e o caminho da foto aparece em `fotos_a_apagar`.
11. Trocar a foto enfileira a antiga.
12. Portaria não altera `preservar_ate`; síndico altera.
13. Auditoria recebe linha na entrada, na saída e na exclusão, e nenhuma descrição contém o nome do visitante.
14. `visitas_da_minha_unidade()`: morador da unidade 1 vê a visita da unidade 1 e não a da unidade 2; portaria e anônimo não executam ou recebem vazio; o resultado não tem coluna de documento nem de foto.
15. `visitas_aplicar_retencao(90)` como `authenticated` é recusada; como `postgres`, apaga visita de 100 dias, mantém a de 10 dias, apaga pessoa sem visita recente, mantém pessoa com `preservar_ate` no futuro; `visitas_aplicar_retencao(5)` é recusada.
16. Storage: portaria lê e insere objeto no bucket `visitantes`; morador não lê; portaria não apaga (delete afeta zero linhas).
17. Morador que cria autorização recebe `criado_por_nome` do próprio perfil, mesmo mandando outro nome.
18. Reserva de foto: morador não consegue chamar `reservar_foto_visitante()`; portaria recebe um caminho `pessoas/<uuid>.jpg` e a fila ganha a linha com `apagar_apos` cerca de 2 horas à frente.
19. Storage com reserva: portaria não insere objeto em caminho sem reserva nem em caminho reservado por outro login; insere no caminho que reservou. (Substitui a parte de envio do caso 16, que passa a usar caminho reservado.)
20. Vínculo: pessoa com `foto_caminho` não reservado é recusada; com caminho reservado passa e a linha some da fila; com reserva vencida (ajustar `apagar_apos` para o passado como `postgres`) é recusada.
21. Não sobra foto solta: depois de reservar e inserir o objeto sem gravar a pessoa, a linha continua na fila; e para todo objeto do bucket `visitantes` criado no teste existe pessoa com aquele `foto_caminho` ou linha na fila com aquele caminho (uma consulta de `not exists` que tem de devolver zero).
22. Prestador: visita `prestador` para pessoa sem documento é recusada; com nome de uma palavra só é recusada; para pessoa `menor` é recusada; com documento e nome completo passa. Visita `visitante` para pessoa sem documento passa, com `documento_conferido` verdadeiro ou falso.
23. Depois de uma visita `prestador`, apagar o documento da pessoa é recusado.
24. Entrega: visita `entrega` com meio `interfone` é recusada; com `administracao` e sem observação é recusada; com autorização de morador é recusada; com `administracao`, observação e documento passa. O síndico também não fura essas regras.

Pronto quando: `bash db/testes/rodar.sh db/visitas-portaria.sql` termina com "tudo certo" e o `plan(n)` bate com a quantidade de testes. Os casos 3, 10 e 11, que gravam foto, passam a reservar o caminho antes. Se a suíte acusar falha em `db/rag-peso-complementar.sql` ou no teste dele, registrar no relatório e seguir: não é desta frente (risco R7).

### Tarefa 3. Painel: aba Visitantes da portaria

Arquivo: `painel.html`. Depende de: tarefa 1 (para os nomes de colunas). Não depende de a migration estar em produção: sem o módulo ligado, nada muda na tela.

1. Em `iniciar()` (`painel.html:1840-1847`), guardar `var VISITAS_ON = MODS["visitas_portaria"] === true`. Atenção: `modOn` devolve verdadeiro para chave ausente; aqui a regra é o contrário, ausente é desligado.
2. Nova seção `<div id="bloco-visitas" class="secao">` logo depois de `bloco-portaria` no HTML, e entrada em `SECOES` depois de `bloco-ocorrencias`: `{ id: "bloco-visitas", rotulo: "Visitantes", mod: null, visivel: (ehPortaria || admin) && VISITAS_ON }`. Chamar `iniciarVisitas(ehGestor)` quando `mostrar("bloco-visitas")`.
3. Cartão "Registrar entrada":
   - Busca única (`vs-busca`), com espera de 250 ms, mínimo 2 caracteres. Duas consultas: `pessoas_visitantes` por `nome ilike` ou `documento_numero` igual ao termo normalizado (limite 8, ordenado por `ultima_visita_em desc`), e `visitantes` com status `autorizado` por nome ou código (limite 8), descartando as vencidas. Escapar `%`, `_` e vírgula do termo; não montar `.or()` com texto do usuário sem escapar.
   - Resultados em dois grupos, "Autorizados pelo morador" e "Já vieram", mais o botão "Novo visitante". Miniatura por URL assinada de 300 s, como em `painel.html:6225-6231`.
   - Formulário: foto (campo `type="file" accept="image/*" capture="environment"` e botão "Usar webcam" no padrão de `painel.html:6134-6156`), nome, tipo de documento e número (opcionais), caixa "Documento conferido", caixa "Menor de idade" (esconde foto e documento e define o motivo `menor`), "Sem foto" com a lista de motivos, tipo de visita, bloco (3 botões a partir de `blocosUnicos()`), número da unidade (select filtrado por `optsUnidadesFiltrado`), "Quem liberou" (botões com `id,nome` dos moradores da unidade, se houver, e campo de texto sempre visível), "Como liberou", acompanhantes, observação, caixa "Registro tardio" que abre o campo de data e hora.
   - Ao digitar um documento que já existe em outra pessoa, mostrar "Já cadastrado: usar este visitante" com o atalho.
   - Tipo "Prestador": documento (tipo e número) e nome completo viram obrigatórios na tela, com o texto "Regimento, art. 11"; a caixa "Menor de idade" some. Se a pessoa já cadastrada não tem documento, a tela pede antes de registrar.
   - Tipo "Entrega": aviso fixo "Entregador não entra (Regimento, art. 13). A encomenda fica na portaria: use a aba Encomendas. Registre aqui só a exceção autorizada pelo síndico ou pela administração." O meio fica travado em "Administração", "Quem liberou" vira "Quem autorizou (síndico ou administração)" e a observação vira "Justificativa", obrigatória; documento obrigatório.
   - Autorização de morador com tipo `entrega` aparece na busca sem botão de registrar, com o mesmo aviso do art. 13.
4. Gravação, nesta ordem e sempre com `await`: (a) se há foto nova, reduzir para 800 px em JPEG (função nova `reduzirFotoBlob`, ao lado de `reduzirFoto`), pedir o caminho com `sb.rpc("reservar_foto_visitante")` e enviar para o bucket `visitantes` nesse caminho, sem `upsert`. O caminho nunca é montado no navegador; (b) inserir ou atualizar a pessoa com esse `foto_caminho`; (c) inserir a visita com `.select("id").single()`. Se (a) falhar, oferecer "Registrar sem foto" com motivo `falha_envio`. Se o porteiro cancelar ou (b) falhar, não há limpeza a fazer no navegador: a reserva já está na fila e o Worker remove o arquivo. Se (b) devolver "Foto expirada" (formulário aberto há mais de 2 horas), pedir nova foto. Guardar o caminho reservado enquanto o formulário estiver aberto, para uma segunda tentativa de (b) não enviar a foto de novo. Se (b) ou (c) falharem, manter o formulário preenchido e mostrar o erro; se `navigator.onLine` for falso ou o erro for de rede, mostrar "Sem conexão: anote no livro e registre depois".
5. Cartão "Dentro agora": visitas com `saida_em is null`, mais recentes primeiro, com unidade, nome, tipo, hora, quem liberou e botão "Registrar saída" (`update` de `saida_em` com a hora do cliente só como pedido; conferir o retorno). Destacar as abertas há mais de 24 h. Prestador sem saída quando já passou das 18h em Aracaju: linha em destaque, no topo da lista, com o selo "Prestador sem saída após as 18h" e, acima do cartão, a faixa "N prestador(es) sem saída após as 18h. Avise o síndico (Regimento, art. 11)." A hora vem de `new Date().toLocaleString("sv-SE", { timeZone: "America/Maceio" })`, não do fuso do aparelho; reavaliar a cada minuto enquanto a aba estiver aberta. Vale para portaria e gestão.
6. Cartão "Últimas visitas": 50 mais recentes, com filtro por unidade e por data. Prestador com saída registrada depois das 18h (ou no dia seguinte) leva o selo "Saiu após as 18h".
7. Em `renderVisitantes` (`painel.html:6286-6287`), quando `VISITAS_ON` e `PT_GESTAO`: trocar o botão "Registrar entrada" por "Registrar na aba Visitantes", que abre `#bloco-visitas` com a autorização selecionada. Com o módulo desligado, o comportamento atual fica igual.
8. Layout: usar as classes existentes (`cartao`, `linha-form`, `campo`, `acao`, `mon-tabwrap`); botões de bloco e de registrar com altura mínima de 44 px.

Pronto quando: `node --check` passa no script do painel (extraído como em `docs/MANUTENCAO.md:212-213`); com o módulo simulado desligado, o painel da portaria é idêntico ao de hoje (mesmas abas, botão "Registrar entrada" antigo); os cenários da tarefa 9 passam.

### Tarefa 4. Painel: gestão e morador

Arquivo: `painel.html`. Depende de: tarefa 3.

1. Para síndico, subsíndico e superadmin, na ficha da pessoa (ao tocar num resultado ou numa linha): "Excluir visitante" (confirmação dizendo que apaga a pessoa, as visitas e a foto, sem volta; faz `delete` em `pessoas_visitantes`), "Preservar até" (data) e "Corrigir visita" (unidade e quem liberou).
2. Para o morador, cartão "Visitas na minha unidade" em `bloco-portaria`, abaixo de "Minhas autorizações", visível só com `VISITAS_ON`: chama `sb.rpc("visitas_da_minha_unidade")` e lista data, nome, tipo, quem liberou e meio. Texto de apoio: "Não reconhece uma visita? Fale com a portaria."
3. Ajustar `pt-sub` para citar a aba nova quando ligada.

Pronto quando: com perfil simulado de morador, o cartão aparece só com o módulo ligado e não mostra documento nem foto; com perfil de portaria, os botões de excluir, preservar e corrigir não existem no DOM; com síndico, existem e chamam as operações certas.

### Tarefa 5. Worker: retenção e remoção das fotos

Arquivo: `src/index.js`. Depende de: tarefa 1 (nomes). Tolera a migration ausente.

1. Função `rodarRetencaoVisitas(env)`: lê `VISITAS_RETENCAO_DIAS` (padrão 90, mínimo 30) e `VISITAS_RETENCAO_AUTORIZACOES` (padrão desligado); chama a RPC `visitas_aplicar_retencao` pela service key; lê de `fotos_a_apagar` só as linhas com `apagar_apos` anterior a agora menos 1 hora, em lotes de 100 (isso cobre pessoa apagada, foto trocada e reserva abandonada, com a folga da seção 2.3); remove os arquivos com `DELETE {SUPABASE_URL}/storage/v1/object/visitantes` e corpo `{ "prefixes": [...] }`; apaga da fila só os caminhos cujo lote respondeu 2xx; no máximo 5 lotes por rodada (o resto fica para o dia seguinte); grava uma linha em `auditoria` (`excluir`, `visita`, descrição com as contagens, `ator_nome: "rotina de retencao"`) quando algo foi apagado. Tudo dentro de `try/catch`, com `console.log("[cron] retencao: ...")`.
2. Em `scheduled` (`src/index.js:3185-3187`), acrescentar `ctx.waitUntil(rodarRetencaoVisitas(env))` sem mexer no alerta de vencimentos; uma falha não pode derrubar a outra.
3. Atualizar o comentário do cron em `wrangler.jsonc:32` (o horário não muda).

Pronto quando: `node --check src/index.js` passa; um teste em Node com `fetch` simulado (script fora do repositório, descrito no relatório) mostra: RPC chamada com 90 por padrão; valor 5 vira 30; fila com 250 caminhos gera 3 lotes; a consulta da fila leva o filtro `apagar_apos=lt.<agora menos 1 hora>`; lote que responde 500 não é removido da fila; RPC respondendo 404 (migration ausente) termina sem exceção. Não rodar `wrangler dev` contra produção.

### Tarefa 6. Textos: política, manuais, RIPD e documentação

Arquivos: `pag_lgpd.py`, `pag_manuais.py`, `tenant.py`, os `.html` regerados por `python3 build.py` (`privacidade.html`, `manual-morador.html`, `manual-gestao.html`), `docs/LGPD-RIPD.md`, `docs/ARQUITETURA.md`, `docs/MANUTENCAO.md`, `docs/PENDENCIAS.md`. Depende de: decisões D1 a D5 (ou seus padrões). Pode correr em paralelo com as tarefas 3 a 5.

1. `pag_lgpd.py`:
   - Linha 40: Portaria passa a citar o registro de visitantes (nome, foto do rosto, número de documento quando informado, unidade visitada, quem autorizou, horários).
   - Seção 2: acrescentar que o registro de visitantes se apoia no legítimo interesse de segurança (Regimento Interno, art. 15), que a foto serve só para conferência visual e não passa por reconhecimento facial, e que de prestadores de serviço o documento é registrado por exigência do art. 11 do Regimento.
   - Seção 4: prazo de 90 dias para dados de visitantes, com eliminação automática, e a exceção de preservação.
   - Seção 5 ou 6: o visitante também exerce os direitos pelo canal do Encarregado.
   - Seção 8: menores visitantes não são fotografados nem têm documento registrado.
   - Âncora `id="visitantes"` no trecho, para o aviso da portaria apontar.
2. `tenant.py`: `politica_versao` para "1.1" e `politica_data` para o mês da publicação. Conferido: o painel grava `texto_versao: "1.0"` fixo (`painel.html:2072` e `2180`) e o Worker usa "1.0" como padrão (`src/index.js:1792`); a troca não quebra nada, mas esses pontos seguem dizendo 1.0. Registrar em `docs/PENDENCIAS.md`.
3. `pag_manuais.py`: no cartão do morador (linhas 63-66), acrescentar "Ver as visitas registradas na sua unidade"; no manual da gestão, cartão novo "Portaria: visitantes" com o passo a passo da seção 2.2, o que fazer sem internet e sem câmera, a regra de menores, o documento obrigatório do prestador e a saída até as 18h (com o aviso ao síndico), a regra do entregador, e a frase "Cada porteiro usa o próprio login" (ou a limitação, conforme D6).
4. `docs/LGPD-RIPD.md`: linha nova no inventário para visitantes (dados, finalidade, base, titulares, retenção de 90 dias), o teste de legítimo interesse em quatro itens (finalidade, necessidade, balanceamento, salvaguardas), a referência aos arts. 11, 13 e 15 do Regimento, riscos novos na tabela da seção 3 e versão 1.1.
5. `docs/ARQUITETURA.md` e `docs/MANUTENCAO.md`: tabelas, bucket, módulo, função, cron e matriz de acesso novos; corrigir a menção ao bucket `encomendas` público.
6. `docs/PENDENCIAS.md`: situação desta frente e o que ficou para a fase 2.

Pronto quando: `python3 build.py` roda sem erro; `git status` mostra só os três `.html` esperados alterados além das fontes; `grep -n "visitante" privacidade.html` mostra a seção nova e a âncora; nenhum texto promete algo que o código não faz (prazo, quem vê o quê).

### Tarefa 7. Aviso ao morador por push (pode ser cortada)

Arquivos: `src/index.js`, `painel.html`. Depende de: tarefas 1 e 3 e da decisão D7. É a primeira a cair se o prazo apertar; nada depende dela.

1. Worker: `enviarPushParaUsuarios(env, ids, payload)` ao lado de `enviarPushParaPapeis`; rota `POST /api/visita/avisar` com corpo `{ visita_id }`. Exige papel portaria, supervisor, síndico, subsíndico ou superadmin (padrão de `tratarEncomendaNotificar`, `src/index.js:1497-1502`). Lê a visita pela service key (não confia em nada do corpo além do id); recusa se `avisado_em` já existe ou se a entrada tem mais de 15 minutos; busca `perfis` ativos com papel `morador` e aquela `unidade_id`; envia push com título "Visitante na portaria" e corpo "<Tipo> registrado para <unidade> às HH:MM, liberado por <nome>", sem o nome completo do visitante (aparece na tela bloqueada); grava `avisado_em`; responde `{ ok, avisados }`.
2. Incluir a rota em `ROTAS_COM_EMAIL` (`src/index.js:3144-3145`) para herdar o limite por IP.
3. Painel: depois de gravar a visita, chamar a rota e acrescentar à mensagem "Morador avisado" ou "Unidade sem morador com avisos ativos". Falha na rota não desfaz o registro.

Pronto quando: `node --check` passa; teste em Node com `fetch` simulado cobre: papel morador recebe 403; visita já avisada não reenvia; unidade sem logins devolve `avisados: 0`; a consulta de inscrições filtra por `usuario_id`.

### Tarefa 8. Aviso impresso para a portaria

Arquivo novo: `docs/AVISO-VISITANTES.md` (o João imprime). Depende de: D1 a D4.

Texto base, a ajustar conforme as decisões:

> **Registro de visitantes.** Para a segurança de moradores e visitantes, o Condomínio Coral Village Residence (CNPJ 63.656.388/0001-01) registra na entrada: nome, foto do rosto, unidade visitada, quem autorizou a entrada e os horários. De visitantes, o número do documento é opcional; de prestadores de serviço, é obrigatório (Regimento Interno, art. 11). Menores de idade não são fotografados. A foto serve apenas para conferência pela portaria e não é usada em reconhecimento facial. Os dados ficam guardados por 90 dias depois da última visita e são apagados em seguida. Você pode pedir acesso, correção ou exclusão: condominiocoralvillage@gmail.com. Política completa: coralvillage.com.br/privacidade#visitantes

Base no rodapé do aviso: "Regimento Interno, arts. 11 e 15; LGPD, art. 7º, IX."

Pronto quando: o arquivo existe, cabe em uma folha A4 e os dados (prazo, e-mail, o que é coletado) batem com a política e com o código.

### Tarefa 9. Teste de uso no navegador

Sem arquivo permanente. Depende de: tarefas 3, 4 e 7. Segue `docs/MANUTENCAO.md:196-213`: cópia `_teste_painel.html` com `supabase` simulado (acrescentar `storage.from().upload/createSignedUrl`, `rpc` e a tabela `modulos` com `visitas_portaria`), servida por `python -m http.server`; apagar a cópia e o `launch.json` no fim.

Cenários, em 375 px de largura e em desktop, com papel portaria salvo indicação:

1. Módulo desligado: sem aba Visitantes; aba de encomendas igual à de hoje.
2. Módulo ligado: aba aparece; `/painel#bloco-visitas` abre direto nela.
3. Visitante novo com foto por arquivo: ordem das chamadas é reserva (`rpc`), upload no caminho devolvido, pessoa, visita; a visita aparece em "Dentro agora".
4. Visitante que volta: busca acha, a foto aparece, não há novo upload.
5. Pré-autorizado: busca pelo código preenche unidade e quem liberou; meio fica `pre_autorizacao`.
6. Sem documento: grava.
7. Sem câmera (`navigator.mediaDevices` ausente): o campo de arquivo segue disponível; "Sem foto" exige motivo.
8. Menor: foto e documento somem do formulário.
9. Upload falha: oferece registrar sem foto com motivo.
10. Rede falha na gravação: formulário continua preenchido e a mensagem de livro aparece.
11. Saída: um toque, linha sai de "Dentro agora".
12. Unidade sem moradores: campo de texto de "quem liberou" funciona sozinho.
13. Morador: vê "Visitas na minha unidade", sem foto e sem documento, e não vê a aba Visitantes.
14. Síndico: excluir pede confirmação e chama `delete` na pessoa.
15. Console sem erros em todos os cenários.
16. Gravação da pessoa falha depois do upload: nenhuma chamada de exclusão ao Storage sai do navegador; ao tentar de novo, não há segundo upload nem segunda reserva.
17. Prestador sem documento: a tela barra antes de chamar o banco; com documento, grava.
18. Tipo "Entrega": aparece o aviso do art. 13, o meio fica travado em "Administração" e sem justificativa não grava.
19. Com o relógio simulado em 18h30 de Aracaju (substituir `Date` na cópia de teste): prestador sem saída aparece em destaque e a faixa mostra a contagem; às 17h30 não aparece; visitante comum nunca recebe o selo.

Pronto quando: os 19 cenários passam, com captura de tela dos cenários 3, 5 e 11 no celular anexada ao relatório.

### Tarefa 10. App: exclusão de conta e roteiro atualizado

Arquivos: `pag_lgpd.py` (e `privacidade.html` regerado), `painel.html`, `docs/APP-ANDROID.md`. Não depende das outras; pode ser a primeira se o João quiser adiantar o app.

1. `pag_lgpd.py`: seção "Excluir minha conta e meus dados" com âncora `id="excluir-conta"`: como pedir (e-mail do Encarregado com assunto pronto), o que é apagado, o que fica por obrigação legal e o prazo de resposta.
2. `painel.html`: link "Excluir minha conta" em "Minha unidade" (`bloco-morador`), apontando para `privacidade.html#excluir-conta`.
3. `docs/APP-ANDROID.md`: aplicar a seção 5.3 deste plano (Segurança dos dados, câmera, exclusão de conta, ficha, login de revisão).

Pronto quando: `python3 build.py` roda; `https://coralvillage.com.br/privacidade#excluir-conta` existirá depois do push (conferir localmente a âncora no HTML); o link aparece para o morador no painel simulado.

### Tarefa 11. Aviso automático à gestão às 18h (só se o João pedir, decisão D14)

Arquivos: `src/index.js`, `wrangler.jsonc`. Depende de: tarefas 1 e 5. Fora da primeira versão por padrão; a primeira versão cumpre o art. 11, item 2, com o destaque na tela e o porteiro avisando o síndico.

1. `wrangler.jsonc:34`: segundo horário no cron, `"5 21 * * *"` (18h05 de Aracaju, que não tem horário de verão).
2. `scheduled` passa a olhar `event.cron`: às 12h UTC roda o que já roda; às 21h05 UTC roda só `avisarPrestadoresSemSaida(env)`.
3. `avisarPrestadoresSemSaida`: lê visitas `prestador` com `saida_em` nula e entrada no dia (data de Aracaju); se houver, envia push a síndico, subsíndico e supervisor (`enviarPushParaPapeis`) e um e-mail a `emailsDoSindico` com unidade, hora de entrada e quem liberou. Sem nome nem documento do prestador: o e-mail não é alcançado pela retenção.

Pronto quando: `node --check` passa; teste em Node com `fetch` simulado mostra que sem prestador pendente nada é enviado, que o corpo do e-mail não contém o nome nem o documento, e que o cron das 12h não dispara esse aviso.

## 4. Ordem de publicação e volta atrás

Hoje qualquer push, em qualquer branch, publica em produção. Por isso: trabalhar em cima de `melhorias-portal` atualizada (um push de branch velha derrubaria o que está no ar) e só dar push de código que seja inofensivo com o módulo desligado.

| Passo | Quem | O que | Efeito em produção |
|---|---|---|---|
| 0 | João | Responder as decisões da seção 7 (ou aceitar os padrões) e decidir sobre o commit `fc18682` (D10) | Nenhum |
| 1 | Executor | Tarefas 1 e 2; entregar `db/visitas-portaria.sql` e o teste | Nenhum |
| 2 | João | `bash db/testes/rodar.sh db/visitas-portaria.sql` e, com "tudo certo", colar o arquivo inteiro no SQL Editor (não usar "Run selected") | Tabelas, bucket e módulo desligado criados. O código atual não os enxerga. A única mudança em algo existente é o gatilho de `visitantes`, que passa a gravar o nome de quem autorizou |
| 3 | João | Conferir: `select chave, ativo from modulos where chave = 'visitas_portaria';` devolve `false`; `select id, public from storage.buckets where id = 'visitantes';` devolve `false`; criar uma pré-autorização como morador no painel e ver que funciona | |
| 4 | Executor | Tarefas 3, 4, 5, 6, 8, 9 (e 7 e 11, se mantidas) | Nenhum |
| 5 | João | Commit e push em `melhorias-portal` | Código no ar, função invisível. O cron de retenção roda às 9h e não encontra nada |
| 6 | João | Aval do síndico (Encarregado) para a política 1.1 e o RIPD; imprimir e afixar o aviso; criar os logins da portaria; opcional: variável `VISITAS_RETENCAO_DIAS` na Cloudflare | |
| 7 | João | Ligar `visitas_portaria` em `/admin-sistema` e fazer o teste real: registrar a si mesmo como visitante pelo celular da portaria (foto pela câmera), registrar saída, ver como morador, abrir um cadastro com foto e desistir sem gravar, apagar a pessoa de teste como subsíndico e, depois da rodada do cron de dois dias à frente, conferir que `select count(*) from fotos_a_apagar where apagar_apos < now() - interval '1 hour';` devolve zero e que o bucket `visitantes` não tem os dois arquivos | Função em uso |

Se a ordem for trocada (código antes da migration), nada quebra: a aba só aparece com `MODS["visitas_portaria"] === true`, a rota de aviso só é chamada pela aba, e o cron trata a RPC ausente como erro registrado em log.

Volta atrás, do mais leve ao mais pesado:

1. **Desligar o módulo** em `/admin-sistema`. Imediato, mantém os dados, a pré-autorização antiga volta a ser o único fluxo. A retenção continua rodando.
2. **Reverter o código**: `git revert <commits>` e push. A migration pode ficar; sem o código, ninguém usa as tabelas.
3. **Remover do banco** (só se a função for abandonada): esvaziar o bucket `visitantes` pelo painel do Supabase; depois `drop function visitas_da_minha_unidade, visitas_aplicar_retencao, reservar_foto_visitante, foto_visitante_reservada; drop policy storage_visitantes_ler on storage.objects; drop policy storage_visitantes_enviar on storage.objects; drop table visitas, pessoas_visitantes, fotos_a_apagar; delete from modulos where chave = 'visitas_portaria';`. A coluna `visitantes.criado_por_nome` e a versão nova do gatilho podem ficar: são compatíveis com o painel antigo.

Recomendação lateral: resolver a pendência 2 de `docs/PENDENCIAS.md` (Branch control na Cloudflare) antes do passo 5. Com isso o executor passa a ter prévia em branch e este cuidado todo deixa de ser necessário.

## 5. Trilha do app Android

As decisões de `docs/APP-ANDROID.md` (pacote, nome, conta pessoal, TWA pelo PWABuilder, teste fechado) continuam valendo. O app abre o site; a função de visitantes chega a ele sem novo pacote.

### 5.1 O que pode correr em paralelo

O caminho crítico do app é o relógio da Google: conta nova pessoal precisa de 12 testadores inscritos por 14 dias seguidos antes de pedir a produção (https://support.google.com/googleplay/android-developer/answer/14151465). Esse relógio não depende da função de visitantes. O João pode começar hoje os passos 2 a 5 de `docs/APP-ANDROID.md`; enquanto os 14 dias correm, o executor faz as tarefas 1 a 9.

Único ponto de contato: os atalhos do ícone são copiados do `manifest.json` para dentro do pacote na hora em que o PWABuilder o gera. Este plano não mexe no manifest, então o pacote pode ser gerado já.

### 5.2 O que é do João

| Passo | Quando | Observação |
|---|---|---|
| Criar a conta na Play Console e passar pela verificação de identidade | Já | É o que mais demora fora dos 14 dias |
| Gerar o `.aab` no PWABuilder e guardar a chave e as senhas fora do repositório | Já | `docs/APP-ANDROID.md`, passo 2 |
| Subir para teste fechado e cadastrar 12 testadores | Já | Com 4 moradores cadastrados, os 12 saem de gestão, conselho, portaria e voluntários; cada um precisa de login no portal para usar o app |
| Variável `ANDROID_SHA256` na Cloudflare e conferir `/.well-known/assetlinks.json` | Depois do primeiro envio | Passo 4 do roteiro |
| Testar no aparelho, dentro do app instalado: tirar foto na aba Visitantes | Depois do passo 7 da seção 4 | Confirma a suposição S3 (câmera na TWA) |
| Preencher Segurança dos dados, Acesso ao app, classificação e público | Antes de pedir a produção | Usar a seção 5.3 |
| Pedir acesso à produção e responder o questionário do teste fechado | Depois dos 14 dias | A Google pergunta como foi o teste e o que mudou por causa dele |

### 5.3 O que a função de visitantes muda no app (o executor leva para `docs/APP-ANDROID.md`, tarefa 10)

1. **Segurança dos dados.** A Google manda declarar o que é coletado pelo conteúdo web que o app abre quando o app controla esse conteúdo (https://support.google.com/googleplay/android-developer/answer/10787469). Acrescentar à lista atual: fotos (rosto de visitantes, tiradas pela portaria), nome de visitantes e "outras informações pessoais" (número de documento, opcional). Finalidade: funcionamento do app e segurança. Não compartilhado com terceiros (Supabase e Cloudflare são prestadores). Criptografado em trânsito. Exclusão: a pedido, pelo canal de privacidade; dados de visitantes somem sozinhos em 90 dias.
2. **Câmera.** A TWA roda no Chrome, e a permissão de câmera é pedida pelo Chrome para o site; o pacote do PWABuilder não deve precisar declarar a permissão de câmera, e por isso não deve aparecer o formulário de permissões sensíveis. É suposição (S3): conferir no relatório do PWABuilder e no aparelho.
3. **Exclusão de conta.** O portal aceita pedido de cadastro (`cadastro.html`, rota `/api/cadastro/solicitar`). A política da Play exige, para app que permite criar conta, um caminho dentro do app e um link na web para pedir a exclusão da conta e dos dados, e o link vai no formulário de Segurança dos dados (https://support.google.com/googleplay/android-developer/answer/13327111). Isso não está no roteiro atual. A tarefa 10 cria a âncora `privacidade#excluir-conta` e o link no painel.
4. **Política de privacidade.** A versão 1.1 (tarefa 6) precisa estar publicada antes de ligar o módulo e antes de enviar o formulário.
5. **Ficha da loja.** Descrição: trocar "acompanha encomendas e autoriza visitantes" por "acompanha encomendas, autoriza visitantes e vê as visitas registradas na sua unidade", e acrescentar uma linha: "A portaria do condomínio usa o mesmo app para registrar encomendas e visitantes." Capturas: nenhuma com rosto, nome ou documento de pessoa real.
6. **Login de revisão.** Continua sendo um login de morador numa unidade de teste. Não entregar login de portaria à Google: ele abre fotos e documentos de visitantes reais. Nas instruções ao revisor, dizer que a função de portaria é restrita a funcionários.
7. **Se o app for publicado antes de a função entrar no ar:** atualizar o formulário de Segurança dos dados no dia em que o módulo for ligado. Não precisa de novo pacote.

### 5.4 O que é do executor

Só a tarefa 10. Não gerar pacote, não abrir a Play Console, não mexer em variável da Cloudflare.

## 6. Riscos

| # | Risco | Como o plano trata |
|---|---|---|
| R1 | Push publica em produção, inclusive de branch | Módulo desligado por padrão; código tolera a falta da migration; ordem da seção 4 |
| R2 | Foto e documento de terceiros vazarem | Bucket privado, URL assinada de 300 s, sem política para morador, sem delete pelo navegador, retenção de 90 dias, nada enviado a IA |
| R15 | Foto enviada e nunca vinculada (gravação falhou, porteiro desistiu) ficar para sempre no bucket | Reserva antes do envio (seção 2.3): o Storage só aceita caminho que já está na fila de exclusão; testes 19 a 21 da tarefa 2 e cenário 16 da tarefa 9 |
| R16 | Exigir documento do prestador atrasar o balcão ou barrar diarista sem documento | É a regra do art. 11 do Regimento, não do sistema; a pessoa cadastrada uma vez não informa de novo. Decisão D13 |
| R17 | Porteiro registrar prestador como "visitante" para fugir do documento | O sistema não impede. O morador vê o tipo na lista da unidade e a gestão vê em "Últimas visitas"; o manual trata como falta do porteiro |
| R18 | Destaque das 18h depende de a aba estar aberta na portaria | Limitação da primeira versão; o aviso automático é a tarefa 11 (D14) |
| R3 | Login da portaria compartilhado: "qual porteiro registrou" vira o nome do login | Decisão D6; o manual registra a limitação |
| R4 | Proprietário que não mora na unidade, com login ligado a ela, vê as visitas do inquilino | `perfis` só tem `unidade_id`, sem distinguir quem mora. Fica na decisão D5; restringir por vínculo é fase 2 |
| R5 | Retenção apagar prova de ocorrência em apuração | `preservar_ate`, que o síndico define; o manual explica |
| R6 | A retenção só apaga de verdade 90 dias depois de ligar; um erro nela aparece tarde | Lógica em função SQL coberta por teste (tarefa 2, caso 15) e lado do Worker testado com `fetch` simulado (tarefa 5); o teste real do passo 7 exercita a fila de fotos no primeiro dia |
| R7 | `db/rag-peso-complementar.sql` entra na suíte local (está no git) e não foi aplicada em produção; se falhar localmente, a suíte acusa falha alheia | Registrar e seguir. A migration nova não depende dela |
| R8 | Portaria já lê CPF e telefone de todos os moradores (`db/ocorrencias.sql:70-72`, item aberto 2 da análise de 28/11) | A tela nova pede só `id,nome`. O problema de fundo continua aberto e fora desta frente |
| R9 | Módulo desligado não bloqueia API nem banco (item aberto 1 da análise) | Por isso a proteção está na RLS, não no módulo. O módulo é só interruptor de tela |
| R10 | Limite de chamadas externas do Worker por execução | Lotes de 100 fotos, no máximo 5 lotes por rodada |
| R11 | `painel.html` tem quase 7 mil linhas num arquivo só | Código novo em bloco próprio, ids com prefixo `vs-`, globais com `var`, `node --check` e cenário 1 da tarefa 9 como teste de regressão |
| R12 | Porteiro não adotar por lentidão no balcão | Busca primeiro, foto só na primeira vez, saída em um toque; teste real no passo 7 antes de exigir o uso |
| R13 | Autorização de vários dias vira `utilizado` na primeira entrada (comportamento de hoje, agora feito pelo banco) | Mantido na fase 1; autorização recorrente é fase 2 |
| R14 | Visitas sem saída registrada acumulam em "Dentro agora" | Destaque depois de 24 h; fechamento automático é fase 2 |

## 7. Decisões que só o João toma

As linhas estão em ordem de impacto; os números são só rótulos, usados nas outras seções (D13, D14 e D15 entraram na revisão). Se não houver resposta, o executor segue o padrão indicado.

| # | Decisão | Recomendação | Se não responder |
|---|---|---|---|
| D1 | "Documento": número digitado ou foto do documento? | Só o número, opcional. Foto do documento fica fora: guarda muito mais do que a portaria precisa e é o dado mais perigoso de vazar | Só o número |
| D13 | Documento do prestador: o pedido foi "não obrigatório", o Regimento (art. 11, item 1) manda registrar | Seguir o Regimento: tipo e número do documento e nome completo obrigatórios para prestador; opcional para visitante, com a marca "documento conferido" (art. 15). Mudar isso pede mudar o Regimento em assembleia, não o sistema | Segue o Regimento |
| D2 | Por quanto tempo guardar | 90 dias depois da última visita, com exclusão automática e a exceção `preservar_ate` | 90 dias |
| D3 | Foto é obrigatória? | Obrigatória na tela, com exceção justificada (menor, recusa, sem câmera, falha). Se o visitante recusa, a regra de entrada é do condomínio, não do sistema: o registro fica com o motivo | Como recomendado |
| D4 | Menores de idade | Sem foto e sem documento. Criança com adulto entra como acompanhante; adolescente sozinho é registrado só com nome | Como recomendado |
| D5 | O morador vê as visitas da própria unidade? | Sim: nome, tipo, horários e quem liberou, 30 dias, sem foto e sem documento. É a conferência contra entrada indevida em nome da unidade. Atenção ao risco R4 | Sim, como recomendado |
| D15 | O que o tipo "entrega" registra | Só a exceção do art. 13, § 1º: autorizada pelo síndico ou pela administração, com nome de quem autorizou, justificativa e documento. Entrega comum fica na portaria e vai para Encomendas | Como recomendado |
| D6 | Login por porteiro ou login único da portaria | Um login por porteiro, criado em "Logins & papéis"; desativar quando a terceirizada trocar a pessoa. Sem isso, "quem registrou" não identifica ninguém | O sistema grava o login usado; o manual avisa que login compartilhado não identifica o porteiro |
| D7 | Avisar o morador a cada entrada | Push para os logins da unidade, sem e-mail. Com 4 moradores cadastrados o efeito hoje é pequeno; cresce com o cadastro | Tarefa 7 entra, só push; se o prazo apertar, é a primeira a sair |
| D14 | Prestador sem saída depois das 18h (art. 11, item 2): só destaque na tela ou também aviso automático ao síndico | Primeira versão só com o destaque e a faixa na tela da portaria e da gestão; o porteiro avisa o síndico. O aviso automático (tarefa 11) entra se o destaque não bastar na prática | Só o destaque; a tarefa 11 não é feita |
| D8 | Aval do síndico (Encarregado) para a política 1.1, o RIPD e o aviso da portaria, e eventual comunicado aos moradores | Obter antes de ligar o módulo. O condomínio é o controlador; o texto sai em nome dele | O código vai para o ar com o módulo desligado e fica assim até o João ligar |
| D9 | Aplicar os 90 dias também às pré-autorizações antigas (hoje ficam para sempre, com nome e documento de terceiros) | Sim, ligando `VISITAS_RETENCAO_AUTORIZACOES` na Cloudflare | Não apaga nada antigo; fica registrado em `docs/PENDENCIAS.md` |
| D10 | O commit local `fc18682` pode ir para produção no próximo push? | Confirmar antes do passo 5, porque ele vai junto | O executor não decide; o passo 5 é do João |
| D11 | Corrigir `registrarAuditoria` (seção 1.3, item 1): a auditoria das outras telas não está sendo gravada | Corrigir em commit separado (uma linha: consumir a promessa). Depois disso, a tela de auditoria passa a receber os eventos de encomendas, reservas, chamados e o resto | Não entra nesta frente; vai para `docs/PENDENCIAS.md` como achado |
| D12 | Exclusão de conta para a Play (seção 5.3, item 3) | Fazer a tarefa 10 antes de enviar o formulário de Segurança dos dados | Tarefa 10 entra depois das tarefas de visitantes |

## 8. O que foi confirmado e o que é suposição

Confirmado lendo o código: tudo o que está na seção 1 com arquivo e linha; a ordem de aplicação do `rodar.sh`; o comportamento do supabase-js sem `await` (teste local com `fetch` simulado, sem rede); a ausência de `Permissions-Policy` em `_headers` e no Worker (nada no site bloqueia a câmera); as regras da Play citadas (páginas de ajuda da Google, lidas em 08/12/2026); os arts. 11, 13 e 15 do Regimento Interno em `rag/corpus/regimento-interno.md:150-170`.

Suposições, a conferir por quem executa ou pelo João:

| # | Suposição | Como conferir |
|---|---|---|
| S1 | Em produção, `storage.buckets` tem as colunas `file_size_limit` e `allowed_mime_types` (o stub de teste tem) | Se o passo 2 da seção 4 falhar nessa linha, retirar as duas colunas do insert e limitar o tamanho só no painel |
| S2 | `superadmin-acesso-total.sql` foi aplicado depois de `portaria.sql`, então o superadmin já enxerga `visitantes` | Não afeta as tabelas novas, que citam `superadmin` nas próprias políticas |
| S3 | Na TWA a câmera funciona pela permissão de site do Chrome, sem permissão declarada no pacote | Teste no aparelho (seção 5.2). Não achei página oficial que afirme isso com todas as letras |
| S4 | Há poucas ou nenhuma linha em `visitantes` em produção | Não muda o plano: nada é migrado |
| S5 | O João tem login com papel `superadmin` para ligar o módulo em `/admin-sistema` | Se não tiver: `update modulos set ativo = true where chave = 'visitas_portaria';` no SQL Editor |
| S6 | A API de Storage aceita `DELETE /storage/v1/object/<bucket>` com `{"prefixes": [...]}` usando a service key (é o que o `remove()` do supabase-js faz) | Teste real do passo 7: a fila zera no dia seguinte |
| S7 | A portaria tem aparelho com câmera e Chrome atualizado | Passo 7 |
| S9 | A política de envio do Storage em produção avalia `foto_visitante_reservada(name)` com o usuário da sessão, como no stub de teste | Teste real do passo 7: foto pela câmera grava; se o envio for recusado, conferir a política antes de ligar o módulo para a portaria |
| S10 | O arquivo `rag/corpus/regimento-interno.md` é o texto vigente do Regimento | João confirma; se houver versão mais nova, reler os arts. 11, 13 e 15 |
| S8 | Não há requisito legal de prazo mínimo para registro de visitantes em condomínio; 90 dias é escolha de proporcionalidade | D2 e aval do síndico (D8) |
