# RIPD — Relatório de Impacto à Proteção de Dados Pessoais

**Coral Village Residence** · CNPJ 63.656.388/0001-01
Versão 1.2 · dezembro de 2026 · Base legal: art. 5º, XVII e art. 38 da LGPD (Lei nº 13.709/2018)

> Documento interno da governança. Descreve os tratamentos de dados pessoais do
> portal e do sistema de gestão, os riscos e as medidas de mitigação. Deve ser
> revisado a cada mudança relevante de tratamento (novo módulo, novo operador) e,
> no mínimo, anualmente.

## 1. Agentes de tratamento

| Papel | Quem | Responsabilidade |
|---|---|---|
| **Controlador** | Condomínio Coral Village Residence | Decide sobre os tratamentos |
| **Encarregado (DPO)** | Ver `tenant.py → encarregado` (padrão: Síndico) | Canal do titular, art. 41 |
| **Operadores** | Administradora; provedores de infraestrutura (hospedagem/banco/e-mail/IA); garantidora/meios de cobrança | Tratam sob instrução do controlador |

## 2. Inventário de tratamentos

| # | Dado | Finalidade | Base legal | Titulares | Retenção |
|---|---|---|---|---|---|
| 1 | Cadastro (nome, unidade, vínculo, CPF, e-mail, telefone) | Administração do condomínio | Obrigação legal / convenção (art. 7º II, V) | Moradores | Vínculo + prazos legais |
| 2 | Login e auditoria de uso | Segurança e rastreabilidade | Legítimo interesse (art. 7º IX) | Usuários do sistema | Vínculo + prazos legais |
| 3 | Financeiro (taxas, cobranças, pagamento) | Cobrança e prestação de contas | Execução / obrigação (art. 7º VI, II) | Moradores | Prazos fiscais/prescricionais |
| 4 | Portaria (encomendas, nome do destinatário, foto de etiqueta, pré-autorização de visitante) | Controle de entregas e acessos | Legítimo interesse (art. 7º IX) | Moradores/visitantes | Curto prazo operacional; a limpeza automática das pré-autorizações existe e está desligada |
| 5 | **Imagem/foto do morador** | Identificação na portaria | **Consentimento** (art. 7º I) + legítimo interesse de segurança | Moradores | Vínculo / revogação |
| 6 | **Biometria facial** (dado SENSÍVEL) | Controle de acesso | **Consentimento específico e destacado** (art. 11 I) | Moradores | Vínculo / revogação |
| 7 | Mensagens ao Coral Assist | Atendimento e informação | Legítimo interesse (art. 7º IX) | Público/moradores | Monitoramento operacional |
| 8 | Registro de visitantes (nome, foto do rosto, número do documento, unidade, quem liberou, porteiro, entrada, saída e conferências de plantão) | Controle de acesso e apuração de ocorrências | Legítimo interesse (art. 7º IX); Regimento Interno, arts. 11, 13 e 15 | Visitantes, prestadores e, por exceção, entregadores | 90 dias depois da última visita, com eliminação automática; o síndico pode preservar por ocorrência. Visitante recorrente: o cadastro fica enquanto a liberação da unidade estiver válida (no máximo 90 dias por confirmação do morador) |
| 9 | Lista de convidados de eventos (nome, hora de chegada e, fora da lista, quem liberou) | Controle de acesso em festas; limites de convidados e lista prévia do Regimento, arts. 128, 185 e 186 | Legítimo interesse (art. 7º IX) | Convidados dos moradores, inclusive menores (só o nome) | 90 dias depois do evento, com eliminação automática |

### 2.1 Registro de visitantes: teste do legítimo interesse (art. 10 da LGPD)

1. **Finalidade.** Saber quem está no condomínio, quem autorizou e quando saiu. O art. 15 do Regimento prevê o controle de acesso; o art. 11 exige nome completo e documento de prestadores e saída até as 18h; o art. 13 impede a entrada de entregadores, salvo exceção autorizada.
2. **Necessidade.** A foto permite conferir a pessoa na volta sem pedir documento de novo. Do documento guarda-se só o número, opcional para visitantes. Não há foto de documento, telefone, endereço, placa nem reconhecimento facial.
3. **Balanceamento.** Quem visita um condomínio espera se identificar na portaria. O impacto é reduzido pelo prazo curto, pelo acesso restrito e pela possibilidade de recusar a foto, com a recusa registrada. Menores não são fotografados nem têm documento registrado.
4. **Salvaguardas.** Aviso na portaria (`docs/AVISO-VISITANTES.md`) e na política de privacidade; bucket privado com link assinado de 5 minutos; permissão aplicada no banco; autoria preenchida pelo banco a partir do login; auditoria sem nome nem documento do visitante; o morador vê só as visitas da própria unidade, sem foto e sem documento. O valor anterior de cada correção fica guardado só para a sindicância e é apagado no mesmo prazo do registro; o relatório por período sai sem número de documento, com a foto só quando quem emite escolhe, e cada emissão fica na auditoria. A conferência de plantão (6h e 18h) registra se o visitante continua dentro, é feita pela portaria e apagada junto com a visita; o lembrete no celular não leva nome. O visitante recorrente não acrescenta tipo de dado: reaproveita nome, foto e documento já cadastrados e guarda a unidade, quem autorizou e a validade. A liberação vence em até 90 dias e só é renovada com nova confirmação do morador, que vê quem está liberado na própria unidade e pode pedir o encerramento; menor de idade, quem recusou a foto e entregador não entram como recorrentes.

A lista de convidados (item 9) pede menos dados que o registro comum: só o nome, sem foto e sem documento. Quem informa é o morador anfitrião, que responde pelos convidados. Cada unidade vê apenas os próprios eventos, por até 30 dias; a portaria e a gestão veem todos; ninguém grava direto nas tabelas. A auditoria guarda o número do evento e a quantidade de nomes, sem título e sem nomes.

## 3. Riscos e mitigações

| Risco | Nível | Mitigação implementada |
|---|---|---|
| Acesso indevido a dados de outra unidade | Alto | RLS deny-by-default com `meu_papel()`/`minha_unidade()`; isolamento por unidade |
| Vazamento de imagem/biometria | Alto | Buckets privados; acesso só por URL assinada; RLS restrita à gestão + própria unidade |
| Tratamento de biometria sem consentimento | Alto | Consentimento obrigatório e registrado em `consentimentos` antes de anexar a imagem; alternativa não biométrica de acesso |
| PII exposta pelo assistente de IA | Médio | Corpus sem PII; prompt proíbe divulgar CPF/RG/endereço/salário; nível público sem dados de morador |
| Exposição de credenciais | Alto | Segredos fora do repositório; **rotação pendente dos segredos vazados em prints (item C1 da auditoria)** |
| Excesso de retenção | Médio | Política de retenção definida; eliminação ao fim do vínculo/prazos |
| Falta de rastreabilidade | Médio | Auditoria fire-and-forget das ações sensíveis, com autor e horário preenchidos pelo banco. Ninguém altera nem apaga; por isso não leva nome, documento nem código de visitante |
| Consulta de visitantes por curiosidade | Médio | Login individual por porteiro; morador sem acesso à foto e ao documento; portaria não exclui nem corrige registros. A consulta em si não é registrada |
| Foto de visitante guardada além do prazo | Médio | Rotina diária apaga registro e arquivo; fila própria para foto enviada e não usada |
| Cadastro de recorrente mantido sem necessidade | Médio | Validade máxima de 90 dias aplicada no banco; renovação só com o nome do morador que confirmou; vencido ou encerrado, o cadastro volta ao prazo de 90 dias da última visita e o recorrente antigo é apagado pela rotina diária |
| Foto tirada fora do sistema, no celular do porteiro | Médio | Orientação no manual da gestão; preferir o aparelho da portaria |
| Relatório de visitas impresso ou salvo em PDF fora do sistema | Médio | Só síndico, subsíndico e responsável técnico emitem; a emissão é auditada, informando se saiu com foto, e o documento traz o aviso de uso e descarte. A cópia não é apagada pela retenção |
| Login de portaria compartilhado | Médio | Um login por porteiro, criado em Logins & papéis; desativar no desligamento |

## 4. Direitos dos titulares (art. 18)

Atendidos pelo canal do Encarregado (ver Política de Privacidade, seção 6) e, quando
aplicável, diretamente no sistema (o morador vê os próprios dados, cobranças e
consentimentos). Prazo de resposta conforme a LGPD.

## 5. Pendências de conformidade (plano de ação)

- [ ] **C1 — Rotacionar os segredos vazados** (chave OpenAI, senha do banco) — ação da governança.
- [ ] Formalizar contrato/aditivo de **operador** com a administradora e demais operadores.
- [ ] Designar formalmente o **Encarregado** (registrar em ata) e publicar o contato.
- [ ] Colher e arquivar o **termo de consentimento** assinado por morador que usar imagem/biometria (o sistema registra o aceite; o termo físico/digital deve ser arquivado).
- [ ] Aval do Encarregado para a política 1.3 e para o registro de visitantes (inclui o visitante recorrente e a lista de convidados), antes de ligar o módulo `visitas_portaria`.
- [ ] Afixar o aviso de `docs/AVISO-VISITANTES.md` na portaria.
- [ ] Definir por quanto tempo a auditoria é guardada. Hoje não há prazo, e ela cita nome de moradores e funcionários e placas de veículos.
- [ ] Conferir no Supabase por quanto tempo as cópias de segurança guardam dados já apagados.
- [ ] Revisar este RIPD a cada novo módulo/operador e, no mínimo, anualmente.

## 6. Conclusão

Os tratamentos têm finalidade legítima e bases legais adequadas. Os riscos de maior
impacto (dados de imagem/biometria) estão mitigados por consentimento registrado,
armazenamento privado e RLS. As pendências da seção 5 — em especial a rotação de
segredos e a formalização documental — devem ser concluídas pela governança.
