# App Android (Play Store)

O app é uma TWA (Trusted Web Activity): um app Android que abre o próprio portal em tela cheia, pelo Chrome do celular. Login, câmera, notificações e todo o painel vêm do site; não há segundo código para manter. Atualizar o site atualiza o app.

## Decisões tomadas (28/11/2026)

| Item | Valor | Observação |
|---|---|---|
| Pacote | `br.com.coralvillage.app` | Não muda depois de publicado |
| Nome | Coral Village Residence | Nome na loja e embaixo do ícone, onde o Android pode cortar para "Coral Village…" |
| Conta da Play | Conta pessoal do João | Exige teste fechado com 12 testadores por 14 dias antes da produção |
| Abre em | `/painel` | Sem login, o painel leva para `/entrar` |
| Domínio | `coralvillage.com.br` | Ligado ao app pelo `/.well-known/assetlinks.json` |

## O que já está pronto no site

| Peça | Onde |
|---|---|
| Manifest com nome, cores, `start_url`, atalhos e capturas | `manifest.json` |
| Ícone maskable (fundo até a borda, símbolo na área segura) | `icon-maskable-192.png`, `icon-maskable-512.png` |
| Página sem conexão | `offline.html`, servida pelo service worker |
| Service worker que busca a versão nova quando há internet | `sw.js` |
| Atalhos do ícone: Reservar, Encomendas, Chamados, Coral Assist | o painel abre a aba de `#bloco-...` |
| Tabelas do painel com rolagem horizontal no celular | `painel.html` |
| Rota `/.well-known/assetlinks.json` | `src/index.js`, lê `TENANT.androidImpressoes` |
| Capturas 1080x1920 e imagem de destaque 1024x500 | `imagens/app/` |

## Passo a passo

### 1. Versão de teste

O projeto Android é gerado pelo Bubblewrap, a ferramenta da Google para TWA, a partir de `app-android/twa-manifest.json` (nome, cores, versão e atalhos). `app-android/projeto/` e `app-android/saida/` são gerados e ficam fora do git: não editar à mão.

```bash
bash /Users/joaosena/Projetos/coral-village-residence/app-android/montar.sh teste
```

O arquivo sai em `app-android/saida/coral-1.0.0-1-teste.apk` e pode ser instalado em qualquer Android, autorizando a instalação fora da loja. Ele abre com a barra de endereço no topo, porque a chave de teste não está ligada ao domínio. Desinstalar antes de instalar a versão da Play: as chaves são diferentes.

Para ver o app no celular sem a barra, antes da Play, há uma versão assinada com a chave oficial (passo 2); ela pede a senha da chave:

```bash
bash /Users/joaosena/Projetos/coral-village-residence/app-android/montar.sh celular
```

Sai em `app-android/saida/coral-1.0.0-1-celular.apk`. Também precisa ser desinstalada antes de instalar a versão da Play.

Testado em 08/12/2026 em celular simulado (Android 15): abertura, tela de login, os quatro atalhos no menu do ícone (abertos Reservar e Coral Assist), botão voltar, aviso sem conexão, modo escuro e a variante compactada da loja. A tela cheia foi vista com uma opção de teste do Chrome que dispensa a ligação com o domínio. Falta testar num celular de verdade: login, câmera e notificações.

### 2. Chave e pacote oficial

A chave é criada uma vez só, pelo João, que escolhe a senha:

```bash
bash /Users/joaosena/Projetos/coral-village-residence/app-android/montar.sh chave
```

Ela fica em `~/Chaves/coral-village/coral-upload.p12`, fora do repositório. **Guardar uma cópia fora do computador e a senha no gerenciador de senhas.** Sem a chave não dá para enviar atualizações; com a assinatura pela Play ativada, a Google troca a chave de upload, mas só por solicitação.

Depois, o pacote da loja:

```bash
bash /Users/joaosena/Projetos/coral-village-residence/app-android/montar.sh oficial
```

Sai em `app-android/saida/coral-1.0.0-1.aab`, e a tela mostra a impressão SHA-256 da chave de upload.

Para enviar uma atualização do pacote, aumentar `appVersionCode` (sempre) e `appVersion` em `twa-manifest.json`. Mudança no site não precisa de pacote novo; nome, ícone, cores e atalhos do app precisam.

Em outro computador: Node, SDK do Android com a plataforma 36, JDK 17 (caminho em `CORAL_JAVA_HOME`) e o Bubblewrap:

```bash
npm install --prefix ~/.bubblewrap/cli --ignore-scripts @bubblewrap/cli@1.28.1
```

### 3. Criar o app na Play Console

A conta já existe (pessoal, do João) e está ativa. **Criar app**: nome Coral Village Residence, idioma Português (Brasil), tipo App, gratuito. O app sai publicado em nome do titular da conta; combinar isso com o síndico antes.

### 4. Ligar o domínio ao app

As impressões SHA-256 ficam em `TENANT.androidImpressoes`, no `src/index.js`: as três da assinatura da Google (Play Console > Assinatura de apps > Copiar todas as impressões digitais do certificado) e a da chave de upload. São dados públicos. Ficam no código porque uma variável de texto criada no painel da Cloudflare pode ser sobrescrita no deploy seguinte.

1. Depois de publicar, conferir que https://coralvillage.com.br/.well-known/assetlinks.json responde com o pacote e as quatro impressões. Sem isso, o app abre com uma barra de endereço do Chrome no topo.
2. Depois do primeiro envio do `.aab`, conferir se as impressões na Play continuam as mesmas. Se a Google trocar a chave, acrescentar a nova.

### 5. Teste fechado (obrigatório na conta pessoal)

A Google só libera a produção para conta pessoal nova depois de **12 testadores** inscritos no teste fechado por **14 dias seguidos**.

Em 08/12/2026 a versão 1 (1.0.0) foi publicada no **teste interno**, liberada para as listas `joaocss` e `Coral Village interno`, as duas com contas do João (link de inscrição na aba Testadores). Antes de instalar pela Play, desinstalar o APK de teste: a assinatura é outra. No teste fechado (faixa Alpha, só Brasil), o rascunho da versão está montado e a lista "Coral Village teste fechado" tem 12 contas, tiradas dos logins do portal; o envio espera as declarações do passo 7, e o link de inscrição só aparece depois de publicado. São 12 contas, mas menos de 12 pessoas: incluir mais gente para ter folga. A Play recusa e-mail sem Conta Google (dois moradores, com Yahoo e Hotmail, ficaram de fora). Quem entra no teste interno não recebe o fechado, e só o fechado conta para os 14 dias: usar o interno só para a conferência do João.

1. **Testar e lançar > Testes > Teste fechado**: criar a faixa, enviar o `.aab` e adicionar a lista de e-mails dos testadores (contas Google).
2. Mandar o link de inscrição para moradores voluntários e para a gestão. Precisam ser 12 que aceitem e mantenham o app instalado.
3. Depois dos 14 dias, pedir acesso à produção em **Painel > Solicitar acesso à produção**.

### 6. Ficha da loja

| Campo | Conteúdo |
|---|---|
| Descrição curta (até 80 caracteres) | Reservas, encomendas, comunicados e chamados do Coral Village Residence. |
| Ícone 512x512 | `icon-maskable-512.png` (o `icon-512.png` tem cantos transparentes, que a Play mostra em preto) |
| Imagem de destaque 1024x500 | `imagens/app/destaque-play.png` |
| Capturas de celular | `imagens/app/tela-*.png` (vale acrescentar capturas do painel logado, tiradas no celular; nenhuma com rosto, nome ou documento de pessoa real) |
| Política de privacidade | https://coralvillage.com.br/privacidade |
| Categoria | Estilo de vida |
| Contato | e-mail da administração |

Descrição completa sugerida:

> App oficial dos moradores do Coral Village Residence, em Barra dos Coqueiros (SE).
>
> No app você reserva as áreas comuns, acompanha encomendas, autoriza visitantes e vê as visitas registradas na sua unidade, abre chamados de manutenção, recebe comunicados da administração, vota nas enquetes e consulta cobranças e a segunda via.
>
> O Coral Assist responde dúvidas sobre normas, horários e regras do condomínio com base no Regimento Interno, na Convenção e nos manuais oficiais, sempre indicando de onde veio a resposta.
>
> A portaria do condomínio usa o mesmo app para registrar encomendas e visitantes.
>
> O acesso à área do morador é liberado pela administração do condomínio.
>
> O app é destinado a moradores, proprietários e funcionários do condomínio com 18 anos ou mais. Não há cobrança para instalar nem para usar.

### 7. Formulários obrigatórios da Play Console

Situação em 08/12/2026, em Política > Conteúdo do app (nada foi enviado para revisão):

| Declaração | Situação |
|---|---|
| Política de Privacidade, Anúncios, Apps governamentais, Apps de saúde, ID de publicidade, Recursos financeiros, Classificações de conteúdo | Concluídas |
| Segurança dos dados | Preenchida; a Play só aceita o envio depois de Público-alvo |
| Detalhes do login | Login "Revisão Google Play" criado por convite (morador, sem unidade); faltam a senha e a caixa de acesso total, que a Play exige para salvar |
| Público-alvo e conteúdo | Só abre depois de Detalhes do login; responder 18 anos ou mais |
| Status de comerciante | Falta a declaração do titular da conta |

Categoria (Estilo de vida), e-mail da administração e site já estão nas Configurações da loja.

- **Acesso ao app**: o app exige login. Criar um login de morador só para a revisão da Google (papel `morador`, sem unidade, porque as 192 unidades do banco são apartamentos reais) e informar e-mail e senha no formulário. Não entregar login de portaria, que abre fotos e documentos de visitantes reais: nas instruções ao revisor, dizer que essa função é restrita a funcionários.
- **Segurança dos dados**: declarados nome, e-mail, ID de usuário, endereço (unidade), telefone, outras informações (CPF, documento, placa), cobranças, perguntas ao Coral Assist, fotos, vídeos, áudios, arquivos, interações no app, textos de chamados e ocorrências e identificador do aparelho (avisos). Nada compartilhado com terceiros: Supabase, Cloudflare, OpenAI, Resend e Meta foram tratados como prestadores. Dados criptografados em trânsito; exclusão a pedido pelo canal de privacidade.
- **Segurança dos dados, registro de visitantes**: a Google pede que se declare também o que é coletado pelo site que o app abre. Os tipos usados pelo módulo (nome, foto e número do documento) já estão na declaração. O visitante recorrente (09/12/2026) usa os mesmos tipos e só muda o prazo de guarda, então a declaração não precisou mudar. Rever o formulário se o portal passar a coletar outro tipo de dado.
- **Exclusão de conta**: obrigatória porque o portal aceita pedido de cadastro. Link para o formulário: https://coralvillage.com.br/privacidade#excluir-conta. Dentro do app, o caminho é Minha unidade > Excluir minha conta.
- **Classificação de conteúdo**: respondida em 08/12/2026, com resultado Livre no Brasil e o aviso "Usuários interagem". Só duas respostas são "sim": usuários trocam conteúdo (chamados e fotos entre morador e gestão) e há conteúdo online (o portal e o Coral Assist). Bloqueio e denúncia entre usuários foram respondidos como "não"; refazer o questionário se o portal ganhar chat, denúncia ou compras.
- **Público-alvo**: 18 anos ou mais. O texto está em `pag_termos.py` (https://coralvillage.com.br/termos), e o cadastro pede a declaração de maioridade.
- **Anúncios**: não contém anúncios.

## Câmera

A permissão de câmera é pedida pelo Chrome para o site, e o pacote não deve precisar declará-la. O pacote gerado não a declara: só pede a de notificações. Com o app instalado no celular, tirar uma foto na aba Visitantes com um login de portaria.

## Depois: App Store

Uma TWA não existe no iOS, e um app que só embrulha o site tende a ser recusado pela Apple (diretriz 4.2). O caminho é Capacitor ou app nativo, e a diretriz 4.2.6 pede que app feito sobre template seja publicado pela conta do próprio cliente. Ver a seção "Caminho para as lojas" em `docs/ANALISE-INICIAL.md`.
