#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Coral Village - ingestao dos CONTRATOS no banco de vetores (nivel 'contrato').

Le os contratos cadastrados no painel (tabela `contratos`, com PDF no bucket
privado 'contratos'), extrai o texto do PDF, gera embeddings e grava na tabela
`documentos` com nivel_acesso='contrato' e contrato_id preenchido. Esses trechos
so sao consultados pelo endpoint gated /api/contratos/chat (sindico/gestao) -
NUNCA pelo Coral Assist publico.

OBS: no uso normal a indexacao acontece AUTOMATICA ao salvar o contrato no
painel (o navegador extrai o texto do PDF e o Worker gera os embeddings). Este
script e um utilitario de REPROCESSAMENTO EM MASSA / PDFs escaneados ou para
reindexar tudo de uma vez.

Uso:
    python ingerir_contratos.py                 # todos os contratos com PDF
    python ingerir_contratos.py --contrato-id 5 # so o contrato 5

Variaveis (ambiente ou rag/.env): OPENAI_API_KEY, SUPABASE_URL,
SUPABASE_SERVICE_KEY. Opcional: MODELO_EMBEDDING.
Requer pypdf (pip install -r requirements.txt).
"""
import argparse
import io
import os
import sys

import requests

try:
    from openai import OpenAI
except ImportError:
    sys.exit("Falta a lib openai. Rode: pip install -r requirements.txt")
try:
    from pypdf import PdfReader
except ImportError:
    sys.exit("Falta a lib pypdf. Rode: pip install -r requirements.txt")

# Reutiliza utilidades do ingeridor principal (mesmo diretorio).
from ingerir import (
    carregar_env, exigir, dividir_em_trechos, gerar_embeddings,
    MODELO_EMBEDDING_PADRAO, LOTE_INSERCAO,
)

BUCKET = "contratos"


def cabecalho(chave):
    return {"apikey": chave, "Authorization": f"Bearer {chave}"}


def listar_contratos(url, chave, contrato_id=None):
    filtro = f"&id=eq.{contrato_id}" if contrato_id else "&caminho=not.is.null"
    r = requests.get(
        f"{url}/rest/v1/contratos?select=id,titulo,caminho&order=id{filtro}",
        headers=cabecalho(chave), timeout=60,
    )
    r.raise_for_status()
    return [c for c in r.json() if c.get("caminho")]


def baixar_pdf(url, chave, caminho):
    r = requests.get(
        f"{url}/storage/v1/object/{BUCKET}/{caminho}",
        headers=cabecalho(chave), timeout=120,
    )
    r.raise_for_status()
    return r.content


def extrair_texto(conteudo_pdf):
    leitor = PdfReader(io.BytesIO(conteudo_pdf))
    partes = []
    for pagina in leitor.pages:
        try:
            partes.append(pagina.extract_text() or "")
        except Exception:
            partes.append("")
    return "\n\n".join(partes).strip()


def apagar_trechos(url, chave, contrato_id):
    r = requests.delete(
        f"{url}/rest/v1/documentos?contrato_id=eq.{contrato_id}",
        headers={**cabecalho(chave), "Prefer": "return=minimal"}, timeout=60,
    )
    r.raise_for_status()


def inserir(url, chave, linhas):
    for i in range(0, len(linhas), LOTE_INSERCAO):
        lote = linhas[i:i + LOTE_INSERCAO]
        r = requests.post(
            f"{url}/rest/v1/documentos",
            headers={**cabecalho(chave), "Content-Type": "application/json",
                     "Prefer": "return=minimal"},
            json=lote, timeout=120,
        )
        r.raise_for_status()


def main():
    carregar_env()
    ap = argparse.ArgumentParser(description="Ingestao dos contratos (nivel 'contrato').")
    ap.add_argument("--contrato-id", type=int, help="ingerir apenas este contrato")
    args = ap.parse_args()

    chave_openai = exigir("OPENAI_API_KEY")
    url = exigir("SUPABASE_URL").rstrip("/")
    chave = exigir("SUPABASE_SERVICE_KEY")
    modelo = os.environ.get("MODELO_EMBEDDING", MODELO_EMBEDDING_PADRAO)
    cliente = OpenAI(api_key=chave_openai)

    contratos = listar_contratos(url, chave, args.contrato_id)
    if not contratos:
        sys.exit("Nenhum contrato com PDF encontrado. Anexe o PDF no painel primeiro.")

    total_ok = 0
    for c in contratos:
        cid, titulo, caminho = c["id"], c["titulo"], c["caminho"]
        print(f"\nContrato {cid} — {titulo}")
        try:
            texto = extrair_texto(baixar_pdf(url, chave, caminho))
        except Exception as erro:
            print(f"  ! falha ao baixar/ler o PDF: {erro}")
            continue
        if len(texto) < 40:
            print("  ! PDF sem texto extraivel (provavelmente digitalizado/escaneado). "
                  "Precisa de OCR — pulei.")
            continue
        trechos = dividir_em_trechos(texto)
        if not trechos:
            print("  ! nenhum trecho gerado — pulei.")
            continue
        print(f"  {len(trechos)} trecho(s); gerando embeddings ...")
        vetores = gerar_embeddings(cliente, modelo, trechos)
        linhas = [
            {"conteudo": trechos[i], "fonte": titulo, "documento": caminho,
             "nivel_acesso": "contrato", "contrato_id": cid, "embedding": vetores[i]}
            for i in range(len(trechos))
        ]
        apagar_trechos(url, chave, cid)   # reingestao limpa
        inserir(url, chave, linhas)
        total_ok += 1
        print(f"  OK — {len(linhas)} trechos gravados (nivel 'contrato').")

    print(f"\nConcluido: {total_ok}/{len(contratos)} contrato(s) ingerido(s).")


if __name__ == "__main__":
    main()
