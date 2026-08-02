#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Coral Assist - preparacao do corpus textual para o RAG.

Varre uma pasta (o acervo) e todas as subpastas, converte cada documento
textual (PDF/DOCX/XLSX/TXT/MD) para markdown e grava em uma pasta de saida
no formato que o ingerir.py espera: um .md por documento, com a 1a linha
"FONTE: <rotulo citavel>".

O que NAO entra: plantas/projetos/CAD e imagens (sao pulados). PDFs escaneados
(sem texto extraivel) sao listados num relatorio para OCR posterior.

Requisitos:
    pip install "markitdown[all]"

Uso (rodando de dentro da pasta do acervo):
    python C:\\Users\\JOAOSA\\Claude\\Projects\\coral-village-residence\\rag\\preparar_corpus.py --raiz .

Ou apontando tudo explicitamente:
    python preparar_corpus.py --raiz "C:\\Users\\JOAOSA\\Claude\\Projects\\Coral-Village" --saida corpus

Por padrao a saida e a pasta "corpus" ao lado deste script (rag/corpus),
que ja esta no .gitignore do repositorio do site.
"""
import argparse
import os
import re
import sys

# No Windows o console costuma ser cp1252 e quebra ao imprimir acentos/simbolos.
# Forca UTF-8 na saida, substituindo o que nao couber, para nunca abortar por print.
for _fluxo in (sys.stdout, sys.stderr):
    try:
        _fluxo.reconfigure(encoding="utf-8", errors="replace")
    except Exception:
        pass

try:
    from markitdown import MarkItDown
except ImportError:
    sys.exit('Falta a lib markitdown. Rode: pip install "markitdown[all]"')

# Extensoes que tentamos converter (o resto e ignorado).
EXTENSOES_TEXTO = {".pdf", ".docx", ".xlsx", ".txt", ".md"}

# Preferencia quando o mesmo documento existe em varios formatos na mesma pasta:
# usa o de melhor qualidade de texto e ignora os demais.
PRIORIDADE_EXTENSAO = {".md": 0, ".txt": 1, ".docx": 2, ".xlsx": 3, ".pdf": 4}

# Pastas de plantas/projetos puladas por padrao (use --incluir-plantas para forcar).
PASTAS_PLANTAS = ("PROJETOS APROVADOS", "PROJETOS EXECUTIVOS")

# Pastas sempre ignoradas (ferramentas/sistema, nao sao conteudo do acervo).
PASTAS_IGNORADAS = ("assistente-ia", "__pycache__", ".git", "corpus")

# Nomes de arquivo de planta/CAD (codigos tipo 019-ARQ-PL-001) tambem sao pulados.
PADRAO_PLANTA = re.compile(r"\d{3}-[A-Z]{3}-", re.IGNORECASE)

# Abaixo deste numero de caracteres, o documento e tratado como "sem texto"
# (provavel PDF escaneado ou planta) e vai para o relatorio, sem virar corpus.
MIN_CARACTERES = 200


CONECTORES = {"de", "do", "da", "dos", "das", "e", "ou", "a", "o", "em",
              "no", "na", "nos", "nas", "para", "por", "com"}


def limpar_rotulo(texto):
    """Transforma um nome de pasta/arquivo em um rotulo legivel de fonte."""
    texto = re.sub(r"^\s*\d+\s*[-.]\s*", "", texto)      # remove "12- " do inicio
    texto = texto.replace("_", " ").replace("-", " ")
    texto = re.sub(r"\s+", " ", texto).strip().lower()
    palavras = []
    for i, palavra in enumerate(texto.split()):
        if palavra in CONECTORES and i > 0:
            palavras.append(palavra)
        else:
            palavras.append(palavra.capitalize())
    return " ".join(palavras)


def limpar_markdown(texto):
    """Remove imagens/base64 e ruido do markdown antes de virar corpus."""
    # Imagens markdown (inclui data:image;base64 enormes) e links de dados soltos
    texto = re.sub(r"!\[[^\]]*\]\([^)]*\)", "", texto)
    texto = re.sub(r"data:image/[^\s)\"']+", "", texto)
    texto = re.sub(r"\n{3,}", "\n\n", texto)             # colapsa linhas em branco
    linhas = [linha.rstrip() for linha in texto.splitlines()]
    return "\n".join(linhas).strip()


def criar_slug(texto):
    texto = texto.lower()
    texto = (texto.replace("á", "a").replace("à", "a").replace("â", "a")
             .replace("ã", "a").replace("é", "e").replace("ê", "e")
             .replace("í", "i").replace("ó", "o").replace("ô", "o")
             .replace("õ", "o").replace("ú", "u").replace("ç", "c"))
    texto = re.sub(r"[^a-z0-9]+", "-", texto).strip("-")
    return texto[:80] or "documento"


def eh_planta(caminho_rel, incluir_plantas):
    if incluir_plantas:
        return False
    caminho_maiusc = caminho_rel.upper()
    if any(p in caminho_maiusc for p in PASTAS_PLANTAS):
        return True
    return bool(PADRAO_PLANTA.search(os.path.basename(caminho_rel)))


def escolher_arquivos(raiz, incluir_plantas):
    """Retorna a lista de arquivos a converter, ja de-duplicada por (pasta, nome)."""
    grupos = {}  # (pasta, stem) -> caminho de melhor prioridade
    for pasta_atual, subpastas, arquivos in os.walk(raiz):
        # nao desce em pastas ignoradas
        subpastas[:] = [s for s in subpastas if s not in PASTAS_IGNORADAS]
        for nome in arquivos:
            if nome.startswith("~") or nome.startswith("."):
                continue  # temporarios do Office (~$...) e ocultos
            ext = os.path.splitext(nome)[1].lower()
            if ext not in EXTENSOES_TEXTO:
                continue
            caminho = os.path.join(pasta_atual, nome)
            caminho_rel = os.path.relpath(caminho, raiz)
            if eh_planta(caminho_rel, incluir_plantas):
                continue
            stem = os.path.splitext(nome)[0].lower()
            chave = (pasta_atual, stem)
            atual = grupos.get(chave)
            if atual is None or PRIORIDADE_EXTENSAO[ext] < PRIORIDADE_EXTENSAO[
                    os.path.splitext(atual)[1].lower()]:
                grupos[chave] = caminho
    return sorted(grupos.values())


def rotulo_fonte(raiz, caminho):
    """Fonte citavel = nome da pasta de topo do acervo (ex: 'Manual do Proprietario')."""
    caminho_rel = os.path.relpath(caminho, raiz)
    partes = caminho_rel.replace("\\", "/").split("/")
    topo = partes[0] if len(partes) > 1 else os.path.splitext(partes[0])[0]
    return limpar_rotulo(topo)


def nome_saida(raiz, caminho, usados):
    caminho_rel = os.path.relpath(caminho, raiz)
    partes = caminho_rel.replace("\\", "/").split("/")
    base = criar_slug(partes[0]) + "__" + criar_slug(os.path.splitext(partes[-1])[0])
    nome = base
    contador = 2
    while nome in usados:
        nome = f"{base}-{contador}"
        contador += 1
    usados.add(nome)
    return nome + ".md"


def main():
    dir_script = os.path.dirname(os.path.abspath(__file__))
    analisador = argparse.ArgumentParser(description="Prepara o corpus textual do acervo.")
    analisador.add_argument("--raiz", default=os.getcwd(),
                            help="pasta do acervo (padrao: pasta atual)")
    analisador.add_argument("--saida", default=os.path.join(dir_script, "corpus"),
                            help="pasta de saida dos .md (padrao: rag/corpus)")
    analisador.add_argument("--min-caracteres", type=int, default=MIN_CARACTERES,
                            help=f"minimo de caracteres para virar corpus (padrao: {MIN_CARACTERES})")
    analisador.add_argument("--incluir-plantas", action="store_true",
                            help="nao pular pastas de projetos/plantas")
    analisador.add_argument("--nivel", default="publico",
                            choices=["publico", "morador", "gestao", "sindico"],
                            help="nivel de acesso gravado em cada .md (padrao: publico)")
    args = analisador.parse_args()

    raiz = os.path.abspath(args.raiz)
    saida = os.path.abspath(args.saida)
    if not os.path.isdir(raiz):
        sys.exit(f"Pasta nao encontrada: {raiz}")
    os.makedirs(saida, exist_ok=True)

    arquivos = escolher_arquivos(raiz, args.incluir_plantas)
    print(f"Acervo: {raiz}")
    print(f"Saida:  {saida}")
    print(f"{len(arquivos)} documento(s) textual(is) a processar.\n")

    conversor = MarkItDown()
    usados = set()
    convertidos, sem_texto, erros = 0, [], []

    for caminho in arquivos:
        rel = os.path.relpath(caminho, raiz)
        try:
            texto = limpar_markdown(conversor.convert(caminho).text_content or "")
        except Exception as e:
            erros.append(f"{rel}  ->  {e}")
            print(f"  ERRO   {rel}")
            continue

        if len(texto) < args.min_caracteres:
            sem_texto.append(rel)
            print(f"  vazio  {rel}  ({len(texto)} car.)")
            continue

        fonte = rotulo_fonte(raiz, caminho)
        arquivo_saida = os.path.join(saida, nome_saida(raiz, caminho, usados))
        with open(arquivo_saida, "w", encoding="utf-8", newline="\n") as f:
            f.write(f"FONTE: {fonte}\nNIVEL: {args.nivel}\n\n{texto}\n")
        convertidos += 1
        print(f"  ok     {rel}  [fonte: {fonte}]")

    # Relatorio
    caminho_relatorio = os.path.join(saida, "_relatorio.txt")
    with open(caminho_relatorio, "w", encoding="utf-8", newline="\n") as f:
        f.write(f"Convertidos: {convertidos}\n")
        f.write(f"Sem texto (revisar / OCR): {len(sem_texto)}\n")
        f.write(f"Erros: {len(erros)}\n\n")
        if sem_texto:
            f.write("== SEM TEXTO (provavel escaneado/planta; precisa de OCR) ==\n")
            f.write("\n".join(sem_texto) + "\n\n")
        if erros:
            f.write("== ERROS ==\n")
            f.write("\n".join(erros) + "\n")

    print(f"\nConcluido: {convertidos} convertidos, {len(sem_texto)} sem texto, "
          f"{len(erros)} erros.")
    print(f"Relatorio: {caminho_relatorio}")
    print("Revise os .md gerados (principalmente a linha FONTE:) antes de ingerir.")


if __name__ == "__main__":
    main()
