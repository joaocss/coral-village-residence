#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Coral Village - ingestao EM MASSA de uma PASTA na Base de Conhecimento (IA).

Espelha, em Python, a mesma logica incremental do Worker (/api/ia/ingerir):
idempotencia por hash do arquivo (P1), reuso de embedding por hash de trecho
(P2) e publicacao atomica de versao (P3, funcao ia_publicar_versao). Serve para
carregar uma pasta inteira de uma vez, sem clicar arquivo por arquivo no painel.

Le PDF, DOCX, TXT, MD, CSV e XLSX. Cada arquivo vira um documento (titulo =
nome do arquivo, ou --titulo quando for 1 so). Reprocessar a pasta nao gasta
API para o que nao mudou.

Uso:
    python ingerir_base_ia.py --pasta "C:/.../incremental"
    python ingerir_base_ia.py --pasta ./corpus --categoria manuais
    python ingerir_base_ia.py --arquivo doc.pdf --titulo "Regimento 2024"

Variaveis (ambiente ou rag/.env): OPENAI_API_KEY, SUPABASE_URL,
SUPABASE_SERVICE_KEY. Opcional: MODELO_EMBEDDING.
"""
import argparse
import hashlib
import os
import re
import sys
import unicodedata

import requests

try:
    from openai import OpenAI
except ImportError:
    sys.exit("Falta a lib openai. Rode: pip install -r requirements.txt")

from ingerir import (
    carregar_env, exigir, dividir_em_trechos, gerar_embeddings,
    rotulo_do_nome, MODELO_EMBEDDING_PADRAO,
)

EXTENSOES = (".pdf", ".docx", ".txt", ".md", ".markdown", ".csv", ".xlsx")


# ---------- helpers de acesso ao Supabase (service key = ignora RLS) ----------
def cab(chave, extra=None):
    h = {"apikey": chave, "Authorization": f"Bearer {chave}", "Content-Type": "application/json"}
    if extra:
        h.update(extra)
    return h


def sb_get(url, chave, caminho):
    r = requests.get(f"{url}/rest/v1/{caminho}", headers=cab(chave), timeout=60)
    r.raise_for_status()
    return r.json()


def sb_post(url, chave, caminho, corpo, minimal=False):
    prefer = "return=minimal" if minimal else "return=representation"
    r = requests.post(f"{url}/rest/v1/{caminho}", headers=cab(chave, {"Prefer": prefer}),
                      json=corpo, timeout=120)
    r.raise_for_status()
    return None if minimal else r.json()


def sb_patch(url, chave, caminho, corpo):
    r = requests.patch(f"{url}/rest/v1/{caminho}", headers=cab(chave, {"Prefer": "return=minimal"}),
                       json=corpo, timeout=60)
    r.raise_for_status()


def sb_rpc(url, chave, nome, args):
    r = requests.post(f"{url}/rest/v1/rpc/{nome}", headers=cab(chave), json=args, timeout=60)
    r.raise_for_status()


# ---------- extracao de texto por tipo ----------
def extrair_texto(caminho):
    ext = os.path.splitext(caminho)[1].lower()
    if ext == ".pdf":
        from pypdf import PdfReader
        leitor = PdfReader(caminho)
        return "\n\n".join((p.extract_text() or "") for p in leitor.pages).strip()
    if ext == ".docx":
        import docx
        d = docx.Document(caminho)
        partes = [p.text for p in d.paragraphs if p.text.strip()]
        for tabela in d.tables:
            for linha in tabela.rows:
                cels = [c.text.strip() for c in linha.cells if c.text.strip()]
                if cels:
                    partes.append(" | ".join(cels))
        return "\n".join(partes).strip()
    if ext == ".xlsx":
        import openpyxl
        wb = openpyxl.load_workbook(caminho, read_only=True, data_only=True)
        partes = []
        for aba in wb.worksheets:
            partes.append(f"[Planilha: {aba.title}]")
            for linha in aba.iter_rows(values_only=True):
                vals = [str(v) for v in linha if v is not None]
                if vals:
                    partes.append(" | ".join(vals))
        return "\n".join(partes).strip()
    # txt, md, csv e afins
    with open(caminho, encoding="utf-8", errors="ignore") as f:
        return f.read().strip()


def normalizar(t):
    """Igual ao normalizarTexto() do Worker: NFC + colapso de espacos. Hash estavel (P2)."""
    return re.sub(r"\s+", " ", unicodedata.normalize("NFC", t or "")).strip()


def hash_hex(texto):
    return hashlib.sha256(texto.encode("utf-8")).hexdigest()


# ---------- ingestao incremental de um documento ----------
def ingerir_arquivo(cliente, modelo, url, chave, caminho, titulo, categoria, nivel):
    with open(caminho, "rb") as f:
        hash_arquivo = hashlib.sha256(f.read()).hexdigest()

    # acha ou cria o documento (por titulo, case-insensitive)
    achados = sb_get(url, chave,
                     f"ia_documentos?select=id,id_versao_ativa,nivel_acesso&excluido_em=is.null&titulo=ilike.{requests.utils.quote(titulo)}")
    doc = achados[0] if achados else sb_post(url, chave, "ia_documentos",
                                             {"titulo": titulo, "categoria": categoria, "nivel_acesso": nivel})[0]
    doc_id = doc["id"]
    if doc.get("nivel_acesso") != nivel:
        sb_patch(url, chave, f"ia_documentos?id=eq.{doc_id}", {"nivel_acesso": nivel})

    # P1 - idempotencia: versao ATIVA com mesmo hash de arquivo => nada a fazer
    iguais = sb_get(url, chave,
                    f"ia_versoes?select=id,status,qtd_trechos&documento_id=eq.{doc_id}&hash_arquivo=eq.{hash_arquivo}")
    if any(v["status"] == "ativo" for v in iguais):
        print(f"  = duplicado (identico ao ativo) — nada reprocessado.")
        return

    texto = extrair_texto(caminho)
    trechos = dividir_em_trechos(texto)
    if not trechos:
        print("  ! sem texto extraivel (escaneado?). Pulei.")
        return

    preparados = [{"indice": i, "conteudo": t, "hash": hash_hex(normalizar(t))}
                  for i, t in enumerate(trechos)]

    # P2 - reaproveita embeddings ja vetorizados deste documento (por hash de trecho)
    hashes = list({p["hash"] for p in preparados})
    cache = {}
    for i in range(0, len(hashes), 60):
        lote = hashes[i:i + 60]
        lista = "in.(" + ",".join(f'"{h}"' for h in lote) + ")"
        existentes = sb_get(url, chave,
                            f"ia_trechos?select=hash_conteudo,embedding&documento_id=eq.{doc_id}&hash_conteudo={lista}")
        for r in existentes:
            emb = r["embedding"]
            cache.setdefault(r["hash_conteudo"], emb if isinstance(emb, list) else __import__("json").loads(emb))

    pendentes = [p for p in preparados if p["hash"] not in cache]
    if pendentes:
        vetores = gerar_embeddings(cliente, modelo, [p["conteudo"] for p in pendentes])
        for p, v in zip(pendentes, vetores):
            cache[p["hash"]] = v
    reaproveitados = len(preparados) - len(pendentes)

    # cria a nova versao (numero = maior + 1)
    vs = sb_get(url, chave, f"ia_versoes?select=numero&documento_id=eq.{doc_id}&order=numero.desc&limit=1")
    numero = (vs[0]["numero"] if vs else 0) + 1
    versao = sb_post(url, chave, "ia_versoes",
                     {"documento_id": doc_id, "numero": numero, "nome_arquivo": os.path.basename(caminho),
                      "hash_arquivo": hash_arquivo, "status": "pendente"})[0]
    versao_id = versao["id"]

    linhas = [{"documento_id": doc_id, "versao_id": versao_id, "indice": p["indice"],
               "conteudo": p["conteudo"], "hash_conteudo": p["hash"], "fonte": titulo,
               "embedding": cache[p["hash"]]} for p in preparados]
    sb_post(url, chave, "ia_trechos", linhas, minimal=True)

    # P3 - publicacao atomica
    sb_rpc(url, chave, "ia_publicar_versao", {"p_versao_id": versao_id})
    sb_patch(url, chave, f"ia_versoes?id=eq.{versao_id}",
             {"qtd_trechos": len(linhas), "reaproveitados": reaproveitados})
    extra = f" ({reaproveitados} reaproveitado(s))" if reaproveitados else ""
    print(f"  + ativo v{numero} — {len(linhas)} trecho(s){extra}.")


def listar_arquivos(args):
    if args.arquivo:
        return [args.arquivo]
    if not os.path.isdir(args.pasta):
        sys.exit(f"Pasta nao encontrada: {args.pasta}")
    saida = []
    for nome in sorted(os.listdir(args.pasta)):
        if nome.lower().endswith(EXTENSOES) and not nome.startswith("~"):
            saida.append(os.path.join(args.pasta, nome))
    if not saida:
        sys.exit(f"Nenhum arquivo suportado ({', '.join(EXTENSOES)}) em {args.pasta}.")
    return saida


def main():
    carregar_env()
    ap = argparse.ArgumentParser(description="Ingestao em massa de uma pasta na Base de Conhecimento (IA).")
    g = ap.add_mutually_exclusive_group(required=True)
    g.add_argument("--pasta", help="pasta com os arquivos")
    g.add_argument("--arquivo", help="um unico arquivo")
    ap.add_argument("--categoria", default="geral", help="categoria dos documentos (padrao: geral)")
    ap.add_argument("--titulo", help="titulo (so vale com --arquivo; padrao: nome do arquivo)")
    ap.add_argument("--nivel", default="gestao", choices=["gestao", "morador", "publico"],
                    help="quem recebe os trechos no Coral Assist (padrao: gestao)")
    args = ap.parse_args()

    url = exigir("SUPABASE_URL").rstrip("/")
    chave = exigir("SUPABASE_SERVICE_KEY")
    modelo = os.environ.get("MODELO_EMBEDDING", MODELO_EMBEDDING_PADRAO)
    cliente = OpenAI(api_key=exigir("OPENAI_API_KEY"))

    arquivos = listar_arquivos(args)
    print(f"{len(arquivos)} arquivo(s) para ingerir na Base de Conhecimento (categoria: {args.categoria}).")
    ok = 0
    for caminho in arquivos:
        nome = os.path.basename(caminho)
        titulo = (args.titulo if (args.arquivo and args.titulo) else rotulo_do_nome(nome))
        print(f"\n{nome} -> \"{titulo}\"")
        try:
            ingerir_arquivo(cliente, modelo, url, chave, caminho, titulo, args.categoria, args.nivel)
            ok += 1
        except Exception as erro:
            print(f"  ! falha: {erro}")
    print(f"\nConcluido: {ok}/{len(arquivos)} arquivo(s) processado(s).")


if __name__ == "__main__":
    main()
