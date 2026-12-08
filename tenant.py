# -*- coding: utf-8 -*-
"""
Configuração do TENANT (condomínio) — lado Python (geração do site estático).

Espelha o assets/config.js (lado navegador). Para clonar o portal para outro
condomínio, edite ESTE arquivo + o config.js + a marca (estilo.css/logos) + o
corpus da IA. Modelo Silo: cada condomínio tem o seu próprio projeto Supabase.
"""

# --- Identidade e contatos (usados no cabeçalho/rodapé de todas as páginas) ---
TENANT = {
    "nome": "Coral Village Residence",
    "marca1": "Coral Village",           # primeira parte do logotipo textual
    "marca2": "Residence",               # segunda parte
    "dominio": "coralvillage.com.br",
    "endereco_html": (
        "Alameda Barra Village, 163 — Costa Paradiso<br>"
        "Barra dos Coqueiros/SE · CEP 49141-058<br>"
        "CNPJ 63.656.388/0001-01"
    ),
    "telnum": "5579991058273",           # portaria (WhatsApp + telefone do rodapé)
    "whatsapp_admin": "5579981494415",   # administração
    "email": "condominiocoralvillage@gmail.com",
    "ano": "2026",
    "periodo_gestao": "2025–2027",
    "sindico": "Tarcísio Malta",
    "subsindico": "João Cosme Sena Sá",
    # --- LGPD ---
    # Encarregado pelo Tratamento de Dados (DPO, art. 41 da LGPD). Por padrão fica
    # com o síndico (representante legal); a governança pode designar outra pessoa
    # ou a administradora. O canal de privacidade encaminha os pedidos do titular.
    "encarregado": "Tarcísio Rosa Malta (Síndico)",
    "email_privacidade": "condominiocoralvillage@gmail.com",
    "politica_versao": "1.1",
    "politica_data": "dezembro de 2026",
    "termos_versao": "1.0",
    "termos_data": "dezembro de 2026",
}

# --- Pessoas da gestão (renderizadas na página de Governança) ---
# (arquivo_da_foto, nome, cargo, descrição, destaque_coral)
GESTAO = [
    ("sindico", "Tarcísio Rosa Malta", "Síndico", "Representação legal do condomínio, execução do orçamento e cumprimento da convenção.", True),
    ("joao", "João Cosme Sena Sá", "Subsíndico", "Apoio à sindicância, gestão de contratos, tecnologia e comunicação com os moradores.", False),
]

# (arquivo_ou___sem__, nome, iniciais)
CONSELHO_FISCAL = [
    ("marilda", "Marilda da Silva Marques", "MM"),
    ("jessica", "Jéssica Santos", "JS"),
    ("eriberto", "Eriberto Tavares Neto", "ET"),
]

CONSELHO_CONSULTIVO = [
    ("mayra", "Mayra Caroline de Araújo", "MA"),
    ("ana", "Ana Carolina Menezes Moura", "AM"),
    ("david", "David Anderson de Barros Rodrigues", "DR"),
]

# Suplentes eleitos na Assembleia Geral Extraordinária de 27/05/2026.
SUPLENTES_FISCAL = [
    ("__sem__", "Rebeca Nunes de Jesus", "RN"),
    ("__sem__", "Jailsson dos Santos", "JD"),
]
