# Regras de negócio do Coral Village Residence

Conferido em 13/12/2026 contra o código, as políticas do banco local e os documentos oficiais. A coluna "Situação" já considera `db/melhorias-ciclo-1.sql`, que precisa ser aplicado em produção.

O sistema garante bem a entrada de visitantes, prestadores e convidados de festa. Deixa de garantir duas coisas que geram disputa: o rito completo da multa e a separação entre proprietário que alugou e inquilino. Mudança, obra, animal e assembleia têm regra escrita e não têm controle no sistema.

## Como ler

| Termo | Significado |
|---|---|
| Conv. | Convenção, aprovada em 15/09/2025. Os artigos recomeçam a cada cláusula: "Conv. cl. 3, art. 6" |
| Reg. | Regimento Interno, de 21/11/2025 |
| CC | Código Civil |
| Banco | Regra aplicada por política, gatilho ou restrição. Vale mesmo para quem não usa a tela |
| Worker | Regra aplicada na API do portal |
| Só tela | Some se alguém usar a API direto, ou depende de quem está digitando |
| Nenhum | O sistema não verifica |

Ordem de força: lei, Convenção, Regimento, decisão ou comunicado, manual. Entre decisões, vale a mais nova, só no ponto que ela trata. Comunicado não muda o Regimento: isso se faz em assembleia (Conv. cl. 11).

## 1. Cadastro e papéis

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Manter o cadastro de moradores atualizado | Conv. cl. 4, art. 33; Reg. 6, 278 | Banco (gestão grava; morador cuida de dependente e inquilino da própria unidade) | Parcial | Revisão anual do cadastro, com confirmação do morador |
| Locatário só ocupa com contrato; proprietário informa quem entra | Reg. 74, 218, 219; Conv. cl. 12 | Nenhum | Não atende | Exigir data de fim e contrato anexado ao aprovar inquilino |
| Contrato encerrado encerra o acesso | Sem regra escrita. Decorre do Reg. 44 e 219 | Worker avisa a gestão 30 dias antes e no dia do fim. O acesso só termina com o botão Encerrar acesso | Parcial | Decidir se o acesso passa a cair sozinho |
| Uso das áreas comuns do imóvel alugado é só do locatário | Reg. 44, 138, 221 | Banco, quando o proprietário está marcado como Não mora aqui e com o login ligado ao cadastro | Atende, com a marca | Marcar todos os que alugam |
| Locação por até 90 dias é proibida | Reg. 215 a 225 | Nenhum | Não atende | Recusar contrato de até 90 dias no cadastro |
| Dependente é dependente | Sem regra escrita | Worker. A aprovação mostra o tipo pedido | Atende | Manter |
| Dados de moradores restritos ao síndico e a quem presta serviço | Conv. cl. 4, art. 16; cl. 13; Reg. 275 | Banco: portaria, jurídico e administradora leem só nome, tipo e unidade; a portaria, também o telefone | Atende | Manter |
| Síndico condômino e em dia, ou qualquer pessoa | Reg. 16 x Conv. cl. 6 | Não se aplica | Conflito | Vale a Convenção: condômino ou não |

## 2. Reservas e áreas comuns

| Área | Regimento | Quadro e site em uso | Portal hoje |
|---|---|---|---|
| Salão de festas | 24 h a 90 dias, 80 convidados, taxa de 20%, um evento por dia, quite (127 a 136) | 24 h a 90 dias, 20% | 60 dias no cadastro inicial, sem taxa, sem limite por dia |
| Churrasqueira | 5 a 60 dias, 11 pessoas, turno único, 8h às 22h (172 a 202) | Igual, sem taxa | Só o máximo de 60 dias |
| Lava-carros | 48 h, até 2 h, 8h às 17h (157 a 163) | 48 h, 2 h, 8h às 20h | Não cadastrada |
| Espaço Mulher | 48 h, mínimo de 3 h, horário por dia da semana (170, 171) | Igual | Não cadastrado |
| Campinho | 24 h, 2 h, fechado na segunda (91 a 104) | Na portaria | Cadastrada como "Quadra", sem horário |
| Beach tennis | 24 h, 8 pessoas (105 a 116) | Na portaria | Não cadastrado |
| Piscina | Sem evento particular, 5 visitantes por apartamento, fechada na segunda (137 a 156) | Igual | Aparece como área reservável |

A coluna "Portal hoje" descreve o cadastro inicial da base local. Confira os valores de produção em Áreas e reservas.

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Um evento por dia no salão; prioridade de quem pediu primeiro | Reg. 131 § 3 | Banco recusa a segunda reserva confirmada; a regra de cada área (dia, horário ou livre) fica em Áreas e reservas | Atende no conflito. A ordem dos pedidos é do síndico | Conferir a regra de cada área |
| Antecedência mínima | Reg. 127, 157, 170, 172 | Nenhum | Não atende | Campo de antecedência mínima por área, validado no banco |
| Antecedência máxima | Reg. 127, 172 | Banco | Atende, com salão em 60 e não 90 dias | Corrigir o salão para 90 |
| Horário de funcionamento e dia fechado | Reg. 91 a 202 | Só mostra na tela | Não atende | Validar no banco |
| Taxa do salão paga no ato | Reg. 129 § 3, 130 | Nenhum. Sem valor, a tela diz "Reserva gratuita" | Não atende | Cadastrar o percentual e só confirmar após o pagamento |
| Desistência devolve a taxa até 72 h antes | Reg. 131 | Nenhum | Não atende | Mostrar o prazo ao cancelar |
| Cancelamento da churrasqueira com 48 h; depois disso, penalidade de 20% (R$ 79,00), com recurso ao Conselho Consultivo em 5 dias úteis | Reg. 180, 181 | Nenhum | Não atende | Guardar data e hora do cancelamento e mostrar o prazo. O artigo conta o prazo pelo GRUVI |
| Só reserva quem está quite | Reg. 127; site | Nenhum | Conflito com decisões do STJ | Consultar o jurídico antes de programar o bloqueio |
| Termo de responsabilidade e vistoria | Reg. 131 § 2 e seguintes | Nenhum | Não atende | Aceite no pedido e vistoria na portaria |
| Morador só cancela; não confirma a própria reserva | Sem regra escrita | Banco | Atende | Manter |
| Um só canal de reserva | Reg. 177, site e assistente: GRUVI. Manual do morador e painel: portal | Nenhum | Conflito | Escolher um canal. Até lá, desligar o outro |

## 3. Visitantes

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Identificar e ter autorização do morador | Reg. 15, 37 | Banco: quem liberou, como e quem registrou | Atende | Manter |
| Anunciar toda vez, mesmo em retorno rápido | Reg. 37 | Registro por entrada; a autorização de várias entradas dispensa o anúncio | Parcial | O Regimento não prevê pré-autorização. Levar à assembleia |
| Menor sem foto e sem documento; foto recusada não impede | LGPD; aviso de privacidade | Banco | Atende | Manter |
| Autorização vale no máximo 90 dias e para uma pessoa | Sem regra escrita. Decisão do projeto | Banco | Atende | Manter |
| Máximo de 5 visitantes na piscina por apartamento | Reg. 137 a 156 | Nenhum | Não atende | Prioridade baixa; controle do local |

## 4. Festas e eventos

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| 80 convidados no salão, 10 na churrasqueira | Reg. 128, 185 | Banco | Atende | Manter |
| Lista prévia de convidados | Reg. 186 | Banco | Atende | Manter |
| Piscina sem evento particular | Reg. 137 | Banco (limite zero) | Atende | Manter |
| Evento exige reserva da área | Reg. 127, 172 | Nenhum. O manual avisa que são coisas separadas | Parcial | Alertar a portaria quando há lista sem reserva confirmada |
| Um evento por dia no salão | Reg. 131 § 3 | Banco, pela reserva confirmada. A lista de festa não depende da reserva | Parcial | Alertar a portaria quando houver lista sem reserva |
| Convidado sem foto e sem documento | Decisão de 13/12/2026. O Reg. 15 pede documento | Banco | Decisão em conflito com o Regimento | Registrar em ata ou ajustar o Regimento |

## 5. Visitantes recorrentes

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Validade de até 90 dias, renovada com o morador | Sem regra escrita. Decisão do projeto | Banco | Atende | Manter |
| Foto obrigatória; prestador com nome completo e documento | Reg. 11 | Banco | Atende | Manter |
| Morador encerra quando quiser | Aviso de privacidade | Banco e botão no portal | Atende | Manter |

## 6. Prestadores, entregas e obras

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Prestador com nome completo, documento, unidade, entrada e saída | Reg. 11 | Banco | Atende | Manter |
| Saída até 18h; se passar, avisar o síndico na hora | Reg. 11 | Só tela, em destaque | Parcial | Aviso automático ao síndico às 18h |
| Entregador não entra, salvo exceção do síndico registrada | Reg. 13 | Banco | Atende | Manter |
| Obra só com documentação, ART ou RRT e liberação | Conv. cl. 4, art. 8; Reg. 7.15, 62 a 73 | Nenhum | Não atende | Lista de obras liberadas para a portaria consultar |
| Parecer técnico em até 10 dias úteis | Reg. 66 | Nenhum. O site promete 3 dias úteis | Conflito | Definir o prazo e corrigir o site |
| Ruído: dias úteis 8h às 12h e 14h às 18h; sábado até 13h | Reg. 62 a 73 | Nenhum | Parcial | Aviso na entrada do prestador fora do horário |

## 7. Mudanças

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Avisar com 48 h | Reg. 74 | Nenhum no portal. Pedido pelo GRUVI | Não atende | Agenda de mudanças que a portaria enxerga |
| Só entra com certidão, contrato ou comodato e ficha cadastral | Conv. cl. 12; Reg. 74, 278 | Nenhum | Não atende | Lista de documentos antes de liberar |
| Horário | Reg. 7.18, 75 x comunicado de 09/12/2025 | Nenhum | Conflito | Ver conflitos |
| Caminhão de até 2 eixos | Reg. 81 | Nenhum | Não atende | Mostrar no aviso de confirmação |

## 8. Encomendas

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Avisar o morador prontamente | Conv. cl. 3, art. 6 § 1 | Worker: notificação a todos que moram na unidade e e-mail ao morador escolhido | Atende | Manter |
| Retirar em 5 dias úteis | Conv. cl. 3, art. 6 § 2. O texto traz "05 (três)" | Worker: um lembrete no celular depois de 3 dias úteis; a lista destaca as de 5 ou mais | Parcial | Corrigir o texto na assembleia |
| Terceiro só retira com aviso prévio e conferência | Conv. cl. 3, art. 6 § 3 | Banco exige o nome na baixa e o morador é avisado da retirada | Parcial | Autorização prévia no portal |
| Retirada com assinatura | Reg. 13 § 3 | Nenhum | Não atende | Assinatura na tela ou código de retirada |
| Não guardar grande porte, perecível, valor, chave ou documento | Conv. cl. 3, art. 6 § 4; Reg. 13 § 5 | Só tela: aviso no formulário | Atende | Manter |
| Registro não desaparece | Sem regra escrita | Banco: a portaria não exclui, e a exclusão pela gestão fica na auditoria | Atende | Manter |

## 9. Veículos e garagem

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Cadastro de veículos | Reg. 34 j | Banco, por unidade | Atende | Manter |
| Vaga exclusiva; cessão com autorização formal prévia | Reg. 50 a 53 | Nenhum. Não há número da vaga nem cessão | Não atende | Incluir a vaga da unidade e o registro de cessão |
| Vaga de visitante proibida a condômino | Conv. cl. 2, art. 3; Reg. 3 | Nenhum | Não atende | Busca por placa na portaria já ajuda na fiscalização |

## 10. Animais

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Vacina comprovada todo ano até 20/12 | Reg. 87 | Nenhum | Não atende | Cadastro do animal com carteira e aviso em novembro |
| Guia curta, focinheira, áreas proibidas | Reg. 82 a 90 | Só texto no site | Parcial | Suficiente como orientação |

## 11. Ocorrências e reclamações

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Supervisor registra no livro de ocorrências | Reg. 32 a 34 | Banco: registra e lê todas, não muda a situação nem remove | Atende | Manter |
| Reclamação por escrito, com resposta em 72 h | Reg. 240, 241 | Painel mostra o prazo e põe os vencidos no topo; Worker lembra a gestão todo dia | Atende | Manter |
| Resposta do síndico em até 15 dias úteis a pedidos em geral | Conv. cl. 4, direitos, art. 6 III | Nenhum | Não atende | Segundo prazo, por tipo de pedido |
| Multa de barulho exige 3 unidades distintas e fato constatado; antes, pedir redução e mediar | Reg. 7.21 | Nenhum | Não atende | Agrupar reclamações do mesmo fato e mostrar a contagem |
| Ninguém lê reclamação de outro | Reg. 241, 275 | Banco | Atende | Manter |
| Imagem de câmera só com autoridade | Reg. 241 § 2 | Nenhum | Parcial | Alertar ao anexar vídeo como prova |

## 12. Advertências e multas

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Só o síndico aplica | Reg. 270 I | Banco: só síndico e subsíndico gravam multa e prova | Atende | Manter |
| Direito de defesa antes da multa | Reg. 270 I; CC 1.337; Enunciado 92 do CJF; STJ, REsp 1.365.279 | Banco: prazo de defesa pelo portal; multa com defesa sem resposta não é notificada | Atende, se a gestão mantiver a opção marcada | Manter |
| Valor de 50% a 400% da cota (R$ 197,50 a R$ 1.580,00) | Reg. 270 III | Banco, pela cota em `condominio_config` | Atende | Atualizar a cota quando a taxa mudar |
| Teto de 5 vezes a cota; 10 vezes só para antissocial com 3/4 | CC 1.336 § 2 e 1.337; Conv. cl. 10 | Banco: acima de 4 cotas só com a ata, até 10 | Atende | Manter |
| Entrega por duas pessoas, sem o síndico; segunda tentativa abre o prazo | Reg. 270 IV | Banco guarda data, meio e testemunhas; a tela pede os dois nomes | Atende | Manter |
| Recurso ao Conselho Consultivo em 5 dias úteis | Reg. 271 II | Banco conta 5 dias úteis da entrega, com os feriados de `feriados`. O portal recebe o texto, e a gestão registra o papel assinado | Atende | Confirmar o feriado de 8 de dezembro em Aracaju |
| Conselho decide em 10 dias; sem parecer, a multa vira advertência | Reg. 271 III | Banco conta 10 dias do recurso assinado (do portal, enquanto o papel não chega). Vencido, a tela oferece a conversão; nada muda sozinho | Atende, com um toque da gestão | Manter |
| Acusado conhece as provas | Decorre da defesa, Reg. 270 I | Banco: o morador vê as provas que a gestão liberar | Atende, se liberadas | Conferir se a prova expõe outra pessoa |
| Cobrar junto da taxa | Reg. 272 | Nenhum | Não atende | Só gerar cobrança depois do prazo de recurso |
| Histórico não some | Sem regra escrita | Banco: advertência e multa se cancelam com motivo; só o superadmin exclui | Atende | Manter |

## 13. Cobrança

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Vencimento dia 10; multa de até 2%, juros de 1% ao mês | Conv. cl. 5; CC 1.336 § 1 | Nenhum. Valor digitado | Parcial | Calcular, ou não lançar no portal |
| Boleto e 2ª via só pela garantidora | Contrato da garantidora; comunicado | A mensagem da IA manda à 2ª via do portal e à administração | Não atende | Trocar o texto pelo canal da garantidora |
| Depois de 30 dias, honorários de 20% | Contrato da garantidora | Nenhum | Parcial | Não informar valor final pelo portal |
| Dívida só para o devedor | Conv. cl. 4, art. 16; LGPD | A cobrança por e-mail vai só ao proprietário, e o inquilino de unidade marcada não vê cobranças | Parcial | Marcar os proprietários que alugam |
| Rateio por fração ideal | Conv. cl. 5, art. 2 | Não se aplica. Cota única em uso | Conflito | Ver conflitos |

## 14. Assembleia e enquetes

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Uma unidade, um voto | Conv. cl. 7, art. 5 | Banco garante um voto por login | Não atende | Trocar a chave para enquete e unidade |
| Inadimplente não vota | Conv. cl. 7, art. 6; CC 1.335 III | Nenhum | Não atende | Só na enquete com efeito de decisão |
| Quem não é condômino não representa a unidade | Conv. cl. 4, direitos, art. 8 | Nenhum. Inquilino e dependente votam | Não atende | Separar consulta de opinião e deliberação |
| Voto secreto | Sem regra escrita | O manual e a tela dizem que é consulta de opinião. O banco ainda mostra à gestão quem votou | Decisão pendente | Escolher entre secreto e nominal |
| Convocação com 10 dias, até 2 procurações, ata em 10 dias | Conv. cl. 7 | Nenhum | Não atende | Só vale fazer se a assembleia for ao portal |
| Assembleia eletrônica exige edital, voz e voto | CC 1.354-A; Conv. cl. 7, art. 10 | Nenhum | Sem módulo | A enquete atual não substitui assembleia |

## 15. Documentos e transparência

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Documentos contábeis disponíveis aos condôminos | Reg. 31; Conv. cl. 4, direitos, art. 3 | Painel: Fechamento do mês, publicado pela gestão. Sem mês publicado, vale abril de 2026 | Parcial: faltam os meses | Administradora envia os meses e a gestão publica |
| Balancete ao Conselho Fiscal até o dia 20 | Reg. 17 V | Nenhum | Não atende | Lembrete mensal |
| Seguro contra incêndio e destruição sempre vigente | CC 1.346 e 1.348 IX | Alerta só cobre manutenção e licença, não contrato | Não atende | Incluir contratos no alerta diário |
| Documentos sem dados pessoais | Conv. cl. 4, direitos, art. 4 | Depende de quem publica | Parcial | Conferência antes de publicar |

## 16. Privacidade e retenção

| Dado | Prazo prometido ou definido | Onde é garantido | Situação |
|---|---|---|---|
| Visitas e pessoas visitantes | 90 dias após a última visita | Banco, rotina diária | Atende |
| Recorrentes | 90 dias após o fim | Banco | Atende |
| Eventos e convidados | 90 dias após o evento | Banco | Atende |
| Pré-autorizações do morador | Sem prazo escrito | Banco pronto, com a opção desligada | Parcial |
| Encomendas, com nome e foto da etiqueta | Sem prazo escrito | Nenhum | Não atende |
| Cadastros recusados, com CPF | Sem prazo escrito | Nenhum | Não atende |
| Respostas da IA sinalizadas | 90 dias | Worker, rotina diária | Atende |
| Pedidos de exclusão de conta | Nome, e-mail e motivo saem 90 dias depois de resolvidos | Worker, rotina diária | Atende |
| Chamados, ocorrências e auditoria | Sem prazo escrito | Nenhum | Não atende |
| Cadastro de quem saiu | "Enquanto durar o vínculo" | Nenhum. Não há data de saída | Não atende |

O Reg. 15 manda guardar só pelo tempo necessário. Definir os prazos é decisão da gestão; sugestão para discussão: encomenda 90 dias após a retirada, cadastro recusado 30 dias, pré-autorização 90 dias após o fim.

## 17. Plantão da portaria

| Regra | Fonte | Onde é garantida | Situação | O que fazer |
|---|---|---|---|---|
| Conferir quem continua dentro na troca de turno | Sem regra escrita. Decisão do projeto | Banco | Atende | Manter |
| Autoria do registro não muda | Reg. 11, 15 | Banco | Atende | Manter |
| Portaria só registra saída; correção é do síndico | Sem regra escrita | Banco | Atende | Manter |
| Registro atrasado de até 48 h, identificado | Sem regra escrita | Banco | Atende | Manter |
| Portaria lê só as ocorrências que registrou | Reg. 241 | Banco | Atende | O turno seguinte não vê pendência. Avaliar um recado de plantão |

## Conflitos entre as normas

Nenhum se resolve no código. Até a decisão, site, assistente e painel devem mostrar a mesma versão e avisar que há divergência.

| Assunto | Versões | O que vale hoje | Quem decide |
|---|---|---|---|
| Cor da tela de proteção | Conv. cl. 4, art. 3, cartilha e site: preta. Reg. 7.39 e 259: branca | Convenção: preta | Assembleia corrige o Regimento |
| Horário de silêncio | Conv. cl. 3: 22h às 8h. Conv. cl. 4, art. 20 e Reg. 6 XI: 22h às 7h. Reg. 38 e site: 22h às 8h em dias úteis e às 9h no fim de semana | A Convenção se contradiz. Use 22h às 8h como orientação e não multe entre 7h e 9h antes da decisão | Assembleia |
| Horário de mudança | Reg. 7.18: até 18h, sábado 9h às 12h. Reg. 75: 8h às 18h com pausa, sábado 8h às 12h. Comunicado de 09/12/2025: também 19h30 às 21h30, de quinta a sábado | O Regimento. O comunicado não amplia horário sozinho | Assembleia; até lá, síndico formaliza a exceção |
| Reserva do salão | Conv. cl. 3: 72 h. Reg. 127 e site: 24 h | Convenção: 72 h | Assembleia |
| Fim do evento no salão | Conv. cl. 3: 23h, e 0h no fim de semana. Reg.: som até 22h, permanência até 2h | Convenção | Assembleia |
| Churrasqueira | Conv. cl. 3: 8h às 18h, 48 h. Reg. 172 e quadro: 8h às 22h, 5 a 60 dias | Convenção no horário de fechamento; o quadro em uso diz outra coisa | Assembleia |
| Taxa da churrasqueira | Reg. 176: 5%. Reg. 179: primeira reserva de fim de semana grátis; a segunda em 60 dias custa 20% (R$ 79,00). Quadro: sem taxa | Sem taxa, por decisão mais nova | Dono confirma; assembleia ajusta |
| Lava-carros | Conv. cl. 3: 7h às 22h, 90 min. Reg.: 8h às 17h, 2 h, 4%. Quadro: 8h às 20h, 2 h, grátis | Quadro em uso | Assembleia |
| Prazo mínimo de locação | Conv. cl. 12: 6 meses. Reg. 215: mais de 90 dias. Site e cartilha: 12 meses | Convenção: 6 meses. O site exige mais do que a norma | Síndico corrige o site |
| Análise de obra | Reg. 66 e comunicado: 10 dias úteis. Site: 3 dias úteis | 10 dias úteis | Síndico |
| Prazo do recurso de multa | Reg. 271: 5 dias úteis para recorrer e 10 dias para o Conselho dar o parecer. A base do assistente falava em 10 dias úteis, pelo "art. 262" | Reg. 271. O site foi corrigido; a base muda quando `rag/fatos/multas-recurso.md` for enviado | Dono envia o arquivo |
| Síndico | Conv. cl. 6: condômino ou não. Reg. 16: condômino em dia | Convenção. CC 1.347 também admite não condômino | Assembleia |
| Rateio | Conv. cl. 5: fração ideal. Prática: cota única de R$ 395,00 | CC 1.336 I: fração ideal, salvo disposição em contrário na Convenção | Assembleia, com parecer jurídico |
| Reserva por inadimplente | Reg. 127 e site proíbem. O STJ considera ilícito vedar área comum por dívida (REsp 1.564.030) | Não programar bloqueio sem parecer | Jurídico |
| Mudança de destinação | Conv. cl. 7 e base do assistente: unanimidade, citando o CC 1.351. A Lei 14.405/2022 mudou o artigo para dois terços | Se a Convenção pode manter o quórum maior é questão jurídica | Jurídico; depois, corrigir a base |
| Pré-autorização e entrada sem documento em festa | Reg. 15 e 37: documento e anúncio a cada entrada. Portal: lista e autorização prévia | Regimento. A prática é razoável, mas sem amparo escrito | Assembleia |
| Som na piscina | Cartilha e site proíbem. Reg. 151 permite com limite | Regimento | Síndico corrige o site |
| Coleta de lixo | Site e base: segunda a sexta. Reg. 227 e atendimento: todos os dias | Conferir a operação real | Síndico |

## Decisões pendentes

Do dono do projeto:

1. Reserva pelo GRUVI ou pelo portal.
2. Se a enquete é só consulta de opinião ou terá efeito de decisão.
3. Se a cobrança fica no portal, já que a 2ª via é da garantidora.
4. Prazos de guarda de encomendas, cadastros recusados e pré-autorizações.

Do síndico:

1. Confirmar a apólice de seguro em vigor e trocar a data no site.
2. Modelo de notificação de multa com prazo, destino do recurso e provas.
3. Prazo de análise de obra e prazo mínimo de locação mostrados no site.
4. Quem decide o recurso é o Conselho Consultivo (art. 271); a gestão só registra. Confirmar com o jurídico se o e-mail do portal vale como entrega, porque o art. 271 cita o sistema da administradora.

Da assembleia:

1. Os conflitos da tabela acima entre Convenção e Regimento.
2. Pré-autorização de visitantes e lista de festa sem documento.
3. Rateio por cota única.

## Referências externas

- [Lei 14.309/2022, assembleia eletrônica](https://www.planalto.gov.br/ccivil_03/_ato2019-2022/2022/lei/L14309.htm)
- [Lei 14.405/2022, artigo 1.351 do Código Civil](https://www.planalto.gov.br/ccivil_03/_ato2019-2022/2022/lei/L14405.htm)
- [STJ, inadimplente e área de lazer](https://www.stj.jus.br/sites/portalp/Paginas/Comunicacao/Noticias-antigas/2016/2016-08-18_08-30_Morador-inadimplente-nao-e-impedido-de-utilizar-area-coletiva-de-condominio.aspx)
- [Multa e direito de defesa](https://jus.com.br/artigos/112964/multas-aplicacao-valores-e-defesa)

A leitura jurídica deste documento orienta o sistema e não substitui o parecer do advogado do condomínio.
