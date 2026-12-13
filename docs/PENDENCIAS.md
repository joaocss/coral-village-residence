# Estado do projeto e pendências

Atualizado em 13/12/2026. Para retomar o trabalho, comece por aqui.

## Onde estamos

| Frente | Situação |
|---|---|
| Segurança (lotes 1 a 3, 2FA no banco e no Worker, filtro da IA) | No ar e aplicado no Supabase |
| Cadastro aberto no Supabase | Fechado |
| Fotos novas: galeria com 12 fotos, piscina, entrada, capas dos blocos Capri e Maldivas | No ar |
| Coral Assist | Reingerido; `db/rag-peso-complementar.sql` aplicado em 08/12 (90 trechos complementares de 1.096). Testado no ar: car wash das 8h às 20h e nota fiscal da churrasqueira |
| Preparação do app Android (manifest, ícone maskable, offline, atalhos, assetlinks) | No ar |
| App Android (`app-android/`) | Versão 1.0.0 no teste interno da Play, só para o João; ficha salva; teste fechado com 12 contas na lista, falta enviar para revisão |
| Troca do chat para o Claude Opus 5.5 | Pronta na branch local `ia-claude`, sem push |
| Correções médias (limites de IA e tamanho, push, cron, erros) | No ar (commit `1c7f6bf`) |
| Registro de visitantes na portaria | No ar e aplicado no Supabase, com o módulo desligado; falta o que está abaixo |
| Visitantes recorrentes | No ar (commit `8f28050`) e `db/visitas-recorrentes.sql` aplicado no Supabase em 09/12, com o módulo desligado; falta abrir a aba Visitantes e ver o cartão Recorrentes com dados reais |
| Documentos recebidos em 28/11 | Organizados em `documentos/` e no git; **falta enviar** ao portal |

Decisões tomadas: pacote do app `br.com.coralvillage.app`, nome "Coral Village Residence", conta pessoal na Google Play, confraria das 8h às 22h.

Contas: Supabase do Coral na organização "Coral Village", projeto `coral-village` (perfil Escola do Chrome, `joao.sena.ufs@gmail.com`); Cloudflare na mesma conta; site e API no Cloudflare Workers (a Vercel não é usada).

## Melhorias do ciclo 2 (13/12/2026)

Pronto na branch local `portaria-cadastro`, sem push e sem SQL aplicado. Ordem para publicar:

1. Colar `db/ciclo-2-antes.sql` no SQL Editor e esperar ENTROU TUDO. As contagens certas estão no fim do arquivo.
2. Commit e push, fora do horário de movimento.
3. Pedir a todos que usam o painel para fechar e abrir.
4. Só então colar `db/ciclo-2-depois.sql`. Com o painel antigo aberto, portaria, jurídico e administradora ficam sem a lista de moradores.

Depois de publicar:

- Ligar o backup: `docs/BACKUP.md`.
- Colar os modelos de `docs/emails/` no Supabase (Authentication > Emails).
- Enviar `rag/fatos/multas-recurso.md` ao assistente. Até lá ele cita o prazo errado do recurso.
- Marcar Não mora aqui nos proprietários que alugam. Antes, usar Vincular logins.
- Publicar os meses que faltam em Financeiro > Fechamento do mês.
- Confirmar o feriado de 8 de dezembro em Aracaju, que entra na conta do recurso.

Ficou para o ciclo 3: portaria sem internet, tela inicial do síndico, recorrente cadastrado pelo morador, mudanças e obras, 2FA obrigatório, divisão do painel e da API, e bloqueio na política de conteúdo. Antecedência, horário e taxa das reservas dependem da escolha entre GRUVI e portal.

## Melhorias do ciclo 1 (13/12/2026)

Análise completa pela ISO 25010, correções, testes e plano de ação em `docs/ANALISE-ISO25010-2026-12-13.md`. Regras do condomínio e o que o sistema garante em `docs/REGRAS-DE-NEGOCIO.md`. O especialista na regra de negócio é o agente `.claude/agents/especialista-condominio.md`.

Publicado em 13/12 (commit `2cb27fc`) e `db/melhorias-ciclo-1.sql` aplicado no Supabase. Ele exige `visitas-recorrentes.sql` e `eventos-convidados.sql`, já aplicados. Quem reaplicar um SQL anterior precisa rodar este de novo.

## Registro de visitantes (08/12/2026)

Plano em `docs/PLANO-PORTARIA-E-APP.md`. O código está publicado (commit `dac9c50`) e `db/visitas-portaria.sql` foi aplicado e conferido. O histórico de correções, os números na Ficha e o relatório por período também estão no ar (commit `eaeacd5`, `db/visitas-correcoes.sql` aplicado em 08/12). A conferência na troca de plantão (6h e 18h) e as fotos no histórico e no relatório também (commit `8290957`, `db/visitas-plantao.sql` aplicado em 08/12). Para colocar em uso, nesta ordem:

1. Aval do síndico, como Encarregado, para a política 1.3 (a 1.1 mais o visitante recorrente e a lista de convidados) e o `docs/LGPD-RIPD.md`.
2. Imprimir e afixar `docs/AVISO-VISITANTES.md`.
3. Criar um login de portaria para cada porteiro.
4. Ligar "Visitantes (portaria)" em `/admin-sistema` e testar com a câmera do aparelho da portaria. Em 08/12 o João testou no site, pelo computador, e a webcam funcionou.
5. No aparelho da portaria e no celular do síndico, tocar em "Ativar avisos" e conferir se o lembrete da troca de plantão chega (5h40 e 17h40, só com visitante sem saída).

### Visitantes recorrentes (09/12/2026)

Para quem vem com frequência (diarista, cuidador, parente). O porteiro marca "Vem com frequência" ao registrar uma entrada com foto; nas vezes seguintes, toca em Entrada no cartão Recorrentes ou na busca, confere a foto e confirma. A saída continua em um toque. Decisões do João em 09/12: validade máxima de 90 dias, renovável só com nova confirmação do morador; porteiro e gestão cadastram, renovam e encerram; o morador só vê os recorrentes da própria unidade e pede o encerramento à portaria; um recorrente por pessoa e unidade.

- Migration `db/visitas-recorrentes.sql`: aplicada em 09/12 (resultado "ENTROU TUDO"). Ela redefine `visitas_aplicar_retencao` e `visitas_apos`. Publicação conferida no ar: política 1.2 e painel com o cartão.
- Falta conferir com o banco de verdade: abrir a aba Visitantes, ver o cartão Recorrentes, cadastrar um recorrente de teste, registrar entrada e saída e encerrar. Até aqui a tela só rodou contra um Supabase simulado.
- A entrada do recorrente é uma visita comum (`visitas.recorrente_id`, meio "cadastro de recorrente"): entra na auditoria, na conferência de plantão, no relatório e no aviso ao morador. Cadastro, renovação e encerramento ficam na Auditoria (sem nome) e no histórico da Ficha.
- Retenção: a pessoa com recorrente válido não é apagada; as visitas com mais de 90 dias saem do mesmo jeito; recorrente vencido ou encerrado há mais de 90 dias é apagado.
- O código tolera a migration ausente: sem ela, o cartão Recorrentes e a opção do formulário não aparecem.
- Política de privacidade na versão 1.2, RIPD, aviso impresso (`docs/AVISO-VISITANTES.md`, reimprimir se já estiver afixado) e manuais atualizados. A declaração de Segurança dos dados da Play não mudou: os tipos de dado são os mesmos.
- Para depois: o morador cadastrar ou encerrar o recorrente pelo portal (etapa 3 da autonomia do morador, abaixo); recorrente do condomínio, sem unidade (prestador contratado pela administração); aviso ao morador quando o recorrente estiver perto de vencer.

Ficou de fora, por decisão ou para depois:

- **Visitas no cadastro do morador** (pedido do João em 08/12, para depois): mostrar, no cadastro de cada morador, as visitas que ele liberou. O vínculo já é gravado em `visitas.liberado_por_morador_id`, mas só quando o porteiro toca no nome do morador; nome digitado e autorização feita no portal não vinculam. A entrada de recorrente herda o vínculo do cadastro (`visitantes_recorrentes.autorizado_por_morador_id`), que se perde na renovação, porque o nome é digitado. Depende também de importar os moradores. Vale o mesmo prazo de 90 dias.
- **Notificação da liberação** (pedido do João em 08/12, para depois): hoje o aviso vai por push a todos os logins de morador da unidade que ativaram as notificações. Decidir se passa a ir para quem liberou e se sai também por e-mail ou WhatsApp. Falta testar a chegada num celular.
- **Tela de Auditoria**: carrega os 500 registros mais recentes e não exporta. O relatório por período cobre as visitas.
- **Pré-autorizações antigas** (`visitantes`) não são apagadas pela retenção. Para ligar: variável `VISITAS_RETENCAO_AUTORIZACOES=1` na Cloudflare.
- **Aviso automático às 18h** de prestador sem saída: hoje a tela destaca e o porteiro avisa o síndico (tarefa 11 do plano).
- **Versão do consentimento**: o painel e o Worker gravam `texto_versao` "1.0" fixo, e a política passou para 1.1. Ligar os dois em `tenant.py`.

## Cadastro de moradores na portaria (13/12/2026)

A planilha da administradora foi importada: 240 proprietários em 191 das 192 unidades (falta Capri 701), sem inquilinos e sem CPF. Com isso:

- **Encomendas**: o nome lido na etiqueta vincula a unidade e o morador quando todo o nome lido bate com uma única pessoa. Em dúvida (parentes, nome que sobra, letra trocada, unidade diferente), a tela mostra os nomes possíveis e não vincula sozinha. As regras estão em `assets/moradores.js`, com testes em `db/testes/moradores.test.mjs`.
- **Visitantes e encomendas**: campo Buscar morador, por nome ou apartamento.
- **E-mail da visita** (`/api/visita/avisar`): vai para quem liberou, se a portaria escolheu o nome no cadastro. Sem isso, vai para os logins de morador ativos da unidade. O proprietário que não foi escolhido não recebe, porque pode não morar ali. Recorrente gera só o aviso no celular.
- **Comunicados**: o e-mail vem desmarcado, a tela confirma a quantidade de destinatários e mostra quantos não saíram. O envio é em lotes de 100 por chamada. O aviso no celular sai mesmo sem e-mail.
- **Advertências, multas, cobranças e ocorrências**: nenhuma unidade vem escolhida. Advertência e multa pedem confirmação com nome, unidade e valor.
- Não depende de migration.

## Autonomia do morador para liberar visitantes (13/12/2026)

Três etapas. As duas primeiras estão no ar, com o SQL aplicado em 13/12; falta testar com dados reais. A terceira não começou.

1. **Festas com lista e liberação de várias pessoas.** O morador cola a lista do WhatsApp e a portaria marca a chegada pelo nome, sem foto e sem documento (decisão do João em 13/12). A liberação comum aceita vários nomes, tem início e fim e pode valer para mais de uma entrada.
   - Depende de `db/eventos-convidados.sql`, aplicado **antes** do push. Sem ele, o cartão de festas não aparece e o resto continua funcionando.
   - Precisa do módulo `visitas_portaria` ligado.
   - Autorização sem data final não existe mais: as antigas em aberto passam a vencer 90 dias depois de criadas, com pelo menos mais 30 dias a contar da aplicação do SQL.
   - Limites preenchidos pelo Regimento e editáveis em Áreas & reservas. Apartamento e área sem limite próprio: 100 (teto técnico; o Regimento não define).
   - "Entrega" saiu do formulário do morador (art. 13).
   - Cada unidade tem um evento por área e horário. Reserva recusada ou cancelada não bloqueia a entrada: a portaria vê o aviso e confirma com a administração.
   - O evento não cria reserva. Área sem reserva no portal aparece com aviso para a portaria (o art. 127 manda reservar o salão pelo aplicativo da administradora).
2. **Logins dos moradores sem enviar e-mail** (pedido do João em 13/12; substitui o login facilitado). Feito no cartão "Logins dos moradores", na aba Moradores.
   - Conferir mostra já ativos, prontos para ativar, sem e-mail, a conferir (e-mail repetido, escrito errado ou de login de outra unidade) e desativados pela gestão.
   - Vêm desmarcados os cadastros de inquilino e dependente e os proprietários de unidade com inquilino cadastrado, e quem já teve o login excluído. As escolhas ficam guardadas no aparelho. Como a planilha só tem proprietários, quem aluga precisa ser desmarcado pela gestão.
   - Login ativo passa a receber o e-mail de visita quando a portaria não escolhe o morador. O comunicado por e-mail já usa o cadastro, com ou sem login.
   - Começar por um morador só e ir do "Primeiro acesso ou esqueci a senha" até o painel. Orientar um bloco por vez (limite de e-mails do Supabase e do Resend).
3. **Recorrente pelo morador**: cadastrar e encerrar pelo portal.

A branch local `reformulacao-etapas-1-2` ainda não conhece `eventos` e `convidados`: incluir as duas no isolamento por condomínio antes de publicá-la.

Para depois:

- Cadastrar os inquilinos. Enquanto faltarem, a encomenda deles não vincula pelo nome.
- A portaria e o jurídico leem todas as colunas de `moradores` (`moradores_portaria_ler`, `moradores_juridico_ler`). Restringir antes de incluir o CPF.
- Conferir o plano do Resend. O gratuito envia 100 e-mails por dia e 3.000 por mês: um comunicado por e-mail para todos (cerca de 240 pessoas) não sai inteiro e consome a cota dos avisos de encomenda, visita e recuperação de senha.
- A régua de cobrança pega o primeiro morador da unidade, sem ordem. Preferir proprietário com e-mail.

## Auditoria do painel (08/12/2026)

As ações feitas pelo painel (moradores, funcionários, áreas, reservas, encomendas, veículos, cobranças, documentos, comunicados, chamados, advertências e 2FA) não eram gravadas na auditoria. Corrigido em `painel.html`, com teste em banco local. O que aconteceu antes da publicação não tem como ser recuperado. Falta definir por quanto tempo a auditoria é guardada.

## O que foi publicado em 28/11 (commit `1c7f6bf`)

Correções médias da análise, testadas localmente:

- Teto de tamanho nas rotas da API (1 MB para formulários, 15 MB para fotos e documentos) e limite de 60 chamadas de IA por minuto por IP (novo limitador `IA_LIMITER` em `wrangler.jsonc`).
- Erro interno do Supabase ou da OpenAI vai para o log do Worker, não para a resposta.
- Push: inscrição só com perfil ativo e para serviços de push reais; cancelar apaga só a inscrição do próprio usuário; mudar papel, desativar ou excluir login apaga o push dele; o botão Sair do painel cancela o push do aparelho e apaga os históricos da IA.
- Cron de alertas: o resumo sai quando algum item entra no prazo, vence hoje ou venceu ontem, e às segundas como lembrete; erros vão para o log.

Documentos copiados para `documentos/atas`, `documentos/comunicados` e `documentos/manutencao`, já registrados em `db/subir-documentos.py` com categoria e alcance.

Comunicados transcritos para o acervo local do Coral Assist (`rag/corpus/`, fora do git): crianças nas áreas comuns, mudanças pelo GRUVI, boletos da DSC e troca da terceirizada. Já estão no banco (conferido em 08/12); não rodar a ingestão de novo.

Falta enviar os documentos ao portal (escreve em produção):

```bash
cd /Users/joaosena/Projetos/coral-village-residence && .venv/bin/python db/subir-documentos.py
```

## Rodada de 28/11 à noite (publicada)

Nova análise de segurança em `docs/ANALISE-SEGURANCA-2026-11-28.md`, com as correções; `db/seguranca-lote4.sql` aplicado e conferido no Supabase; mascote do Coral Assist; beach tennis, car wash e minimercado como cards principais; página inicial com 8 áreas; beach tennis das 5h30 às 22h com uso livre (Regimento, arts. 106 e 107); botão "Instalar app" no canto esquerdo; cabeçalhos anti-clickjacking (`_headers`). Último commit: `536de75`.

## Pendências que dependem do João

1. **App Android**: em 08/12 o app foi criado na Play, com a ficha em rascunho, e o login funcionou no celular do João. Próximos passos, em `docs/APP-ANDROID.md`: testar câmera e notificações no celular, revisar a ficha, terminar as 4 declarações que faltam na Play (tabela no passo 7), criar o login de morador para a revisão da Google e fazer o teste fechado com 12 testadores por 14 dias.
2. **Cloudflare, Branch control**: comando de deploy das branches que não são de produção como `npx wrangler versions upload`. Hoje qualquer push publica no site.
3. **Conta de teste** `teste-cadastro-fechado@example.invalid` no Supabase (Authentication > Users): apagar.
4. **Taxa da confraria**: decidir entre "sem taxa" (quadro de horários do site) e a regra do comunicado da enquete (primeira reserva de fim de semana grátis, segunda em 60 dias por R$ 79,00). Depois alinhar `rag/fatos/areas-comuns-horarios.md` e o site.
5. **Troca para o Claude**: cadastrar `ANTHROPIC_API_KEY` na Cloudflare (chave da organização do Console vinculada ao Max), fazer merge da branch `ia-claude` e publicar.
6. **Contratos**: cadastrar no módulo Contratos do painel (Segel, Uniserv portaria, Uniserv serviços gerais, J.M Paisagismo, cessão Home Market). Pedir à Uniserv correção do CNPJ do condomínio nos dois contratos (consta 63.566.388; o certo é 63.656.388).
7. **Prestações de contas**: decidir se vão completas só para a gestão e um resumo para todos; faltam janeiro a abril, setembro e outubro de 2026.
8. **Manutenção**: lançar no painel a limpeza das caixas-d'água (09/11/2026, próxima até 09/05/2027), a coleta da fossa e as OS de julho.
9. **Fotos**: a da entrada (foto 05) tem o Papai Noel da decoração de Natal; trocar depois das festas. Uma da piscina mostrando a água ficaria melhor que a atual. Falta uma foto da fachada do bloco Bali (Capri e Maldivas já foram trocadas).

## Próximo trabalho técnico sugerido

- App iOS (Capacitor), depois do Android publicado: ver `docs/ANALISE-INICIAL.md`, seção "Caminho para as lojas".
- Dividir `src/index.js` (cerca de 4.200 linhas) e o JS do painel em módulos.
