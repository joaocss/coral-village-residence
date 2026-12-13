# rag/fatos — fatos curados do condomínio

Arquivos `.md` escritos à mão, no mesmo formato do corpus (`FONTE:` / `NIVEL:` no
topo), para fatos que **não estão** — ou estão desatualizados — nos documentos
oficiais já indexados.

Diferente de `rag/corpus/` (gerado por `preparar_corpus.py` e fora do Git), esta
pasta é versionada: o que está aqui é revisado por pessoas e sobrevive a uma
reconstrução do corpus.

## Peso na busca

Tudo o que não é documento-base (Convenção, Regimento, manuais, cartilha,
legislação, tabela de garantias) entra como **complementar**: ganha bônus na
busca do Coral Assist e o prompt manda preferi-lo quando divergir do
documento-base. A regra pelo nome está em `PREFIXOS_BASE`, no `ingerir.py`; para
forçar, use a linha `PESO: base` ou `PESO: complementar` no topo do arquivo.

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

## Quando o documento oficial mudou

Apague os trechos da versão antiga antes de ingerir a nova — senão as duas
disputam a busca e o assistente pode responder pela velha, citando o artigo:

```bash
python rag/remover_documento.py --listar                       # ver o que está indexado
python rag/remover_documento.py --documento regimento-interno-2025-11-25.md
python rag/ingerir.py --pasta rag/corpus --nao-limpar          # ingere a versão nova
```

## Conteúdo

| Arquivo | Fato |
|---|---|
| `areas-comuns-horarios.md` | Horário de funcionamento de cada área comum, com destaque para a confraria (8h às 22h) |
| `provedores-internet.md` | Telefones dos provedores de internet parceiros (H+, Play Net, Netiz, VelozNet, Digital Telecom) |
| `notas-fiscais-equipamentos.md` | Onde ficam as notas fiscais dos equipamentos (com o síndico) e o fornecedor da churrasqueira |
| `multas-recurso.md` | Prazos e passos para recorrer de multa (Regimento, arts. 268 a 272) |
