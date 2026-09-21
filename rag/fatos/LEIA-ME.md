# rag/fatos — fatos curados do condomínio

Arquivos `.md` escritos à mão, no mesmo formato do corpus (`FONTE:` / `NIVEL:` no
topo), para fatos que **não estão** — ou estão desatualizados — nos documentos
oficiais já indexados.

Diferente de `rag/corpus/` (gerado por `preparar_corpus.py` e fora do Git), esta
pasta é versionada: o que está aqui é revisado por pessoas e sobrevive a uma
reconstrução do corpus.

## Quando usar

Um documento oficial foi **alterado** (assembleia, aditamento do Regimento) e o
acervo indexado ainda tem a versão antiga. Enquanto o documento novo não entra no
corpus, o assistente responde pelo texto velho — com a citação do artigo, o que
faz a resposta errada parecer confiável.

## Como aplicar

O caminho certo é **substituir o documento desatualizado no corpus e reingerir
tudo** (`ingerir.py` apaga os trechos do corpus antes de inserir, então a versão
antiga some):

```bash
cp rag/fatos/*.md rag/corpus/            # leva os fatos curados junto
python rag/ingerir.py --pasta rag/corpus
```

Para acrescentar só os fatos, sem mexer no resto:

```bash
python rag/ingerir.py --pasta rag/fatos --nao-limpar
```

> Atenção: com `--nao-limpar` os trechos antigos continuam no banco e disputam a
> busca com os novos. Serve para tapar um buraco rápido, não para corrigir um
> documento que mudou.

## Conteúdo

| Arquivo | Fato |
|---|---|
| `areas-comuns-horarios.md` | Horário de funcionamento de cada área comum, com destaque para a confraria (8h às 22h) |
