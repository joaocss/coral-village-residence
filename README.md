# Coral Village Residence — Portal do Condomínio

Portal informativo do condomínio **Coral Village Residence**, em Barra dos Coqueiros/SE.
Site estático (HTML + CSS), sem dependências de build, otimizado para desempenho e para publicação no GitHub Pages.

## Páginas

| Arquivo | Conteúdo |
|---|---|
| `index.html` | Início — aérea do condomínio, boas-vindas e destaques |
| `o-condominio.html` | Identidade, blocos (Bali, Capri, Maldivas), tipologias e plantas |
| `estrutura.html` | Estrutura & lazer com fotos reais e horários |
| `normas.html` | Normas de convivência |
| `reservas.html` | Reservas de áreas |
| `guia.html` | Guia do morador |
| `documentos.html` | Manual, garantias, manutenção e plantas para download |
| `portais.html` | Chamados e boletos (portais externos) |
| `administracao.html` | Síndico, subsíndico e conselhos |
| `contato.html` | Contato e portaria |

## Estrutura

```
.
├── *.html              páginas do site
├── estilo.css          folha de estilo (paleta oficial Coral Village)
├── imagens/            fotos otimizadas (WebP + JPG)
│   └── gestao/         retratos da administração
└── documentos/         PDFs e plantas para download
    └── plantas/        plantas de cadastro (ZIP por bloco)
```

## Paleta oficial

Coral `#E8604C` · Coral hover `#FF7F6A` · Coral claro `#FFD1C1` · Areia `#F4EAE1` · Turquesa `#4CB9B9` · Texto `#3D3D3D` · Branco quente `#FFFAF7`. Tipografia: **Poppins**.

## Publicação (GitHub Pages)

O arquivo `.nojekyll` garante que o GitHub Pages sirva os arquivos como estão.
Basta ativar o Pages em **Settings → Pages → Branch: `main` / raiz**.

---
© 2026 Coral Village Residence · Portal informativo do condomínio
