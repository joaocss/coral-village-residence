#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""Aplica arquivos .sql no Postgres do Supabase.

Uso:
    python aplicar.py cadastro.sql seed-unidades.sql politicas.sql ...

Lê DATABASE_URL de db/.env (connection string do Supabase). Rode os arquivos
em ordem. Idempotente na medida em que os próprios .sql usam IF NOT EXISTS etc.
"""
import os
import sys

try:
    import psycopg
except ImportError:
    sys.exit('Falta psycopg. Rode: pip install "psycopg[binary]"')


def carregar_env():
    caminho = os.path.join(os.path.dirname(os.path.abspath(__file__)), ".env")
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
    url = os.environ.get("DATABASE_URL")
    if not url or "<" in url:
        sys.exit("Defina DATABASE_URL em db/.env (Supabase > Project Settings > Database > Connection string).")
    arquivos = sys.argv[1:]
    if not arquivos:
        sys.exit("Uso: python aplicar.py <arquivo.sql> [<arquivo.sql> ...]")
    with psycopg.connect(url, autocommit=True) as con:
        for arq in arquivos:
            with open(arq, encoding="utf-8") as f:
                sql = f.read()
            print(f"Aplicando {arq} ...")
            with con.cursor() as cur:
                cur.execute(sql)
            print(f"  ok  {arq}")
    print("Concluído.")


if __name__ == "__main__":
    main()
