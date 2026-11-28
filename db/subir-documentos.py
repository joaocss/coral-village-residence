#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Sobe os documentos de documentos/ para o bucket privado 'documentos-portal'
e cria as linhas em documentos_portal. Idempotente (upsert por caminho).

Rode DEPOIS de aplicar db/documentos-portal.sql no Supabase.
Lê SUPABASE_URL e SUPABASE_SERVICE_KEY de rag/.env (a service key ignora a RLS).

Uso:
    python subir-documentos.py
"""
import os
import sys
import mimetypes

import requests

BUCKET = "documentos-portal"

# arquivo relativo a documentos/  ->  (titulo, categoria, alcance)
#
# alcance: 'todos'   = todo morador logado ve (e baixa) o documento
#          'sindico' = so a gestao (administradora/supervisor/sindico/subsindico)
#
# O alcance vale para a LINHA e, desde db/seguranca-acesso.sql, tambem para o
# ARQUIVO no bucket. Antes dessa migracao o bucket inteiro era legivel por
# qualquer autenticado: nao suba documento de alcance 'sindico' sem ela aplicada.
MAPA = {
    "manual-do-proprietario.pdf": ("Manual do proprietário", "manual", "todos"),
    "anexo-i-garantias.pdf": ("Anexo I — Garantias", "garantia", "todos"),
    "anexo-ii-manutencao-preventiva.pdf": ("Anexo II — Manutenção preventiva", "garantia", "todos"),
    "planta-arquitetura-blocos-a-c.pdf": ("Planta de arquitetura — Bali & Maldivas (Blocos A/C)", "planta", "todos"),
    "planta-arquitetura-bloco-b.pdf": ("Planta de arquitetura — Capri (Bloco B)", "planta", "todos"),
    "plantas/plantas-cadastro-blocos-ac-terreo.zip": ("Plantas de cadastro — Bali & Maldivas · térreo", "planta", "todos"),
    "plantas/plantas-cadastro-blocos-ac-tipo.zip": ("Plantas de cadastro — Bali & Maldivas · tipo", "planta", "todos"),
    "plantas/plantas-cadastro-bloco-b-terreo.zip": ("Plantas de cadastro — Capri · térreo", "planta", "todos"),
    "plantas/plantas-cadastro-bloco-b-tipo.zip": ("Plantas de cadastro — Capri · tipo", "planta", "todos"),
    "requisitos-reforma.pdf": ("Requisitos para autorização de reforma", "comunicado", "todos"),
    "comunicado-ar-condicionado.pdf": ("Comunicado — Ar-condicionado", "comunicado", "todos"),
    "informativo-cortina-de-vidro.pdf": ("Informativo — Cortina de vidro", "comunicado", "todos"),

    # --- Manutencao / engenharia (gestao) -------------------------------------
    # Ordens de servico da manutencao preventiva dos elevadores (OTIS) e o
    # relatorio de vistoria predial. Ficam em 'sindico': sao registros
    # operacionais e trazem dados pessoais do tecnico e do preposto (LGPD).
    "manutencao/os-otis-elevador-tp099-2026-09.pdf":
        ("OS OTIS — Elevador TP099 · preventiva 09/2026", "outro", "sindico"),
    "manutencao/os-otis-elevador-tp100-2026-09.pdf":
        ("OS OTIS — Elevador TP100 · preventiva 09/2026", "outro", "sindico"),
    "manutencao/os-otis-elevador-tn547-2026-09.pdf":
        ("OS OTIS — Elevador TN547 · preventiva 09/2026", "outro", "sindico"),
    "manutencao/relatorio-vistoria-souzacruz-agosto-2026.pdf":
        ("Relatório de vistoria predial — Souzacruz Engenharia · 08/2026", "garantia", "sindico"),

    # --- Financeiro (gestao) --------------------------------------------------
    "financeiro/boleto-segel-manutencao-predial-2026-09-21.pdf":
        ("Boleto — Segel Multi Soluções · manutenção predial · venc. 21/09/2026", "outro", "sindico"),

    # --- Recebidos em 28/11/2026 (ver docs/ORGANIZACAO-DOCUMENTOS.md) ----------
    # Atas e editais: todo condomino tem direito de ver.
    "atas/ata-age-2025-11-25-registrada.pdf":
        ("Ata da AGE de 25/11/2025 · registrada em cartório", "ata", "todos"),
    "atas/edital-age-2026-05-27.pdf":
        ("Edital de convocação · AGE de 27/05/2026", "comunicado", "todos"),
    "atas/ata-age-2026-05-27-registrada.pdf":
        ("Ata da AGE de 27/05/2026 · registrada em cartório", "ata", "todos"),
    "atas/edital-age-2026-11-25.pdf":
        ("Edital de convocação · AGE de 25/11/2026", "comunicado", "todos"),
    # Comunicados aos moradores.
    "comunicados/comunicado-criancas-areas-comuns-2026-08.pdf":
        ("Comunicado · Crianças nas áreas comuns · 08/2026", "comunicado", "todos"),
    "comunicados/comunicado-06-2026-troca-terceirizada.pdf":
        ("Comunicado 06/2026 · Troca da empresa terceirizada", "comunicado", "todos"),
    "comunicados/comunicado-mudancas-gruvi-2025-12.pdf":
        ("Comunicado · Agendamento de mudanças pelo GRUVI", "comunicado", "todos"),
    "comunicados/comunicado-dsc-boletos-2025-12.pdf":
        ("Comunicado · Boletos pela DSC (garantidora)", "comunicado", "todos"),
    # Manutencao: registros operacionais com dados de tecnicos e prepostos.
    "manutencao/os-otis-elevador-tp100-2026-07.pdf":
        ("OS OTIS · Elevador TP100 · preventiva 07/2026", "outro", "sindico"),
    "manutencao/relatorio-segel-tarefa-77070618-2026-07-17.pdf":
        ("Relatório Segel · bombas e lâmpadas · 17/07/2026", "outro", "sindico"),
    "manutencao/certificado-limpeza-caixas-dagua-2026-11-09.pdf":
        ("Certificado · Limpeza das caixas-d'água · 09/11/2026 (garantia de 6 meses)", "garantia", "sindico"),
    "manutencao/certificado-destak-fossa-caixa-gordura.pdf":
        ("Certificado · Coleta de fossa e caixa de gordura · Destak", "garantia", "sindico"),
}


def carregar_env():
    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    caminho = os.path.join(raiz, "rag", ".env")
    if not os.path.exists(caminho):
        return
    for linha in open(caminho, encoding="utf-8"):
        linha = linha.strip()
        if linha and not linha.startswith("#") and "=" in linha:
            chave, valor = linha.split("=", 1)
            valor = valor.strip().strip('"').strip("'")
            if not valor.startswith("<"):
                os.environ.setdefault(chave.strip(), valor)


def main():
    carregar_env()
    url = os.environ.get("SUPABASE_URL", "").rstrip("/")
    chave = os.environ.get("SUPABASE_SERVICE_KEY")
    if not url or not chave:
        sys.exit("Defina SUPABASE_URL e SUPABASE_SERVICE_KEY (rag/.env).")

    raiz = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    base_docs = os.path.join(raiz, "documentos")
    hdr = {"apikey": chave, "Authorization": f"Bearer {chave}"}

    enviados = 0
    for rel, (titulo, categoria, alcance) in MAPA.items():
        origem = os.path.join(base_docs, rel.replace("/", os.sep))
        if not os.path.exists(origem):
            print(f"  [pulado] nao encontrado: {rel}")
            continue
        tipo = mimetypes.guess_type(origem)[0] or "application/octet-stream"
        with open(origem, "rb") as f:
            dados = f.read()
        # 1) upload no bucket (upsert)
        up = requests.post(
            f"{url}/storage/v1/object/{BUCKET}/{rel}",
            headers={**hdr, "Content-Type": tipo, "x-upsert": "true"},
            data=dados, timeout=120,
        )
        if not up.ok:
            print(f"  [erro upload] {rel}: {up.status_code} {up.text[:120]}")
            continue
        # 2) linha em documentos_portal (evita duplicar pelo caminho)
        existe = requests.get(
            f"{url}/rest/v1/documentos_portal?select=id&caminho=eq.{rel}",
            headers=hdr, timeout=30,
        ).json()
        if not existe:
            ins = requests.post(
                f"{url}/rest/v1/documentos_portal",
                headers={**hdr, "Content-Type": "application/json", "Prefer": "return=minimal"},
                json={"titulo": titulo, "categoria": categoria, "caminho": rel,
                      "alcance": alcance}, timeout=30,
            )
            if not ins.ok:
                print(f"  [erro linha] {rel}: {ins.status_code} {ins.text[:120]}")
                continue
        enviados += 1
        print(f"  ok  {rel}  ({categoria} · {alcance})")

    print(f"\nConcluido: {enviados}/{len(MAPA)} documento(s) no bucket '{BUCKET}'.")


if __name__ == "__main__":
    main()
