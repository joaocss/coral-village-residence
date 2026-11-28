# Nova análise de segurança (28/11/2026)

Segunda rodada, feita depois dos lotes 1 a 3, do 2FA e das correções médias, sobre o commit `1c7f6bf`. Três revisões independentes, somente leitura: Worker (`src/index.js`), banco (migrações em `db/`, com a suíte pgTAP e 18 testes extras de confirmação) e front-end (`painel.html`, `assets/site.js`, `sw.js`). Os achados abaixo foram confirmados lendo o código ou em teste; o que foi corrigido nesta rodada está marcado.

## Situação dos achados da primeira análise

| Achado | Situação |
|---|---|
| Planilha pública, XSS no definir-senha, webhook do WhatsApp sem secret | Corrigidos |
| Login desativado com acesso | Corrigido no banco e no Worker; as duas rotas que escapavam (`financeiro/perguntar`, `monitor/acesso`) foram corrigidas nesta rodada |
| Síndico mexendo no superadmin | Corrigido |
| Enumeração de e-mails e oráculo de CPF | Parcial: curinga recusado, limite por IP e aprovação só com o e-mail do cadastro; o "esqueci a senha" ainda informa se o e-mail existe |
| Documentos do portal sem alcance no Storage | Corrigido |
| Reservas, chamados e visitantes forjados pelo morador | Corrigido; sobras fechadas nesta rodada |
| 2FA só na tela | Corrigido (banco, Worker e painel); o 2FA segue opcional para quem não ativou |
| XSS pelas respostas da IA | Corrigido no site e no painel |
| Superadmin com acesso total | Parcial: auditoria e consentimento só leitura; o resto continua liberado (decisão comercial) |
| Ingestão com nível inválido | Corrigido |
| Módulos desligados acessíveis pela API | Aberto |
| Portaria, jurídico e administradora leem CPF de todos os moradores | Aberto |

## Corrigido nesta rodada

**E-mail com o remetente oficial (o mais grave).** Qualquer morador mandava "Reserva aprovada" para qualquer endereço, sem limite; avisos de encomenda, cobrança, advertência e jurídico também aceitavam destinatário vindo da tela, inclusive lista. Agora o destinatário precisa ser um endereço só e cadastrado como morador ou login; o morador só avisa a própria solicitação, para o próprio e-mail; as rotas de e-mail têm limite por IP; o HTML da advertência é escapado.

**Leitura de etiqueta de encomenda.** Validada com quatro etiquetas (Correios, Mercado Livre, Shopee, Amazon): 15 de 15 campos certos depois dos ajustes. A unidade só volta se o bloco for identificado e ela existir no cadastro (antes, "AP 1203" sem bloco podia casar com outro bloco); o rastreio vem sem espaços; a descrição só traz o que está impresso. No painel, a busca do morador pelo nome ignora "da", "de" e afins (antes "Maria da Silva" casava com "Pedro da Silva" e o aviso por e-mail ia para a pessoa errada), exige vencedor único e procura dentro da unidade lida; a foto é reduzida para 1.600 px antes do envio.

**Banco (`db/seguranca-lote4.sql`, 12 testes novos).**
- Comunicados, mural, achados, enquetes e áreas exigem perfil ativo; o alvo de comunicados só é visível para a gestão e a própria unidade.
- O bucket de achados e perdidos não pode mais ser listado por visitante anônimo.
- A prova de consentimento não some quando o morador é apagado.
- Reserva do morador: área ativa, dentro da antecedência máxima, e o e-mail e o nome do solicitante vêm do login.
- Autorização de visitante vale no máximo 90 dias; morador não grava biometria.
- No Worker, o autocadastro só aprova sozinho o cadastro de proprietário (que só a gestão edita); inquilino e dependente ficam pendentes.

**Outros.** Teto de tamanho também sem `Content-Length`; contratos geram os vetores antes de apagar os antigos; portão do 2FA não libera quando a lista de fatores falha; todas as saídas do painel limpam push e históricos; link de foto dos achados só aceita `https`; `%` solto no endereço não trava o painel; o service worker não guarda endereços com token; as páginas não podem ser embutidas em outro site (`X-Frame-Options` e `frame-ancestors`).

## Continua aberto

1. Módulos desligados continuam acessíveis pela API e pelo banco.
2. Portaria, jurídico e administradora leem CPF, telefone e biometria de todos os moradores.
3. "Esqueci a senha" informa se o e-mail existe (resposta neutra muda a mensagem da tela).
4. Superadmin lê CPFs e apaga moradores, contratos e acervo da IA.
5. Reaplicar migrações antigas (`politicas.sql`, `comunidade.sql`) desfaz correções posteriores; manter a regra de nunca reaplicar arquivo antigo.
6. Sem política de segurança de conteúdo (CSP) completa: o painel usa muito script em linha.
7. URL da API relativa no front (necessário mudar para o app iOS).
