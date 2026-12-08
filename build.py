#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
Gerador do site do Coral Village Residence.
Monta as paginas estaticas a partir de um cabecalho e rodape compartilhados.
Uso: python3 build.py
"""
import os
import re

from tenant import TENANT

RAIZ = os.path.dirname(os.path.abspath(__file__))

# Substitui os tokens do tenant (identidade/contatos) no HTML final. Assim,
# clonar o portal = editar tenant.py, sem caçar strings no cabeçalho/rodapé.
_TOKENS_TENANT = {
    "__DOMINIO__": TENANT["dominio"],
    "__MARCA1__": TENANT["marca1"],
    "__MARCA2__": TENANT["marca2"],
    "__NOME__": TENANT["nome"],
    "__ENDERECO__": TENANT["endereco_html"],
    "__TELNUM__": TENANT["telnum"],
    "__EMAILADDR__": TENANT["email"],
    "__ANO__": TENANT["ano"],
    "__PERIODO__": TENANT["periodo_gestao"],
    "__SINDICO__": TENANT["sindico"],
    "__SUBSINDICO__": TENANT["subsindico"],
}


def aplicar_tenant(html):
    for token, valor in _TOKENS_TENANT.items():
        html = html.replace(token, valor)
    return html

# Access key (publica) do Web3Forms para o formulario de contato.
# Vazio = formulario segue em modo demonstrativo.
CHAVE_FORMULARIO = "d65a5cce-db80-40fd-aa94-20b557f8ce13"

# ------------------------------------------------------------------
# ICONES (SVG inline, traco fino)
# ------------------------------------------------------------------
ICONES = {
    "casa": '<path d="M3 10.5 12 3l9 7.5"/><path d="M5 9.5V21h14V9.5"/><path d="M9.5 21v-6h5v6"/>',
    "piscina": '<path d="M2 16c1.6 0 1.6 1.3 3.2 1.3S6.8 16 8.4 16s1.6 1.3 3.2 1.3S13.2 16 14.8 16s1.6 1.3 3.2 1.3S19.6 16 22 16"/><path d="M2 20.5c1.6 0 1.6 1.3 3.2 1.3s1.6-1.3 3.2-1.3 1.6 1.3 3.2 1.3 1.6-1.3 3.2-1.3 1.6 1.3 3.2 1.3 2.4-1.3 4-1.3"/><path d="M7 15V4.5A2 2 0 0 1 11 4.5V13"/><path d="M17 15V4.5A2 2 0 0 0 13 4.5V13"/><path d="M7 8.5h10"/>',
    "halter": '<path d="M6.5 6.5v11M3 9v6M17.5 6.5v11M21 9v6M6.5 12h11"/>',
    "festa": '<path d="M3.5 20.5 9 8l7 7-12.5 5.5Z"/><path d="m12.5 4.5.7 1.6M17 3.2l-.4 1.7M20.8 6.5l-1.6.7M21 12l-1.7-.4M15 8.5c1.5-2 4-1.5 5.5 0"/>',
    "fogo": '<path d="M12 22c3.9 0 7-3 7-6.8 0-4.2-4-5.6-4-9.2-2 .8-3 2.4-3 4-1.2-.7-1.8-2-1.8-3.4C7.4 8.2 5 11 5 15.2 5 19 8.1 22 12 22Z"/><path d="M12 22c1.7 0 3-1.4 3-3.1 0-2-1.8-2.6-1.8-4.3-1.5.8-2.2 2.2-2.2 3.6 0 2 .6 3.8 1 3.8Z"/>',
    "carro": '<path d="M4.5 16.5h15M6 16.5v2h2.5v-2M15.5 16.5v2H18v-2"/><path d="M4.2 16.5 5.6 10a2 2 0 0 1 1.9-1.5h9a2 2 0 0 1 1.9 1.5l1.4 6.5"/><path d="M6 13h12"/><circle cx="7.5" cy="13.8" r=".6"/><circle cx="16.5" cy="13.8" r=".6"/>',
    "carrinho": '<circle cx="9" cy="20" r="1.4"/><circle cx="18" cy="20" r="1.4"/><path d="M2.5 3h2.2l2.6 12.2h11.4l2.3-8.7H6.3"/>',
    "camera": '<path d="M2.5 8.5 18 4l1.6 5.5L4 14 2.5 8.5Z"/><path d="M4 14v5.5h16V9"/><circle cx="9" cy="9.5" r="1.6"/>',
    "arvore": '<path d="M12 21v-6"/><path d="M12 15c-4 0-6.5-2.4-6.5-5.4 0-1.4.6-2.6 1.5-3.4-.2-2 1.3-3.7 3.3-3.7 1 0 1.9.4 2.5 1a3.4 3.4 0 0 1 2.5-1c2 0 3.5 1.7 3.3 3.7a4.5 4.5 0 0 1 1.5 3.4c0 3-2.6 5.4-6.6 5.4Z"/>',
    "relogio": '<circle cx="12" cy="12" r="9"/><path d="M12 7v5.2l3.2 2"/>',
    "silencio": '<path d="M11 5 6.5 9H3v6h3.5L11 19V5Z"/><path d="m16 9.5 5 5M21 9.5l-5 5"/>',
    "pata": '<ellipse cx="7" cy="8" rx="1.9" ry="2.5"/><ellipse cx="12" cy="6.2" rx="1.9" ry="2.6"/><ellipse cx="17" cy="8" rx="1.9" ry="2.5"/><path d="M12 21c-3 0-5.2-1.6-5.2-3.8 0-2.3 2.3-3.4 3.6-5 .6-.8 1-1.4 1.6-1.4s1 .6 1.6 1.4c1.3 1.6 3.6 2.7 3.6 5C17.2 19.4 15 21 12 21Z"/>',
    "martelo": '<path d="m14.5 5.5 4 4-8.2 8.2a2.8 2.8 0 0 1-4-4L14.5 5.5Z"/><path d="m13 4 6.5 6.5 2-2L15 2l-2 2Z"/>',
    "lixo": '<path d="M4.5 6.5h15M9.5 6.5V4h5v2.5M6.5 6.5 7.5 21h9l1-14.5"/><path d="M10.5 10.5v6M13.5 10.5v6"/>',
    "documento": '<path d="M6 2.5h8L19 8v13.5H6V2.5Z"/><path d="M14 2.5V8h5"/><path d="M9 13h7M9 16.5h7"/>',
    "calendario": '<rect x="3.5" y="5" width="17" height="16" rx="2.5"/><path d="M3.5 10h17M8.5 3v4M15.5 3v4"/><circle cx="8.5" cy="14.5" r=".9"/><circle cx="12" cy="14.5" r=".9"/>',
    "escudo": '<path d="M12 2.5 4.5 5.5v6c0 5 3.2 8.6 7.5 10 4.3-1.4 7.5-5 7.5-10v-6L12 2.5Z"/><path d="m8.8 12 2.3 2.3 4.1-4.6"/>',
    "grafico": '<path d="M3.5 21h17"/><rect x="5" y="12" width="3.6" height="6" rx="1"/><rect x="10.2" y="7.5" width="3.6" height="10.5" rx="1"/><rect x="15.4" y="10" width="3.6" height="8" rx="1"/>',
    "pessoas": '<circle cx="9" cy="8" r="3.3"/><path d="M2.5 20c0-3.4 2.9-5.6 6.5-5.6s6.5 2.2 6.5 5.6"/><path d="M16.5 5.2a3.3 3.3 0 0 1 0 6.3M17.5 14.8c2.4.6 4 2.5 4 5.2"/>',
    "chat": '<path d="M20.5 12.8c0 4-3.8 7.2-8.5 7.2-1 0-2-.15-2.9-.4L3.5 21l1.5-4.1A6.8 6.8 0 0 1 3.5 12.8c0-4 3.8-7.3 8.5-7.3s8.5 3.3 8.5 7.3Z"/><path d="M8.5 12h.01M12 12h.01M15.5 12h.01"/>',
    "faisca": '<path d="M12 2.5 14 9l6.5 2-6.5 2-2 6.5-2-6.5L3.5 11 10 9l2-6.5Z"/><path d="M18.5 3.5 19.2 5.8 21.5 6.5 19.2 7.2 18.5 9.5 17.8 7.2 15.5 6.5 17.8 5.8 18.5 3.5Z"/>',
    "busca": '<circle cx="11" cy="11" r="7"/><path d="m20.5 20.5-4.3-4.3"/>',
    "envia": '<path d="M21.5 2.5 11 13"/><path d="M21.5 2.5 15 21.5l-4-8.5-8.5-4 19-6.5Z"/>',
    "cadeado": '<rect x="4.5" y="10.5" width="15" height="11" rx="2.5"/><path d="M8 10.5V7a4 4 0 0 1 8 0v3.5"/><circle cx="12" cy="16" r="1.3"/>',
    "telefone": '<path d="M21 16.9v2.6a1.9 1.9 0 0 1-2.1 1.9 18.8 18.8 0 0 1-8.2-2.9 18.5 18.5 0 0 1-5.7-5.7A18.8 18.8 0 0 1 2.1 4.6 1.9 1.9 0 0 1 4 2.5h2.6a1.9 1.9 0 0 1 1.9 1.6c.12.9.34 1.8.65 2.6a1.9 1.9 0 0 1-.43 2L7.7 9.9a15 15 0 0 0 5.7 5.7l1.2-1.05a1.9 1.9 0 0 1 2-.43c.85.31 1.73.53 2.63.65a1.9 1.9 0 0 1 1.6 1.95Z"/>',
    "email": '<rect x="2.5" y="4.5" width="19" height="15" rx="2.5"/><path d="m3 6.5 9 6.5 9-6.5"/>',
    "pino": '<path d="M12 21.5s7-5.6 7-11a7 7 0 1 0-14 0c0 5.4 7 11 7 11Z"/><circle cx="12" cy="10.2" r="2.7"/>',
    "zap": '<path d="M3 21l1.6-4.7A8.4 8.4 0 1 1 8 20.2L3 21Z"/><path d="M9 9.5c0 3 2.5 5.5 5.5 5.5.6 0 1-.5 1-1.1v-.9l-2-.9-1 1.1a5.4 5.4 0 0 1-2.2-2.2l1.1-1-.9-2h-.9c-.6 0-1.1.4-1.1 1Z"/>',
    "link": '<path d="M10 13.5a4.5 4.5 0 0 0 6.4 0l2.6-2.6a4.5 4.5 0 0 0-6.4-6.4l-1.5 1.5"/><path d="M14 10.5a4.5 4.5 0 0 0-6.4 0L5 13.1a4.5 4.5 0 0 0 6.4 6.4l1.5-1.5"/>',
    "ferramenta": '<path d="M14.2 6.4a4.5 4.5 0 0 1 6 5.9l-8.6 8.6a2.4 2.4 0 0 1-3.4-3.4l8.2-8.2"/><path d="M9.8 17.6a4.5 4.5 0 0 1-6-5.9l3.4 3.4"/>',
    "cartao": '<rect x="2.5" y="5" width="19" height="14" rx="2.5"/><path d="M2.5 9.5h19M6 14.5h4"/>',
    "livro": '<path d="M4 4.5A2 2 0 0 1 6 2.5h13v17H6a2 2 0 0 0-2 2v-17Z"/><path d="M4 19.5A2 2 0 0 1 6 17.5h13"/>',
    "balanca": '<path d="M12 3.5v17M7 20.5h10"/><path d="M12 6.5 5 9M12 6.5 19 9"/><path d="M2 15a3 3 0 0 0 6 0L5 9 2 15ZM16 15a3 3 0 0 0 6 0l-3-6-3 6Z"/>',
    "seta": '<path d="M5 12h14M13 6l6 6-6 6"/>',
}


def ic(nome, extra=""):
    """Devolve um icone SVG inline."""
    return (
        f'<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.7" '
        f'stroke-linecap="round" stroke-linejoin="round" class="{extra}" aria-hidden="true">{ICONES[nome]}</svg>'
    )


# ------------------------------------------------------------------
# NAVEGACAO
# ------------------------------------------------------------------
MENU = [
    ("Início", "index.html", None),
    ("O Condomínio", None, [
        ("o-condominio.html", "Identidade & blocos", "História, tipologias e plantas"),
        ("estrutura.html", "Estrutura & lazer", "Piscinas, academia, salão e mais"),
    ]),
    ("Convivência", None, [
        ("normas.html", "Normas de convivência", "Silêncio, obras, pets e garagem"),
        ("reservas.html", "Reservas de áreas", "Prazos, taxas e como reservar"),
        ("guia.html", "Guia do morador", "Cartilha, telefones e dúvidas"),
        ("manual-morador.html", "Manual do morador", "Como usar o portal e o app"),
    ]),
    ("Gestão", None, [
        ("governanca.html", "Governança", "Síndico, subsíndico e conselhos"),
        ("transparencia.html", "Transparência", "Orçamento, despesas e contratos"),
        ("portais.html", "Portais & links úteis", "Boletos, chamados e serviços"),
        ("manual-gestao.html", "Manual da gestão", "Guia do painel administrativo"),
    ]),
    ("Contato", "contato.html", None),
]

PAGINAS_MENU = {  # arquivo -> rotulo do grupo que deve ficar ativo
    "index.html": "Início",
    "o-condominio.html": "O Condomínio",
    "estrutura.html": "O Condomínio",
    "documentos.html": "O Condomínio",
    "normas.html": "Convivência",
    "reservas.html": "Convivência",
    "guia.html": "Convivência",
    "manual-morador.html": "Convivência",
    "governanca.html": "Gestão",
    "transparencia.html": "Gestão",
    "portais.html": "Gestão",
    "manual-gestao.html": "Gestão",
    "contato.html": "Contato",
    "coral-assist.html": "",
    "area-morador.html": "",
    "privacidade.html": "",
    "termos.html": "",
}


def montar_nav(arquivo):
    grupo_ativo = PAGINAS_MENU.get(arquivo, "")
    partes = []
    for rotulo, href, filhos in MENU:
        if filhos is None:
            cls = ' class="ativo"' if grupo_ativo == rotulo else ""
            partes.append(f'      <a href="{href}"{cls}>{rotulo}</a>')
        else:
            ativo = " ativo" if grupo_ativo == rotulo else ""
            itens = "\n".join(
                f'          <a href="{h}">{t}<small>{d}</small></a>' for h, t, d in filhos
            )
            partes.append(
                f'      <div class="nav-grupo{ativo}" data-grupo>\n'
                f'        <button type="button" aria-expanded="false">{rotulo}</button>\n'
                f'        <div class="submenu">\n{itens}\n        </div>\n'
                f'      </div>'
            )
    return "\n".join(partes)


CABECALHO = """<!DOCTYPE html>
<html lang="pt-BR">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>{titulo}</title>
<meta name="description" content="{descricao}">
<meta property="og:title" content="{titulo}">
<meta property="og:description" content="{descricao}">
<meta property="og:type" content="website">
<meta property="og:image" content="imagens/aerea.jpg">
<meta name="theme-color" content="#F0523A">
<link rel="canonical" href="https://__DOMINIO__/{arquivo}">
<link rel="icon" href="favicon.ico" sizes="any">
<link rel="icon" type="image/svg+xml" href="favicon.svg">
<link rel="apple-touch-icon" href="apple-touch-icon.png">
<link rel="manifest" href="manifest.json">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="default">
<meta name="apple-mobile-web-app-title" content="__MARCA1__">
<link rel="preconnect" href="https://fonts.googleapis.com">
<link rel="preconnect" href="https://fonts.gstatic.com" crossorigin>
<link href="https://fonts.googleapis.com/css2?family=Fraunces:ital,opsz,wght@0,9..144,400..700;1,9..144,400..600&family=Poppins:wght@400;500;600;700&display=swap" rel="stylesheet">
<link rel="stylesheet" href="estilo.css">
<script>if("serviceWorker" in navigator){{addEventListener("load",function(){{navigator.serviceWorker.register("/sw.js").catch(function(){{}});}});}}</script>
</head>
<body>

<a href="#conteudo" class="oculto">Ir para o conteúdo</a>

<header class="topo">
  <div class="topo-inner">
    <a class="marca" href="index.html">
      <img class="marca-logo" src="logo-simbolo.svg" alt="" width="40" height="35">
      <span class="marca-txt"><strong>__MARCA1__</strong><span>__MARCA2__</span></span>
    </a>
    <nav class="nav" id="nav" aria-label="Navegação principal">
{nav}
    </nav>
    <div class="topo-acoes">
      <a href="entrar.html" class="btn btn-contorno btn-sm" id="btnAcesso" data-acesso>Entrar</a>
      <a href="coral-assist.html" class="btn btn-coral btn-sm">Coral Assist</a>
      <button class="menu-btn" id="menuBtn" type="button" aria-label="Abrir menu" aria-expanded="false">☰</button>
    </div>
  </div>
</header>

<main id="conteudo">
"""

RODAPE = """</main>

<footer class="rodape">
  <div class="container">
    <div class="rodape-grid">
      <div class="rodape-marca">
        <img class="marca-logo" src="logo-simbolo-branco.svg" alt="" width="44" height="38">
        <strong>__NOME__</strong>
        <p>__ENDERECO__</p>
        <div class="rodape-social">
          <a href="https://wa.me/__TELNUM__" target="_blank" rel="noopener" aria-label="WhatsApp da portaria">__ZAP__</a>
          <a href="mailto:__EMAILADDR__" aria-label="E-mail do condomínio">__EMAIL__</a>
          <a href="tel:+__TELNUM__" aria-label="Telefone da portaria">__TEL__</a>
        </div>
      </div>
      <div>
        <h4>O Condomínio</h4>
        <a href="o-condominio.html">Identidade &amp; blocos</a>
        <a href="estrutura.html">Estrutura &amp; lazer</a>
        <a href="documentos.html">Documentos</a>
        <a href="coral-assist.html">Coral Assist (IA)</a>
      </div>
      <div>
        <h4>Convivência</h4>
        <a href="normas.html">Normas</a>
        <a href="reservas.html">Reservas</a>
        <a href="guia.html">Guia do morador</a>
        <a href="manual-morador.html">Manual do morador</a>
      </div>
      <div>
        <h4>Gestão</h4>
        <a href="governanca.html">Governança</a>
        <a href="transparencia.html">Transparência</a>
        <a href="contato.html">Contato</a>
        <a href="area-morador.html">Área do morador</a>
      </div>
    </div>
    <div class="rodape-base">
      <span>© __ANO__ __NOME__ · Portal oficial do condomínio · <a href="privacidade.html">Privacidade (LGPD)</a> · <a href="termos.html">Termos de Uso</a></span>
      <span>Gestão __PERIODO__ · Síndico __SINDICO__ · Subsíndico __SUBSINDICO__</span>
    </div>
  </div>
</footer>

__ASSIST__

<script src="assets/config.js"></script>
<script src="assets/site.js" defer></script>
</body>
</html>
"""

ASSIST_WIDGET = """<button class="assist-lanca" id="assistLanca" type="button" aria-label="Abrir o Coral Assist">
  __FAISCA__<span class="txt">Coral Assist</span><span class="ponto"></span>
</button>

<section class="assist-painel" id="assistPainel" aria-label="Coral Assist">
  <div class="assist-topo">
    <span class="av">__CHAT__</span>
    <div><b>Coral Assist</b><small>Responde com base nos documentos oficiais</small></div>
    <button class="assist-fechar" id="assistFechar" type="button" aria-label="Fechar">×</button>
  </div>
  <div class="assist-corpo" id="assistCorpo"></div>
  <div class="assist-sugestoes" id="assistSugestoes"></div>
  <div class="assist-rodape">
    <form class="assist-form" id="assistForm">
      <input type="text" id="assistEntrada" placeholder="Pergunte sobre o condomínio…" autocomplete="off">
      <button type="submit" aria-label="Enviar">__ENVIA__</button>
    </form>
    <p class="assist-aviso">Respostas geradas a partir da convenção, do regimento e dos documentos oficiais.</p>
  </div>
</section>
"""


def render_rodape(com_assistente=True):
    rod = RODAPE.replace("__ZAP__", ic("zap")).replace("__EMAIL__", ic("email")).replace("__TEL__", ic("telefone"))
    if com_assistente:
        wid = (ASSIST_WIDGET.replace("__FAISCA__", mascote(alt="", classe="lanca-mascote") if tem_mascote() else ic("faisca"))
                            .replace("__CHAT__", mascote())
                            .replace("__ENVIA__", ic("envia")))
    else:
        wid = ""
    return rod.replace("__ASSIST__", wid)


def foto(nome, alt, classe="", extra=""):
    """Bloco <picture> com webp + jpg."""
    return (f'<picture><source srcset="imagens/{nome}.webp" type="image/webp">'
            f'<img src="imagens/{nome}.jpg" alt="{alt}" class="{classe}" {extra}></picture>')


# Mascote do Coral Assist: imagens/coral-assist-mascote.(webp|png).
MASCOTE = "coral-assist-mascote"


def tem_mascote():
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "imagens")
    return any(os.path.exists(os.path.join(base, MASCOTE + ext)) for ext in (".png", ".webp"))


def mascote(alt="Mascote do Coral Assist", classe="av-mascote"):
    """Avatar do assistente: o mascote quando o arquivo existe, senão o ícone.

    Evita imagem quebrada enquanto o arquivo não está no repositório — basta
    soltar o PNG (ou WebP) em imagens/ com esse nome e rodar build.py de novo.
    """
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "imagens")
    tem_png = os.path.exists(os.path.join(base, MASCOTE + ".png"))
    tem_webp = os.path.exists(os.path.join(base, MASCOTE + ".webp"))
    if not (tem_png or tem_webp):
        return ic("chat")
    fonte = f'<source srcset="imagens/{MASCOTE}.webp" type="image/webp">' if tem_webp else ""
    arquivo = f"{MASCOTE}.png" if tem_png else f"{MASCOTE}.webp"
    return (f'<picture>{fonte}'
            f'<img src="imagens/{arquivo}" alt="{alt}" class="{classe}"></picture>')


def topo_pagina(titulo, sub, migalha, imagem=None):
    if imagem:
        bg = f'  <div class="topo-bg">{foto(imagem, "", "", "aria-hidden=true")}</div>\n'
        cls = "pagina-topo com-foto"
    else:
        bg, cls = "", "pagina-topo"
    return (f'<section class="{cls}">\n{bg}'
            f'  <div class="container">\n'
            f'    <div class="migalha"><a href="index.html">Início</a> · {migalha}</div>\n'
            f'    <h1>{titulo}</h1>\n    <p>{sub}</p>\n  </div>\n</section>\n')


# ------------------------------------------------------------------
# ESCRITA
# ------------------------------------------------------------------
def gravar(arquivo, titulo, descricao, corpo, assistente=True):
    html = CABECALHO.format(titulo=titulo, descricao=descricao,
                            arquivo=arquivo, nav=montar_nav(arquivo))
    html += corpo + "\n"
    html += render_rodape(assistente)
    html = html.replace("__ACESSO_FORM__", CHAVE_FORMULARIO)
    html = aplicar_tenant(html)
    caminho = os.path.join(RAIZ, arquivo)
    with open(caminho, "w", encoding="utf-8", newline="\n") as f:
        f.write(html)
    return len(html)


if __name__ == "__main__":
    from paginas import PAGINAS
    total = 0
    SEM_WIDGET = {"coral-assist.html"}
    for arquivo, (titulo, descricao, corpo) in PAGINAS.items():
        n = gravar(arquivo, titulo, descricao, corpo, arquivo not in SEM_WIDGET)
        total += n
        print(f"  ok  {arquivo:26s} {n/1024:6.1f} KB")
    print(f"\n{len(PAGINAS)} páginas · {total/1024:.1f} KB")
