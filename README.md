# Coral Village Residence — Portal do Condomínio

Portal oficial do condomínio **Coral Village Residence**, em Barra dos Coqueiros/SE.
Site estático (HTML + CSS + JS), sem dependências de build no servidor, publicado no GitHub Pages.

## Páginas

| Arquivo | Conteúdo |
|---|---|
| `index.html` | Início — hero, Coral Assist, áreas comuns, blocos, acesso rápido e gestão |
| `o-condominio.html` | Identidade, blocos, tipologias, frações ideais e plantas humanizadas |
| `estrutura.html` | Estrutura & lazer — cada área com horário, capacidade e regras |
| `normas.html` | Normas de convivência com busca + penalidades e inadimplência |
| `reservas.html` | Reservas de áreas: prazos, taxas e como reservar no GRUVI |
| `guia.html` | Guia do morador: taxas, app, telefones úteis e FAQ em acordeão |
| `documentos.html` | Normativos, manual do proprietário, garantias e plantas |
| `governanca.html` | Sindicância, conselhos, operação, quóruns e histórico de atas |
| `transparencia.html` | Taxa, execução orçamentária (restrita), contratos, seguros e licenças |
| `portais.html` | Boletos, chamados, app, concessionárias e emergências |
| `contato.html` | WhatsApp por assunto, dados oficiais e formulário |
| `coral-assist.html` | Assistente de IA (protótipo com base de demonstração) |
| `area-morador.html` | Área restrita a moradores cadastrados |
| `administracao.html` | Redirecionamento para `governanca.html` (URL antiga) |

## Como editar

As páginas são **geradas** por um script Python, para que cabeçalho, menu e rodapé
fiquem em um lugar só. Não edite os `.html` diretamente — eles são sobrescritos.

```
build.py      cabeçalho, menu, rodapé, ícones SVG e o gerador
paginas.py    registro de todas as páginas (título, descrição, conteúdo)
pag_a.py      início, o condomínio, estrutura & lazer
pag_b.py      normas, reservas, guia do morador, documentos
pag_c.py      governança, transparência, portais, contato, assist, área do morador
```

Para regerar o site após qualquer alteração:

```bash
python3 build.py
```

## Estrutura

```
.
├── *.html              páginas geradas (não editar à mão)
├── estilo.css          sistema de design
├── assets/site.js      menu, busca, acordeão, gráfico, portões e Coral Assist
├── build.py            gerador + templates compartilhados
├── pag_*.py            conteúdo das páginas
├── paginas.py          registro das páginas
├── imagens/            fotos otimizadas (WebP + JPG)
│   └── gestao/         retratos da administração
└── documentos/         PDFs e plantas para download
    └── plantas/        plantas de cadastro (ZIP por bloco)
```

## Paleta e tipografia

Coral `#F0523A` · Coral forte `#C4361F` · Turquesa `#007A7A` · Marinho `#10333D`
Areia `#F7F1EA` · Branco quente `#FFFCF9`

O logo e o mascote seguem no coral original, `#E8604C`. Em telas de gama ampla (P3) o CSS usa tons mais vivos, em `@media (color-gamut: p3)`.

Tipografia: **Fraunces** (títulos) + **Poppins** (interface e texto).

## Coral Assist

O assistente em `coral-assist.html` e no widget flutuante usa hoje uma **base de
demonstração** em `assets/site.js` (constante `BASE`), com cerca de 20 tópicos.

Para ligar ao RAG real, substitua a função `buscarResposta()` por uma chamada ao
serviço escolhido, mantendo o mesmo formato de retorno (`{ resposta, fonte }`).

## Área restrita

Os portões em `transparencia.html` e `area-morador.html` são **demonstrativos** e
rodam no navegador (código `coral2026` em `assets/site.js`). Para uso real é
necessária autenticação no servidor.

## Publicação (GitHub Pages)

O arquivo `.nojekyll` garante que o Pages sirva os arquivos como estão.
Settings → Pages → Branch: `main` / raiz.

---
© 2026 Coral Village Residence · Portal oficial do condomínio
