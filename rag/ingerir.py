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
import re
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
PESOS_VALIDOS = {"base", "complementar"}

# Documentos-base: o que veio da construtora e da assembleia de instalacao.
# Todo o resto (fatos, comunicados, atendimento) entrou depois para corrigir ou
# completar esses documentos e ganha prioridade na busca do Coral Assist.
PREFIXOS_BASE = ("convencao", "regimento", "manual-", "cartilha", "legislacao-", "tabela-de-garantias")


def eh_complementar(nome_arquivo, peso):
    if peso:
        return peso == "complementar"
    return not nome_arquivo.lower().startswith(PREFIXOS_BASE)


def ler_documentos(pasta):
    """Retorna lista de (texto, fonte, nivel, documento, complementar) por arquivo .md/.txt.

    Lê no topo do arquivo as linhas opcionais "FONTE: ...", "NIVEL: ..." e "PESO: ...".
    Sem FONTE, o rótulo vem do nome. Sem NIVEL, assume 'publico'. Sem PESO,
    decide pelo nome (PREFIXOS_BASE).
    """
    if not os.path.isdir(pasta):
        sys.exit(f"Pasta nao encontrada: {pasta}")
    documentos = []
    for nome in sorted(os.listdir(pasta)):
        if not nome.lower().endswith((".md", ".txt")):
            continue
        # LEIA-ME e arquivos com "_" na frente sao notas internas, nao acervo:
        # sem isso iam parar no chat publico.
        if nome.startswith("_") or nome.upper().startswith("LEIA-ME"):
            continue
        caminho = os.path.join(pasta, nome)
        with open(caminho, encoding="utf-8") as arquivo:
            texto = arquivo.read().lstrip()
        fonte = rotulo_do_nome(nome)
        nivel = "publico"
        peso = None
        # consome ate tres linhas de cabecalho (FONTE:/NIVEL:/PESO:) em qualquer ordem
        for _ in range(3):
            partes = texto.split("\n", 1)
            cabecalho = partes[0].strip()
            chave = cabecalho.upper()
            if chave.startswith("FONTE:"):
                fonte = cabecalho.split(":", 1)[1].strip()
            elif chave.startswith("NIVEL:"):
                candidato = cabecalho.split(":", 1)[1].strip().lower()
                # Nivel com erro de digitacao nao pode cair no chat publico: para a ingestao.
                if candidato not in NIVEIS_VALIDOS:
                    sys.exit(f"{nome}: NIVEL '{candidato}' invalido. Use um de: {', '.join(sorted(NIVEIS_VALIDOS))}.")
                nivel = candidato
            elif chave.startswith("PESO:"):
                peso = cabecalho.split(":", 1)[1].strip().lower()
                if peso not in PESOS_VALIDOS:
                    sys.exit(f"{nome}: PESO '{peso}' invalido. Use base ou complementar.")
            else:
                break
            texto = partes[1] if len(partes) > 1 else ""
        documentos.append((texto.strip(), fonte, nivel, nome, eh_complementar(nome, peso)))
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


# Marcador de artigo no INÍCIO da linha (ex.: "Art. 1º", "Art.  103º", "Art. 10").
RE_ARTIGO = re.compile(r"^[ \t]*(Art\.\s*\d+\s*[ºo°]?)", re.M)
MIN_ARTIGOS = 3  # a partir daqui o documento é tratado como estruturado em artigos


def rotular_trechos(texto, fonte_base):
    """Retorna [(trecho, fonte)].

    Se o documento for estruturado em artigos (Regimento, Convenção), fatia por
    artigo e rotula a fonte com o número — ex.: "Regimento Interno · Art. 45" —
    para que a resposta possa citar o artigo. Documentos sem artigos usam a
    divisão por tamanho, mantendo a fonte base.
    """
    marcadores = list(RE_ARTIGO.finditer(texto))
    if len(marcadores) < MIN_ARTIGOS:
        return [(t, fonte_base) for t in dividir_em_trechos(texto)]

    saida = []
    # preâmbulo (capa/índice) antes do 1º artigo -> fonte base
    preambulo = texto[:marcadores[0].start()].strip()
    if len(preambulo) > 200:
        for parte in dividir_em_trechos(preambulo):
            saida.append((parte, fonte_base))

    for i, m in enumerate(marcadores):
        inicio = m.start()
        fim = marcadores[i + 1].start() if i + 1 < len(marcadores) else len(texto)
        bloco = texto[inicio:fim].strip()
        if not bloco:
            continue
        rotulo = re.sub(r"\s+", " ", m.group(1)).strip()  # "Art.  103º" -> "Art. 103º"
        fonte = f"{fonte_base} · {rotulo}"
        # artigo longo é subdividido mantendo a mesma fonte (não perde o artigo)
        for parte in dividir_em_trechos(bloco):
            saida.append((parte, fonte))
    return saida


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
    # Apaga só os trechos do CORPUS (contrato_id nulo). Os trechos de CONTRATOS
    # (nivel 'contrato', com contrato_id) sao preservados — eles sao geridos pelo
    # ingerir_contratos.py / indexacao automatica do painel.
    resposta = requests.delete(
        f"{url}/rest/v1/documentos?contrato_id=is.null",
        headers={"apikey": chave, "Authorization": f"Bearer {chave}",
                 "Prefer": "return=minimal"},
        timeout=60,
    )
    resposta.raise_for_status()


def postar_lote(url, chave, lote):
    return requests.post(
        f"{url}/rest/v1/documentos",
        headers={"apikey": chave, "Authorization": f"Bearer {chave}",
                 "Content-Type": "application/json", "Prefer": "return=minimal"},
        json=lote,
        timeout=120,
    )


def inserir(url, chave, linhas):
    for i in range(0, len(linhas), LOTE_INSERCAO):
        lote = linhas[i:i + LOTE_INSERCAO]
        resposta = postar_lote(url, chave, lote)
        # Banco sem db/rag-peso-complementar.sql: grava sem a coluna; a migration
        # marca esses trechos como complementares pelo nome quando rodar.
        if resposta.status_code == 400 and "complementar" in resposta.text:
            print("  aviso: o banco ainda nao tem a coluna 'complementar' "
                  "(rode db/rag-peso-complementar.sql); gravando sem ela.")
            for linha in linhas:
                linha.pop("complementar", None)
            resposta = postar_lote(url, chave, lote)
        if not resposta.ok:
            sys.exit(f"Supabase recusou o insert ({resposta.status_code}): {resposta.text[:300]}")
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
    for texto, fonte, nivel, nome, complementar in documentos:
        pares = rotular_trechos(texto, fonte)
        for parte, fonte_especifica in pares:
            trechos.append(parte)
            metadados.append((fonte_especifica, nivel, nome, complementar))
        com_artigo = sum(1 for _, f in pares if " · Art. " in f)
        extra = f" ({com_artigo} com artigo)" if com_artigo else ""
        peso = "complementar" if complementar else "base"
        print(f"  {nome}: {len(pares)} trecho(s){extra} [fonte base: {fonte} | nivel: {nivel} | {peso}]")

    print(f"\nTotal: {len(trechos)} trechos. Gerando embeddings ...")
    inicio = time.time()
    vetores = gerar_embeddings(cliente, modelo, trechos)

    linhas = [
        {"conteudo": trechos[i], "fonte": metadados[i][0],
         "nivel_acesso": metadados[i][1], "documento": metadados[i][2],
         "complementar": metadados[i][3], "embedding": vetores[i]}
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
