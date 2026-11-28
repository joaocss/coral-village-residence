# Estado do projeto e pendências

Atualizado em 28/11/2026. Para retomar o trabalho, comece por aqui.

## Onde estamos

| Frente | Situação |
|---|---|
| Segurança (lotes 1 a 3, 2FA no banco e no Worker, filtro da IA) | No ar e aplicado no Supabase |
| Cadastro aberto no Supabase | Fechado |
| Fotos novas: galeria com 12 fotos, piscina, entrada, capas dos blocos Capri e Maldivas | No ar |
| Coral Assist | Reingerido; responde a confraria das 8h às 22h |
| Preparação do app Android (manifest, ícone maskable, offline, atalhos, assetlinks) | No ar |
| Troca do chat para o Claude Opus 5.5 | Pronta na branch local `ia-claude`, sem push |
| Correções médias (limites de IA e tamanho, push, cron, erros) | No ar (commit `1c7f6bf`) |
| Documentos recebidos em 28/11 | Organizados em `documentos/` e no git; **falta enviar** ao portal |

Decisões tomadas: pacote do app `br.com.coralvillage.app`, nome "Coral Village Residence", conta pessoal na Google Play, confraria das 8h às 22h.

Contas: Supabase do Coral na organização "Vila Coral" (perfil Escola do Chrome, `joao.sena.ufs@gmail.com`); Cloudflare na mesma conta; site e API no Cloudflare Workers (a Vercel não é usada).

## O que foi publicado em 28/11 (commit `1c7f6bf`)

Correções médias da análise, testadas localmente:

- Teto de tamanho nas rotas da API (1 MB para formulários, 15 MB para fotos e documentos) e limite de 60 chamadas de IA por minuto por IP (novo limitador `IA_LIMITER` em `wrangler.jsonc`).
- Erro interno do Supabase ou da OpenAI vai para o log do Worker, não para a resposta.
- Push: inscrição só com perfil ativo e para serviços de push reais; cancelar apaga só a inscrição do próprio usuário; mudar papel, desativar ou excluir login apaga o push dele; o botão Sair do painel cancela o push do aparelho e apaga os históricos da IA.
- Cron de alertas: o resumo sai quando algum item entra no prazo, vence hoje ou venceu ontem, e às segundas como lembrete; erros vão para o log.

Documentos copiados para `documentos/atas`, `documentos/comunicados` e `documentos/manutencao`, já registrados em `db/subir-documentos.py` com categoria e alcance.

Comunicados transcritos para o acervo local do Coral Assist (`rag/corpus/`, fora do git): crianças nas áreas comuns, mudanças pelo GRUVI, boletos da DSC e troca da terceirizada.

Falta rodar, porque escrevem em produção:

```bash
cd /Users/joaosena/Projetos/coral-village-residence && .venv/bin/python db/subir-documentos.py
```

```bash
cd /Users/joaosena/Projetos/coral-village-residence && .venv/bin/python rag/ingerir.py --pasta rag/corpus && .venv/bin/python rag/ingerir.py --pasta rag/fatos --nao-limpar
```

## Rodada de 28/11 à noite (sem commit)

Nova análise de segurança em `docs/ANALISE-SEGURANCA-2026-11-28.md`, com as correções; mascote do Coral Assist; beach tennis, car wash e minimercado como cards principais; página inicial com 8 áreas.

1. Aplicar `db/seguranca-lote4.sql` no SQL Editor do Supabase (com a tradução do Chrome desligada).
2. Commit e push:

```bash
cd /Users/joaosena/Projetos/coral-village-residence && git add -A . && git status --short && git commit -m "Seguranca lote 4, destinatarios de e-mail travados, etiqueta validada, mascote do Coral Assist e areas reorganizadas"
```

```bash
cd /Users/joaosena/Projetos/coral-village-residence && git push origin melhorias-portal && git checkout main && git merge --ff-only melhorias-portal && git push origin main && git checkout melhorias-portal
```

## Pendências que dependem do João

1. **App Android**: seguir `docs/APP-ANDROID.md` (PWABuilder, conta da Play, teste fechado com 12 testadores por 14 dias, variável `ANDROID_SHA256` na Cloudflare).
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
- Dividir `src/index.js` (cerca de 3.100 linhas) e o JS do painel em módulos.
- Testes automatizados no CI (hoje os testes de banco rodam com `bash db/testes/rodar.sh`).
