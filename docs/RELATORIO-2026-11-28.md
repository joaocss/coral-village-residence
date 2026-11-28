# Relatório da rodada de 28/11/2026

Tudo abaixo está publicado em coralvillage.com.br (último commit `34304c2`). As migrações de banco foram aplicadas no Supabase e conferidas. A branch local `ia-claude` (troca da IA para a Anthropic) fica guardada sem publicar.

## Segurança

Duas análises completas e quatro lotes de correção.

- Lote 1: planilha e documentos internos fora do site público, falha de injeção no definir-senha corrigida, webhook do WhatsApp exige segredo.
- Lote 2: login desativado perde o acesso, síndico não mexe no superadmin, enumeração de e-mail e CPF dificultada, documentos do portal respeitam o alcance, testes de banco.
- Lote 3: morador não forja reservas, chamados, visitantes, família nem votos; auditoria e consentimento viram prova; RPCs da IA só para o Worker.
- 2FA: vale no banco e no Worker, não só na tela; bloqueia quando a verificação falha.
- Lote 4: e-mail com remetente oficial só para destinatário cadastrado e com limite por IP; comunicados, mural, achados, enquetes e áreas exigem perfil ativo; bucket de achados não é listado sem login; reserva usa nome e e-mail do login; autorização de visitante de no máximo 90 dias; morador não grava biometria.
- Outros: filtro nas respostas da IA, limites de tamanho e de uso da IA, erros sem detalhe interno, site não pode ser embutido em outro site, autocadastro desligado.

São 61 testes de banco, todos passando (`bash db/testes/rodar.sh`). Detalhes em `docs/ANALISE-SEGURANCA-2026-11-28.md`.

## Conteúdo e site

- Os 30 PDFs foram organizados: 12 entraram no portal (29 documentos, cada um com arquivo no Storage) e o assistente foi realimentado. Ver `docs/ORGANIZACAO-DOCUMENTOS.md`.
- Horários: confraria das 8h às 22h; beach tennis das 5h30 às 22h, uso livre, com a reserva para uso exclusivo prevista no Regimento.
- Fotos novas: piscina, car wash, entrada, estacionamento, blocos Capri e Maldivas, salão de festas, massagem e musculação. Lazer com 8 áreas, 9 cards e galeria.
- O passarinho virou ícone e mascote do Coral Assist.
- O "Instalar app" foi para o canto esquerdo, com opção de fechar por 15 dias, e não cobre mais o botão do assistente.

## Portaria e moradores

- Leitor de etiquetas validado com Correios, Mercado Livre, Shopee e Amazon: 15 de 15 campos certos. Unidade só volta se o bloco for identificado e ela existir; busca do morador pelo nome exige vencedor único dentro da unidade.
- Importação de moradores aceita formatos como "Bloco Bali Apto 307", "BALI-101" ou bloco e apartamento em colunas, e ignora duplicados.
- Botão "Vincular logins" liga o morador ao login quando e-mail e unidade batem, com modo de conferência antes de aplicar.
- Os 30 PDFs (inclusive os 5 escaneados) não têm o cadastro de moradores. O portal tem 4 moradores para 192 unidades; a planilha será pedida à Excelência Condominial (app GRUVI).

## App Android

Preparação pronta: manifest, ícones maskable, página offline, atalhos e assetlinks. Roteiro em `docs/APP-ANDROID.md`.

## Pendências

Lista completa em `docs/PENDENCIAS.md`.

1. Planilha de moradores da Excelência; depois importar e vincular logins.
2. Publicar o app na Play Store (12 testadores por 14 dias, variável `ANDROID_SHA256`).
3. Mudar o Branch control na Cloudflare; hoje qualquer push publica em produção.
4. Apagar a conta de teste `teste-cadastro-fechado@example.invalid` quando quiser.
5. Decidir a taxa da confraria e lançar os contratos no módulo Contratos (CNPJ da Uniserv com erro de digitação).
6. Trocar para a IA da Anthropic (chave e merge da `ia-claude`).

Abertos de segurança que dependem de decisão: módulos desligados acessíveis pela API; portaria, jurídico e administradora vendo CPF de todos; "esqueci a senha" revela se o e-mail existe; alcance do superadmin.
