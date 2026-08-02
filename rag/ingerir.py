#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Coral Assist - ingestao do acervo textual no banco de vetores (Supabase).

Le arquivos .md/.txt de uma pasta, divide em trechos, gera embeddings na
OpenAI e grava na tabela `documentos`. Rode sempre que os documentos mudarem.

Uso:
    python ingerir.py --pasta ../corpus
    python ingerir.py --pasta ../corpus --nao-limpar   # sem apagar o que ja existe

Cada arquivo vira uma ou mais linhas. O rotulo de fonte citavel vem da
primeira linha "FONTE: ..." do arquivo; se ausente, e derivado do nome.

Variaveis de ambiente (ou arquivo .env na pasta rag/):
    OPENAI_API_KEY
    SUPABASE_URL          https://<projeto>.supabase.co
    SUPABASE_SERVICE_KEY  service_role key
Opcionais:
    MODELO_EMBEDDING      padrao "text-embedding-3-small"
"""
import argparse
import os
import sys
import time

import requests

try:
    from openai import OpenAI
except ImportError:
    sys.exit("Falta a lib openai. Rode: pip install -r requirements.txt")

MODELO_EMBEDDING_PADRAO = "text-embedding-3-small"
TAMANHO_TRECHO = 1000       # caracteres por trecho
SOBREPOSICAO = 150          # caracteres repetidos entre trechos vizinhos
LOTE_EMBEDDING = 64         # trechos por chamada de embedding
LOTE_INSERCAO = 200         # linhas por insert no Supabase


def carregar_env():
    """Le um .env simples ao lado deste script, sem sobrescrever o ambiente."""
    caminho = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env")
    if not os.path.exists(caminho):
        return
    with open(caminho, encoding="utf-8") as arquivo:
        for linha in arquivo:
            linha = linha.strip()
            if not linha or linha.startswith("#") or "=" not in linha:
                continue
            chave, valor = linha.split("=", 1)
            valor = valor.strip().strip('"').strip("'")
            if valor.startswith("<"):
                continue  # ignora placeholders "<...>" nao preenchidos
            os.environ.setdefault(chave.strip(), valor)


def exigir(nome):
    valor = os.environ.get(nome)
    if not valor:
        sys.exit(f"Variavel {nome} nao definida (defina no ambiente ou em rag/.env).")
    return valor


def rotulo_do_nome(nome_arquivo):
    """Deriva uma fonte legivel do nome do arquivo, ex: regimento-interno.md -> Regimento Interno."""
    base = os.path.splitext(nome_arquivo)[0]
    base = base.replace("_", " ").replace("-", " ")
    return " ".join(p.capitalize() for p in base.split())


NIVEIS_VALIDOS = {"publico", "morador", "gestao", "sindico"}


def ler_documentos(pasta):
    """Retorna lista de (texto, fonte, nivel, documento) para cada arquivo .md/.txt.

    Lê no topo do arquivo as linhas opcionais "FONTE: ..." e "NIVEL: ...".
    Sem FONTE, o rótulo vem do nome. Sem NIVEL, assume 'publico'.
    """
    if not os.path.isdir(pasta):
        sys.exit(f"Pasta nao encontrada: {pasta}")
    documentos = []
    for nome in sorted(os.listdir(pasta)):
        if not nome.lower().endswith((".md", ".txt")):
            continue
        caminho = os.path.join(pasta, nome)
        with open(caminho, encoding="utf-8") as arquivo:
            texto = arquivo.read().lstrip()
        fonte = rotulo_do_nome(nome)
        nivel = "publico"
        # consome ate duas linhas de cabecalho (FONTE:/NIVEL:) em qualquer ordem
        for _ in range(2):
            partes = texto.split("\n", 1)
            cabecalho = partes[0].strip()
            chave = cabecalho.upper()
            if chave.startswith("FONTE:"):
                fonte = cabecalho.split(":", 1)[1].strip()
            elif chave.startswith("NIVEL:"):
                candidato = cabecalho.split(":", 1)[1].strip().lower()
                nivel = candidato if candidato in NIVEIS_VALIDOS else "publico"
            else:
                break
            texto = partes[1] if len(partes) > 1 else ""
        documentos.append((texto.strip(), fonte, nivel, nome))
    if not documentos:
        sys.exit(f"Nenhum .md/.txt em {pasta}.")
    return documentos


def dividir_em_trechos(texto):
    """Divide o texto em trechos com sobreposicao, respeitando fim de paragrafo."""
    texto = texto.strip()
    if not texto:
        return []
    trechos = []
    inicio = 0
    tamanho = len(texto)
    while inicio < tamanho:
        fim = min(inicio + TAMANHO_TRECHO, tamanho)
        if fim < tamanho:
            corte = texto.rfind("\n\n", inicio, fim)
            if corte == -1:
                corte = texto.rfind(". ", inicio, fim)
            if corte > inicio + TAMANHO_TRECHO // 2:
                fim = corte + 1
        trecho = texto[inicio:fim].strip()
        if trecho:
            trechos.append(trecho)
        if fim >= tamanho:
            break
        inicio = max(fim - SOBREPOSICAO, inicio + 1)
    return trechos


def gerar_embeddings(cliente, modelo, trechos):
    """Gera embeddings em lotes; retorna lista de vetores na mesma ordem."""
    vetores = []
    for i in range(0, len(trechos), LOTE_EMBEDDING):
        lote = trechos[i:i + LOTE_EMBEDDING]
        resposta = cliente.embeddings.create(model=modelo, input=lote)
        vetores.extend(item.embedding for item in resposta.data)
        print(f"  embeddings {min(i + LOTE_EMBEDDING, len(trechos))}/{len(trechos)}")
    return vetores


def limpar_tabela(url, chave):
    resposta = requests.delete(
        f"{url}/rest/v1/documentos?id=gt.0",
        headers={"apikey": chave, "Authorization": f"Bearer {chave}",
                 "Prefer": "return=minimal"},
        timeout=60,
    )
    resposta.raise_for_status()


def inserir(url, chave, linhas):
    for i in range(0, len(linhas), LOTE_INSERCAO):
        lote = linhas[i:i + LOTE_INSERCAO]
        resposta = requests.post(
            f"{url}/rest/v1/documentos",
            headers={"apikey": chave, "Authorization": f"Bearer {chave}",
                     "Content-Type": "application/json", "Prefer": "return=minimal"},
            json=lote,
            timeout=120,
        )
        resposta.raise_for_status()
        print(f"  inseridos {min(i + LOTE_INSERCAO, len(linhas))}/{len(linhas)}")


def main():
    carregar_env()
    analisador = argparse.ArgumentParser(description="Ingestao do acervo no Supabase.")
    analisador.add_argument("--pasta", required=True, help="pasta com os .md/.txt do acervo")
    analisador.add_argument("--nao-limpar", action="store_true",
                            help="nao apaga o conteudo existente antes de inserir")
    args = analisador.parse_args()

    chave_openai = exigir("OPENAI_API_KEY")
    url_supabase = exigir("SUPABASE_URL").rstrip("/")
    chave_supabase = exigir("SUPABASE_SERVICE_KEY")
    modelo = os.environ.get("MODELO_EMBEDDING", MODELO_EMBEDDING_PADRAO)

    cliente = OpenAI(api_key=chave_openai)

    print(f"Lendo documentos de {args.pasta} ...")
    documentos = ler_documentos(args.pasta)

    trechos, metadados = [], []
    for texto, fonte, nivel, nome in documentos:
        partes = dividir_em_trechos(texto)
        for parte in partes:
            trechos.append(parte)
            metadados.append((fonte, nivel, nome))
        print(f"  {nome}: {len(partes)} trecho(s) [fonte: {fonte} | nivel: {nivel}]")

    print(f"\nTotal: {len(trechos)} trechos. Gerando embeddings ...")
    inicio = time.time()
    vetores = gerar_embeddings(cliente, modelo, trechos)

    linhas = [
        {"conteudo": trechos[i], "fonte": metadados[i][0],
         "nivel_acesso": metadados[i][1], "documento": metadados[i][2],
         "embedding": vetores[i]}
        for i in range(len(trechos))
    ]

    if not args.nao_limpar:
        print("Limpando tabela documentos ...")
        limpar_tabela(url_supabase, chave_supabase)

    print("Inserindo no Supabase ...")
    inserir(url_supabase, chave_supabase, linhas)

    print(f"\nConcluido: {len(linhas)} trechos em {time.time() - inicio:.1f}s.")


if __name__ == "__main__":
    main()
