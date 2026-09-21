#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Lista e remove trechos indexados do acervo do Coral Assist (tabela `documentos`).

Serve ao caso em que um documento oficial FOI ALTERADO (assembleia, aditamento do
Regimento) e a versao antiga continua indexada: o assistente responde pelo texto
velho e ainda cita o artigo, o que faz a resposta errada parecer confiavel.

Fluxo tipico:

    python rag/remover_documento.py --listar
    python rag/remover_documento.py --documento regimento-interno-2025-11-25.md
    python rag/ingerir.py --pasta rag/corpus --nao-limpar

Le SUPABASE_URL e SUPABASE_SERVICE_KEY de rag/.env (a service key ignora a RLS).
Nao toca em trechos de CONTRATOS (contrato_id preenchido), geridos a parte.
"""
import argparse
import os
import sys
from collections import Counter

import requests


def carregar_env():
    raiz = os.path.dirname(os.path.abspath(__file__))
    caminho = os.path.join(raiz, ".env")
    if not os.path.exists(caminho):
        return
    for linha in open(caminho, encoding="utf-8"):
        linha = linha.strip()
        if linha and not linha.startswith("#") and "=" in linha:
            chave, valor = linha.split("=", 1)
            valor = valor.strip().strip('"').strip("'")
            if not valor.startswith("<"):
                os.environ.setdefault(chave.strip(), valor)


def conexao():
    carregar_env()
    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    chave = os.environ.get("SUPABASE_SERVICE_KEY")
    if not url or not chave:
        sys.exit("Defina SUPABASE_URL e SUPABASE_SERVICE_KEY (rag/.env).")
    return url, {"apikey": chave, "Authorization": f"Bearer {chave}"}


def listar(url, cabecalho):
    """Mostra quantos trechos cada documento do corpus tem hoje no banco."""
    resposta = requests.get(
        f"{url}/rest/v1/documentos?select=documento,nivel_acesso&contrato_id=is.null",
        headers=cabecalho, timeout=60,
    )
    resposta.raise_for_status()
    linhas = resposta.json()
    if not linhas:
        print("Nenhum trecho de corpus indexado.")
        return
    contagem = Counter((l.get("documento") or "(sem nome)", l.get("nivel_acesso"))
                       for l in linhas)
    print(f"{len(linhas)} trecho(s) em {len(contagem)} documento(s):\n")
    largura = max(len(nome) for nome, _ in contagem)
    for (nome, nivel), qtd in sorted(contagem.items()):
        print(f"  {nome.ljust(largura)}  {str(qtd).rjust(4)} trecho(s)  [{nivel}]")


def remover(url, cabecalho, documento, confirmar):
    filtro = f"documento=eq.{requests.utils.quote(documento)}&contrato_id=is.null"
    atuais = requests.get(f"{url}/rest/v1/documentos?select=id&{filtro}",
                          headers=cabecalho, timeout=60)
    atuais.raise_for_status()
    qtd = len(atuais.json())
    if not qtd:
        sys.exit(f"Nenhum trecho com documento = '{documento}'. Rode --listar para ver os nomes.")
    if not confirmar:
        resposta = input(f"Apagar {qtd} trecho(s) de '{documento}'? [s/N] ").strip().lower()
        if resposta != "s":
            sys.exit("Cancelado.")
    apagar = requests.delete(f"{url}/rest/v1/documentos?{filtro}",
                             headers={**cabecalho, "Prefer": "return=minimal"}, timeout=120)
    apagar.raise_for_status()
    print(f"Removido(s) {qtd} trecho(s) de '{documento}'.")
    print("Agora ingira a versao nova: python rag/ingerir.py --pasta rag/corpus --nao-limpar")


def main():
    analisador = argparse.ArgumentParser(description=__doc__,
                                         formatter_class=argparse.RawDescriptionHelpFormatter)
    analisador.add_argument("--listar", action="store_true",
                            help="lista os documentos indexados e quantos trechos cada um tem")
    analisador.add_argument("--documento",
                            help="nome do arquivo de origem cujos trechos serao apagados")
    analisador.add_argument("--sim", action="store_true", help="nao pergunta antes de apagar")
    args = analisador.parse_args()

    url, cabecalho = conexao()
    if args.listar:
        listar(url, cabecalho)
    elif args.documento:
        remover(url, cabecalho, args.documento, args.sim)
    else:
        analisador.print_help()


if __name__ == "__main__":
    main()
