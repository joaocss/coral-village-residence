# Organização dos documentos recebidos em 28/11/2026

São 30 PDFs vindos de `~/Downloads` (nomes de arquivo com código, sem título). Este documento diz o que é cada um, para onde vai no portal e com que nível de acesso. Nada foi copiado, indexado ou publicado ainda.

## Destinos possíveis no sistema

| Destino | O que guarda | Quem vê |
|---|---|---|
| Coral Assist público (`rag/corpus/*.md`, `NIVEL: publico`) | Regras e avisos que qualquer visitante pode perguntar | Todos |
| Coral Assist morador (`NIVEL: morador`) | Deliberações de assembleia, informações internas | Logado com perfil ativo |
| Documentos do portal (`documentos_portal`, bucket privado) | O arquivo PDF para download, com categoria e alcance | Conforme o alcance: todos, síndico ou unidades escolhidas |
| Contratos (`contratos` + RAG nível `contrato`) | Contrato vigente, valor, vigência, consulta por IA | Gestão |
| Manutenção (`manutencao_docs`, `manutencao_execucoes`) | OS, relatórios técnicos, certificados de serviço | Gestão e engenheiro |
| Financeiro (`financeiro_lancamentos`, documento `relatorio_financeiro`) | Prestação de contas mensal | Ver a seção de prestação de contas |

## Inventário e destino

### Atas e editais de assembleia

| Arquivo | O que é | Destino | Nome sugerido |
|---|---|---|---|
| `e500e435` (7 p., digitalizado) | Edital e ata da AGE de 25/11/2025, registrados em cartório: orçamento e taxa ordinária, garantidora, enxoval, aprovação do Regimento Interno, preposto judicial | Portal (`ata`, todos) + RAG morador (transcrever) | `atas/ata-age-2025-11-25.pdf` |
| `9cf22e2c` (2 p.) | Edital da AGE de 27/05/2026 | Portal (`comunicado`, todos) | `atas/edital-age-2026-05-27.pdf` |
| `ccaa7646` (11 p., digitalizado) | Ata da AGE de 27/05/2026 com certidão de registro no cartório (nº 4394, 25/09/2026): laudo da Souza Cruz (297 anomalias), cancela de visitantes, conselho fiscal, minimercado | Portal (`ata`, todos) + RAG morador (transcrever) | `atas/ata-age-2026-05-27-registrada.pdf` |
| `9db76d41` (6 p., digitalizado) | A mesma ata de 27/05/2026, sem o registro | Arquivar. Fica a versão registrada (`ccaa7646`) | |
| `1f2c74d2` (1 p.) | Edital da AGE de 25/11/2026: prestação de contas dez/2025 a jun/2026, ar-condicionado no salão, telas e grama do campinho, cobertura de vagas, câmeras, reconhecimento facial, energia solar | Portal (`comunicado`, todos). A ata dessa assembleia ainda não chegou | `atas/edital-age-2026-11-25.pdf` |

As atas digitalizadas não têm texto. Para o Coral Assist responder sobre elas, é preciso transcrever (OCR ou leitura) para `.md` antes de ingerir.

### Comunicados aos moradores

| Arquivo | Data | Assunto | Destino |
|---|---|---|---|
| `ff7e1460` | ago/set 2026 | Horário e regras da confraria aprovados em enquete (17 a 24/08/2026) | RAG público + portal (`comunicado`). Ver o conflito 1 |
| `7c9d7d3c` | 20/08/2026 | Crianças desacompanhadas nas áreas comuns | RAG público + portal |
| `2e52aff6` | 27/06/2026 | Comunicado 06/2026: troca da terceirizada Only Up pela Uniserv | RAG morador + portal |
| `458829d9` | jul 2026 | Regularização da instalação de ar-condicionado | Já existe no acervo (`comunicado-ar-condicionado.md` e `.pdf`). Conferir se é a mesma versão e substituir se for mais nova |
| `f9d0c347` | jul 2026 | Regularização da cortina de vidro nas varandas | Já existe (`informativo-cortina-de-vidro`). Mesmo cuidado |
| `827eb3f1` | 09/12/2025 | Agendamento de mudanças pelo GRUVI e horários de mudança | RAG público (horários de mudança são pergunta frequente) |
| `0249b586` | dez 2025 | DSC: boletos emitidos pela garantidora a partir de 17/12/2025, canais de atendimento | RAG público (onde tirar boleto) |
| `afb9199e` | 21/11/2025 | Envio da minuta do Regimento para a assembleia de 25/11/2025 | Arquivar. Superado pelo Regimento aprovado |

### Contratos

Os contratos vão para o módulo Contratos (gestão), não para o público: trazem CPF do síndico e de terceiros.

| Arquivo | Contratada | Objeto | Valor | Vigência |
|---|---|---|---|---|
| `44f7498d` | Segel Multi Soluções | Manutenção preditiva, preventiva e corretiva (bombas, elétrica, SPDA), atendimento em 4 h | R$ 1.900,00/mês | 12 meses a partir de 16/03/2026 |
| `cbca17b4` | Uniserv (CNPJ 48.812.599/0001-94) | Portaria e ronda: 4 porteiros, 12x36 | R$ 27.946,36/mês | 12 meses |
| `68c95def` | Uniserv (CNPJ 36.358.467/0001-55) | Auxiliar de serviços gerais | R$ 13.201,71/mês | 12 meses |
| `32f5c071` (digitalizado) | J.M Paisagismo | Jardinagem | R$ 1.200,00/mês | dez/2025 a dez/2026, assinado em 16/01/2026 |
| `5de94a8d` | Home Market Soluções | Cessão de espaço para o minimercado autônomo; 5% do faturamento ao condomínio, adiantamento de R$ 10.000,00 | | 3 anos |
| `e6ec70da` | | Cópia idêntica de `32f5c071` | | Arquivar |
| `366773f8` | DK Consultoria | Proposta de SST no eSocial (27/07/2026). É proposta, não contrato assinado | | Guardar só se a gestão for decidir; senão arquivar |
| `7f3e1bd9` | | Cópia idêntica de `366773f8` | | Arquivar |

### Manutenção e certificados

| Arquivo | O que é | Destino |
|---|---|---|
| `400d0c1b` | OS Otis 56069956, preventiva do elevador TP100, 20/07/2026 | Manutenção: execução do item Elevadores (julho). Junta-se às OS de setembro já em `documentos/manutencao/` |
| `233a5f73` | Relatório Segel, tarefa 77070618, 17/07/2026: bombas ok, bomba de incêndio do Capri sem combustível, lâmpadas trocadas | Manutenção: execução + abrir corretiva para o combustível da bomba de incêndio, se ainda não foi resolvido |
| `a5caa4b2` | Certificado Nordeste Dedetizadora: limpeza das caixas d'água, 09/11/2026, garantia de 6 meses | Manutenção: execução do item Caixas d'água; próxima limpeza até 09/05/2027 |
| `20547489` | Certificado Destak: coleta de resíduos de fossa e caixa de gordura | Manutenção: execução do item Fossa e caixa de gordura. Licenças da empresa vencem a partir de 30/04/2027 |

### Prestação de contas (Excelência Condominial)

| Arquivo | Mês | Páginas |
|---|---|---|
| `f4eb037c` | Dezembro de 2025 | 134 |
| `44384e58` | Maio de 2026 | 204 |
| `51f8c386` | Junho de 2026 | 178 |
| `276c53e6` | Julho de 2026 | 223 |
| `714787d7` | Agosto de 2026 | 259 |

Cada pasta tem o demonstrativo nas primeiras páginas e, depois, os comprovantes: notas, guias de INSS e FGTS, pagamentos a pessoas físicas e MEIs com CPF/CNPJ. Proposta:

- **Arquivo completo:** portal com categoria `relatorio_financeiro` e alcance `sindico` (gestão e conselho fiscal).
- **Demonstrativo resumido** (as páginas iniciais, sem comprovantes): portal com alcance `todos`. A prestação de contas é direito de todo condômino; os comprovantes com dados de terceiros não precisam ir para todos.
- **Números:** alimentar `financeiro_lancamentos` com receitas e despesas por mês. Hoje o assistente financeiro usa a constante `FINANCEIRO` do Worker, que só tem abril de 2026.

## Conflitos e pontos de atenção

1. **Horário da confraria: decidido 8h às 22h** (28/11/2026). O site e `rag/fatos/areas-comuns-horarios.md` já estão assim. O comunicado `ff7e1460` e o Regimento do acervo local (arts. 178 e 182) ainda dizem 9h às 22h; por isso o comunicado não entra no Coral Assist com o horário, só com as regras de reserva e cancelamento, e o quadro de fatos prevalece sobre o Regimento. O Coral Assist no ar responde 8h às 18h, porque o índice tem uma versão antiga do Regimento: a reingestão com o quadro de fatos resolve.
2. **Taxa da confraria.** O quadro de fatos diz "sem taxa". O comunicado diz que a primeira reserva de fim de semana é gratuita e a segunda, dentro de 60 dias, custa 20% da taxa condominial (R$ 79,00); o art. 176 do Regimento fala em 5% para a churrasqueira. O quadro de fatos precisa ser corrigido junto com o horário.
3. **CNPJ do condomínio errado nos dois contratos da Uniserv:** consta 63.566.388/0001-01; o correto é 63.656.388/0001-01. Vale pedir aditivo ou correção à Uniserv.
4. **Prestações de contas faltando:** chegaram dezembro de 2025 e maio a agosto de 2026. A AGE de 25/11/2026 votou dezembro de 2025 a junho de 2026, então faltam janeiro a abril para fechar o período, além de setembro e outubro.
5. **Modelo da administradora incompleto:** a carta da prestação de dezembro de 2025 veio com "composta por ____ documentos" e "%administradora.nome%" sem preencher.
6. **Ata pendente:** a AGE de 25/11/2026 aconteceu há três dias; quando a ata chegar, entra como as outras.
7. **Dados pessoais:** contratos (CPF do síndico e da sócia da Home Market), atas (nomes e apartamentos) e prestações de contas (CPF de prestadores) não vão para o nível público.

## Ordem sugerida

1. Decidir a taxa da confraria (o horário já foi decidido: 8h às 22h) e alinhar o quadro de fatos.
2. Reingerir o Coral Assist: Regimento atualizado, comunicados novos, atas transcritas.
3. Subir os PDFs ao portal com categoria e alcance (estender `db/subir-documentos.py`, que já faz isso para `documentos/`).
4. Cadastrar os contratos no módulo Contratos e indexar no nível `contrato`.
5. Lançar as execuções de manutenção e a próxima data da limpeza das caixas d'água.
6. Extrair os demonstrativos e lançar os números no financeiro.
