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
| Rota `/.well-known/assetlinks.json` | `src/index.js`, lê a variável `ANDROID_SHA256` |
| Capturas 1080x1920 e imagem de destaque 1024x500 | `imagens/app/` |

## Passo a passo

### 1. Versão de teste

O projeto Android é gerado pelo Bubblewrap, a ferramenta da Google para TWA, a partir de `app-android/twa-manifest.json` (nome, cores, versão e atalhos). `app-android/projeto/` e `app-android/saida/` são gerados e ficam fora do git: não editar à mão.

```bash
bash /Users/joaosena/Projetos/coral-village-residence/app-android/montar.sh teste
```

O arquivo sai em `app-android/saida/coral-1.0.0-1-teste.apk` e pode ser instalado em qualquer Android, autorizando a instalação fora da loja. Ele abre com a barra de endereço no topo, porque a chave de teste não está ligada ao domínio. Desinstalar antes de instalar a versão da Play: as chaves são diferentes.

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

1. Enviar o `.aab` para **Teste fechado** (passo 5). Na primeira versão, a Play ativa a assinatura pelo Google.
2. Em **Testar e lançar > Configuração > Integridade do app > Assinatura do app**, copiar as duas impressões SHA-256: a do **certificado de assinatura do app** e a do **certificado da chave de upload**.
3. Na Cloudflare (Workers & Pages > `coral-village-residence` > Settings > Variables and Secrets), criar a variável de texto `ANDROID_SHA256` com as duas impressões separadas por vírgula.
4. Conferir que https://coralvillage.com.br/.well-known/assetlinks.json responde com o pacote e as duas impressões. Sem isso, o app abre com uma barra de endereço do Chrome no topo.

### 5. Teste fechado (obrigatório na conta pessoal)

A Google só libera a produção para conta pessoal nova depois de **12 testadores** inscritos no teste fechado por **14 dias seguidos**.

1. **Testar e lançar > Testes > Teste fechado**: criar a faixa, enviar o `.aab` e adicionar a lista de e-mails dos testadores (contas Google).
2. Mandar o link de inscrição para moradores voluntários e para a gestão. Precisam ser 12 que aceitem e mantenham o app instalado.
3. Depois dos 14 dias, pedir acesso à produção em **Painel > Solicitar acesso à produção**.

### 6. Ficha da loja

| Campo | Conteúdo |
|---|---|
| Descrição curta (até 80 caracteres) | Reservas, encomendas, comunicados e chamados do Coral Village Residence. |
| Ícone 512x512 | `icon-512.png` |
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

### 7. Formulários obrigatórios da Play Console

- **Acesso ao app**: o app exige login. Criar um login de morador só para a revisão da Google (papel `morador`, numa unidade de teste) e informar e-mail e senha no formulário. Não entregar login de portaria, que abre fotos e documentos de visitantes reais: nas instruções ao revisor, dizer que essa função é restrita a funcionários.
- **Segurança dos dados**: declarar coleta de nome, e-mail, telefone, CPF, fotos (morador, etiqueta de encomenda), placas de veículos, mensagens (chamados e ocorrências), informações financeiras (cobranças do condomínio) e dados de uso. Dados criptografados em trânsito; exclusão a pedido pelo canal de privacidade.
- **Segurança dos dados, registro de visitantes**: a Google pede que se declare também o que é coletado pelo site que o app abre. Com o módulo ligado, acrescentar fotos (rosto de visitantes, tiradas pela portaria), nome de visitantes e "outras informações pessoais" (número do documento). Finalidade: funcionamento do app e segurança. Sem compartilhamento com terceiros (Supabase e Cloudflare são prestadores). Esses dados são apagados 90 dias depois da última visita. Se o app sair antes de o módulo ser ligado, atualizar o formulário no dia em que ligar; não precisa de novo pacote.
- **Exclusão de conta**: obrigatória porque o portal aceita pedido de cadastro. Link para o formulário: https://coralvillage.com.br/privacidade#excluir-conta. Dentro do app, o caminho é Minha unidade > Excluir minha conta.
- **Classificação de conteúdo**: questionário IARC (app de utilidade, sem conteúdo sensível).
- **Público-alvo**: 18 anos ou mais.
- **Anúncios**: não contém anúncios.

## Câmera

A permissão de câmera é pedida pelo Chrome para o site, e o pacote não deve precisar declará-la. O pacote gerado não a declara: só pede a de notificações. Com o app instalado no celular, tirar uma foto na aba Visitantes com um login de portaria.

## Depois: App Store

Uma TWA não existe no iOS, e um app que só embrulha o site tende a ser recusado pela Apple (diretriz 4.2). O caminho é Capacitor ou app nativo, e a diretriz 4.2.6 pede que app feito sobre template seja publicado pela conta do próprio cliente. Ver a seção "Caminho para as lojas" em `docs/ANALISE-INICIAL.md`.
