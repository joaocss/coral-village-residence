# RIPD — Relatório de Impacto à Proteção de Dados Pessoais

**Coral Village Residence** · CNPJ 63.656.388/0001-01
Versão 1.0 · agosto de 2026 · Base legal: art. 5º, XVII e art. 38 da LGPD (Lei nº 13.709/2018)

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
| 4 | Portaria (encomendas, foto de etiqueta, visitantes) | Controle de entregas e acessos | Legítimo interesse (art. 7º IX) | Moradores/visitantes | Curto prazo operacional |
| 5 | **Imagem/foto do morador** | Identificação na portaria | **Consentimento** (art. 7º I) + legítimo interesse de segurança | Moradores | Vínculo / revogação |
| 6 | **Biometria facial** (dado SENSÍVEL) | Controle de acesso | **Consentimento específico e destacado** (art. 11 I) | Moradores | Vínculo / revogação |
| 7 | Mensagens ao Coral Assist | Atendimento e informação | Legítimo interesse (art. 7º IX) | Público/moradores | Monitoramento operacional |

## 3. Riscos e mitigações

| Risco | Nível | Mitigação implementada |
|---|---|---|
| Acesso indevido a dados de outra unidade | Alto | RLS deny-by-default com `meu_papel()`/`minha_unidade()`; isolamento por unidade |
| Vazamento de imagem/biometria | Alto | Buckets privados; acesso só por URL assinada; RLS restrita à gestão + própria unidade |
| Tratamento de biometria sem consentimento | Alto | Consentimento obrigatório e registrado em `consentimentos` antes de anexar a imagem; alternativa não biométrica de acesso |
| PII exposta pelo assistente de IA | Médio | Corpus sem PII; prompt proíbe divulgar CPF/RG/endereço/salário; nível público sem dados de morador |
| Exposição de credenciais | Alto | Segredos fora do repositório; **rotação pendente dos segredos vazados em prints (item C1 da auditoria)** |
| Excesso de retenção | Médio | Política de retenção definida; eliminação ao fim do vínculo/prazos |
| Falta de rastreabilidade | Médio | Auditoria fire-and-forget das ações sensíveis |

## 4. Direitos dos titulares (art. 18)

Atendidos pelo canal do Encarregado (ver Política de Privacidade, seção 6) e, quando
aplicável, diretamente no sistema (o morador vê os próprios dados, cobranças e
consentimentos). Prazo de resposta conforme a LGPD.

## 5. Pendências de conformidade (plano de ação)

- [ ] **C1 — Rotacionar os segredos vazados** (chave OpenAI, senha do banco) — ação da governança.
- [ ] Formalizar contrato/aditivo de **operador** com a administradora e demais operadores.
- [ ] Designar formalmente o **Encarregado** (registrar em ata) e publicar o contato.
- [ ] Colher e arquivar o **termo de consentimento** assinado por morador que usar imagem/biometria (o sistema registra o aceite; o termo físico/digital deve ser arquivado).
- [ ] Revisar este RIPD a cada novo módulo/operador e, no mínimo, anualmente.

## 6. Conclusão

Os tratamentos têm finalidade legítima e bases legais adequadas. Os riscos de maior
impacto (dados de imagem/biometria) estão mitigados por consentimento registrado,
armazenamento privado e RLS. As pendências da seção 5 — em especial a rotação de
segredos e a formalização documental — devem ser concluídas pela governança.
