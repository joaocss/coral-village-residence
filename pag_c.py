# -*- coding: utf-8 -*-
"""Páginas: governança, transparência, portais, contato, Coral Assist, área do morador."""
from build import ic, foto, topo_pagina


def brl(v):
    return f"{v:,.2f}".replace(",", "@").replace(".", ",").replace("@", ".")


# ==================================================================
# GOVERNANÇA
# ==================================================================
GESTAO = [
    ("sindico", "Tarcísio Rosa Malta", "Síndico", "Representação legal do condomínio, execução do orçamento e cumprimento da convenção.", True),
    ("joao", "João Cosme Sena Sá", "Subsíndico", "Apoio à sindicância, gestão de contratos, tecnologia e comunicação com os moradores.", False),
]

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


def _pessoa(arquivo, nome, iniciais, papel):
    if arquivo == "__sem__":
        retrato = f'<div class="retrato iniciais">{iniciais}</div>'
    else:
        retrato = f'<div class="retrato">{foto("gestao/" + arquivo, nome)}</div>'
    return (f'      <div class="pessoa">\n        {retrato}\n'
            f'        <h3>{nome}</h3>\n        <p class="obs">{papel}</p>\n      </div>')


def _gestao_destaque():
    out = []
    for arq, nome, cargo, desc, coral in GESTAO:
        cls = " coral" if coral else ""
        out.append(
            f'      <div class="pessoa">\n'
            f'        <div class="retrato">{foto("gestao/" + arq, nome + ", " + cargo.lower())}</div>\n'
            f'        <span class="cargo{cls}">{cargo}</span>\n'
            f'        <h3>{nome}</h3>\n'
            f'        <p class="obs">{desc}</p>\n'
            f'      </div>'
        )
    return "\n".join(out)


GOVERNANCA = topo_pagina(
    "Governança",
    "Quem responde pelo condomínio, o que cada órgão decide e como as decisões são tomadas.",
    "Governança", "entrada") + """
<section class="secao">
  <div class="container centro">
    <span class="olho">Mandato 2025–2027</span>
    <h2>Sindicância</h2>
    <p class="sub">Eleitos em assembleia de instalação em 15/09/2025, com mandato até 15/09/2027.</p>
    <div class="pessoas mt-40" style="max-width:620px;margin-left:auto;margin-right:auto;grid-template-columns:repeat(2,1fr)">
__GESTAO__
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Órgãos colegiados</span>
    <h2 class="centro">Os dois conselhos</h2>
    <p class="sub centro">Cada conselho tem três membros titulares e atribuições distintas previstas na convenção.</p>

    <div class="grade g2 mt-40">
      <div class="card">
        <span class="icone-caixa">__I_BAL__</span>
        <h3>Conselho Fiscal</h3>
        <p>Fiscaliza as contas do condomínio: examina o balancete mensal, confere os lançamentos, analisa a execução orçamentária e emite parecer sobre a prestação de contas apresentada em assembleia.</p>
      </div>
      <div class="card">
        <span class="icone-caixa turq">__I_PESS__</span>
        <h3>Conselho Consultivo</h3>
        <p>Assessora a sindicância nas decisões relevantes e julga os recursos apresentados por moradores contra advertências e multas, com prazo de 10 dias úteis para decidir.</p>
      </div>
    </div>

    <div class="grupo-titulo mt-52"><span class="tag">Conselho Fiscal</span></div>
    <div class="pessoas mt-24" style="max-width:880px;margin-left:auto;margin-right:auto;grid-template-columns:repeat(3,1fr)">
__FISCAL__
    </div>

    <div class="grupo-titulo mt-52"><span class="tag tag-agua">Conselho Consultivo</span></div>
    <div class="pessoas mt-24" style="max-width:880px;margin-left:auto;margin-right:auto;grid-template-columns:repeat(3,1fr)">
__CONSULTIVO__
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Operação</span>
    <h2>Quem cuida do dia a dia</h2>
    <p class="sub">Equipe própria e terceirizada responsável pela operação do condomínio.</p>
    <div class="grade g3">
      <div class="card"><span class="icone-caixa">__I_FERR__</span><h3>Supervisor</h3><p><strong>Daniel Oliveira Santos</strong> — funcionário próprio, coordena a operação diária, a manutenção e o contato com fornecedores.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_PESS2__</span><h3>Equipe terceirizada</h3><p><strong>Uniserv</strong> — 9 colaboradores em portaria, ronda e serviços gerais, em escala 24 horas.</p></div>
      <div class="card"><span class="icone-caixa">__I_CASA__</span><h3>Administradora</h3><p><strong>Excelência Condominial</strong> — gestão financeira, contabilidade, departamento pessoal e assembleias.</p></div>
    </div>
  </div>
</section>

<section class="secao secao-areia">
  <div class="container">
    <span class="olho">Como se decide</span>
    <h2>Quóruns de assembleia</h2>
    <p class="sub">O que cada tipo de decisão exige, conforme a convenção e o Código Civil.</p>
    <div class="tabela-wrap">
      <table class="dados">
        <thead><tr><th>Matéria</th><th>Quórum exigido</th><th>Observação</th></tr></thead>
        <tbody>
          <tr><td><strong>Alteração da Convenção</strong></td><td>2/3 dos condôminos</td><td>Documento constitutivo do condomínio</td></tr>
          <tr><td><strong>Destituição do síndico</strong></td><td>2/3 dos condôminos</td><td>Requer assembleia especialmente convocada</td></tr>
          <tr><td><strong>Obras úteis</strong></td><td>2/3 dos condôminos</td><td>Aumentam o uso ou a valorização do bem</td></tr>
          <tr><td><strong>Obras voluptuárias</strong></td><td>2/3 dos condôminos</td><td>Custeadas apenas pelos que aprovaram</td></tr>
          <tr><td><strong>Obras necessárias</strong></td><td>Independem de assembleia</td><td>Conservação e segurança da edificação</td></tr>
          <tr><td><strong>Regimento Interno</strong></td><td>Maioria simples dos presentes</td><td>Regula a convivência e o uso das áreas</td></tr>
        </tbody>
      </table>
    </div>
    <div class="nota mt-32">
      <strong>Elegibilidade ao cargo de síndico.</strong> O síndico pode ser proprietário ou profissional não condômino. A convenção veda expressamente a candidatura de <strong>inquilinos e locatários</strong> ao cargo.
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Histórico</span>
    <h2>Principais deliberações</h2>
    <p class="sub">Decisões registradas em ata que estruturaram a gestão atual.</p>
    <div class="grade g2">
      <div class="card card-borda">
        <h3>Assembleia de Instalação · 15/09/2025</h3>
        <ul class="regra-lista mt-8">
          <li>Instalação do CNPJ do condomínio: aprovada.</li>
          <li>Eleição de Tarcísio Malta como síndico e João Cosme Sena Sá como subsíndico.</li>
          <li>Aprovação da Convenção de Condomínio.</li>
          <li>Vedação expressa à candidatura de inquilinos ao cargo de síndico.</li>
        </ul>
      </div>
      <div class="card card-borda">
        <h3>Assembleia Geral Extraordinária · 25/11/2025</h3>
        <ul class="regra-lista mt-8">
          <li>Taxa condominial aprovada em R$ 395,00, com vencimento dia 10.</li>
          <li>Contratação da terceirizada Uniserv para mão de obra (58 votos).</li>
          <li>Contratação da garantidora DSC, com deságio de 4,10%.</li>
          <li>Aprovação do Regimento Interno.</li>
        </ul>
      </div>
    </div>
    <p class="nota mt-32">As atas completas estão disponíveis no aplicativo GRUVI. Para consultar uma deliberação específica, pergunte ao <a href="coral-assist.html">Coral Assist</a>.</p>
  </div>
</section>
"""

GOVERNANCA = (GOVERNANCA
              .replace("__GESTAO__", _gestao_destaque())
              .replace("__FISCAL__", "\n".join(_pessoa(a, n, i, "Conselho Fiscal") for a, n, i in CONSELHO_FISCAL))
              .replace("__CONSULTIVO__", "\n".join(_pessoa(a, n, i, "Conselho Consultivo") for a, n, i in CONSELHO_CONSULTIVO))
              .replace("__I_BAL__", ic("balanca")).replace("__I_PESS__", ic("pessoas"))
              .replace("__I_PESS2__", ic("pessoas")).replace("__I_FERR__", ic("ferramenta"))
              .replace("__I_CASA__", ic("casa")))


# ==================================================================
# TRANSPARÊNCIA
# ==================================================================
DESPESAS = [
    ("Mão de obra terceirizada", "Uniserv", 37025.42),
    ("CFTV — parcela 1 de 15", "Grupo AjuTec · investimento em segurança", 13440.00),
    ("Outras despesas", "Limpeza, material de consumo e diversos", 4876.91),
    ("Energia elétrica", "Energisa · áreas comuns", 4103.81),
    ("Gás", "Supergasbras · áreas comuns", 2441.56),
    ("Manutenção predial", "Segel Multi Soluções · bombas, piscina e elétrica", 1900.00),
    ("Assessoria jurídica", "Assis Mendonça Advogados Associados", 1621.00),
    ("Administradora", "Excelência Condominial", 1604.17),
    ("Jardinagem", "J.M Paisagismo", 1200.00),
    ("Elevadores", "Otis Elevadores", 1144.20),
    ("Seguro predial", "Allianz · parcela 1 de 6", 1130.21),
    ("Água", "IGUÁ Saneamento", 0.10),
]

CONTRATOS = [
    ("Uniserv", "Mão de obra: portaria, limpeza e ronda (9 colaboradores)", "— (a confirmar)", "Renovação automática", "Ativo"),
    ("Excelência Condominial", "Gestão financeira, contabilidade, DP e assembleias", "40.271.534/0001-77", "12 meses desde 25/11/2025 · renovação automática", "Ativo"),
    ("Assis Mendonça Advogados", "Cobrança, defesas e comparecimento a assembleias", "27.565.583/0001-54", "Aviso prévio de 60 dias", "Ativo"),
    ("DSC Condominial", "Garantidora de crédito · antecipação da receita", "39.545.800/0001-23", "6 meses desde 01/12/2025 · renovação automática", "Revisar"),
    ("Grupo AjuTec", "Fornecimento e instalação de CFTV", "—", "15 parcelas · garantia de 24 meses", "Em execução"),
    ("Otis Elevadores", "Manutenção preventiva dos elevadores", "—", "Contrato mensal", "Ativo"),
    ("Segel Multi Soluções", "Manutenção predial: bombas, piscina e elétrica", "62.030.909/0001-40", "Contrato mensal", "Ativo"),
    ("J.M Paisagismo", "Jardinagem e conservação de áreas verdes", "61.953.215/0001-11", "Contrato mensal", "Ativo"),
    ("Home Market Soluções", "Cessão de espaço para minimercado autônomo", "51.638.036/0001-36", "3 anos · fidelidade de 12 meses", "Ativo"),
    ("Allianz Seguros", "Seguro condominial · apólice 517720257C160092587", "—", "30/11/2025 a 30/11/2026", "Renovar em nov/2026"),
]


def _barras():
    maior = max(d[2] for d in DESPESAS)
    total = sum(d[2] for d in DESPESAS)
    linhas = []
    for nome, detalhe, valor in DESPESAS:
        largura = max(valor / maior * 100, 0.4)
        parte = valor / total * 100
        linhas.append(
            f'        <div class="barra-linha">\n'
            f'          <span class="brotulo">{nome}</span>\n'
            f'          <span class="btrilho"><span class="bpreenche" data-largura="{largura:.2f}%" style="width:{largura:.2f}%"></span></span>\n'
            f'          <span class="bvalor"><b>R$ {brl(valor)}</b></span>\n'
            f'          <span class="barra-dica"><b>{nome}</b>{detalhe}<br>R$ {brl(valor)} · {parte:.1f}% do total</span>\n'
            f'        </div>'
        )
    return "\n".join(linhas), total, maior


def _tabela_despesas():
    total = sum(d[2] for d in DESPESAS)
    linhas = []
    for nome, detalhe, valor in DESPESAS:
        linhas.append(
            f'          <tr><td><strong>{nome}</strong><br><span style="font-size:13px;color:var(--texto-fraco)">{detalhe}</span></td>'
            f'<td class="num">R$ {brl(valor)}</td><td class="num">{valor / total * 100:.1f}%</td></tr>'
        )
    linhas.append(f'          <tr><td><strong>Total</strong></td><td class="num"><strong>R$ {brl(total)}</strong></td><td class="num">100,0%</td></tr>')
    return "\n".join(linhas)


def _tabela_contratos():
    cores = {"Ativo": "tag-agua", "Revisar": "", "Em execução": "tag-neutro", "Renovar em nov/2026": ""}
    linhas = []
    for nome, objeto, cnpj, prazo, situacao in CONTRATOS:
        cls = cores.get(situacao, "tag-neutro")
        linhas.append(
            f'          <tr><td><strong>{nome}</strong><br><span style="font-size:13px;color:var(--texto-fraco)">CNPJ {cnpj}</span></td>'
            f'<td>{objeto}</td><td>{prazo}</td><td><span class="tag {cls}" style="margin-top:0">{situacao}</span></td></tr>'
        )
    return "\n".join(linhas)


_BARRAS, _TOTAL, _MAIOR = _barras()

TRANSPARENCIA = topo_pagina(
    "Transparência",
    "Como a taxa condominial é composta, para onde vai o dinheiro e quais contratos estão vigentes.",
    "Transparência") + """
<section class="secao">
  <div class="container">
    <span class="olho">A taxa condominial</span>
    <h2>O que você paga e o que isso cobre</h2>
    <p class="sub">Valores aprovados na Assembleia Geral Extraordinária de 25/11/2025.</p>
    <div class="kpi-grade">
      <div class="kpi"><span class="rotulo">Taxa condominial ordinária</span><span class="valor coral">R$ 395,00</span><span class="apoio">Vencimento todo dia 10</span></div>
      <div class="kpi"><span class="rotulo">Taxa extra</span><span class="valor">R$ 72,89</span><span class="apoio">Parcela mensal em 15x</span></div>
      <div class="kpi"><span class="rotulo">Fundo de reserva</span><span class="valor">2%</span><span class="apoio">Reserva para emergências</span></div>
      <div class="kpi"><span class="rotulo">Investimentos</span><span class="valor">2%</span><span class="apoio">Melhorias no condomínio</span></div>
    </div>

    <div class="grade g2 mt-40">
      <div class="card card-borda">
        <h3>O que a taxa cobre</h3>
        <ul class="regra-lista mt-8">
          <li>Folha da equipe terceirizada e do supervisor próprio</li>
          <li>Energia, água e gás das áreas comuns</li>
          <li>Manutenção predial, elevadores e jardinagem</li>
          <li>Administradora, assessoria jurídica e seguro predial</li>
          <li>Fundo de reserva e investimentos em melhorias</li>
        </ul>
      </div>
      <div class="card card-borda">
        <h3>Modelo de arrecadação</h3>
        <p style="color:var(--texto-suave)">O condomínio opera com <strong>garantidora de crédito</strong> (DSC Condominial): a receita mensal é antecipada integralmente, com deságio de 4,10%, o que elimina o impacto da inadimplência no caixa.</p>
        <ul class="regra-lista mt-8">
          <li>Atraso do condômino: multa de 2% + juros de 1% ao mês</li>
          <li>Após 30 dias: acréscimo de 20% de honorários</li>
          <li>Correção monetária pelo IPCA</li>
        </ul>
      </div>
    </div>
  </div>
</section>

<!-- Execução orçamentária (restrita) -->
<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Execução orçamentária</span>
    <h2>Para onde foi o dinheiro</h2>
    <p class="sub">Demonstrativo consolidado de abril de 2026. Área restrita a moradores cadastrados.</p>

    <div id="gateFinanceiro">
      <div class="gate">
        <span class="cadeado">__I_CAD__</span>
        <h2>Conteúdo restrito</h2>
        <p>O detalhamento financeiro é reservado aos moradores. Informe o código recebido da administração.</p>
        <div class="form-campo">
          <label for="codigoFin">Código de acesso</label>
          <input type="password" id="codigoFin" placeholder="••••••••" autocomplete="off">
        </div>
        <button class="btn btn-coral btn-bloco" id="btnFin" type="button">Liberar acesso</button>
        <p class="gate-erro" id="erroFin">Código inválido. Fale com a administração.</p>
        <p style="text-align:center;font-size:12.5px;color:var(--texto-fraco);margin-top:16px">Protótipo: use <strong>coral2026</strong> para visualizar.</p>
      </div>
    </div>

    <div id="painelFinanceiro" class="oculto">
      <div class="kpi-grade">
        <div class="kpi"><span class="rotulo">Saldo em 31/03/2026</span><span class="valor">R$ 108.911,99</span><span class="apoio">Caixa do mês anterior</span></div>
        <div class="kpi"><span class="rotulo">Receita de abril</span><span class="valor verde">R$ 91.337,82</span><span class="apoio">Antecipada pela garantidora</span></div>
        <div class="kpi"><span class="rotulo">Despesas de abril</span><span class="valor coral">R$ __TOTAL__</span><span class="apoio">Soma dos 12 lançamentos</span></div>
        <div class="kpi"><span class="rotulo">Investimento em CFTV</span><span class="valor">R$ 13.440,00</span><span class="apoio">1ª de 15 parcelas</span></div>
      </div>

      <div class="gcaixa mt-32">
        <div class="gtitulo">Despesas por categoria — abril de 2026</div>
        <div class="gsub">Valores em reais. Passe o cursor sobre a barra para ver o detalhe do fornecedor.</div>
        <div class="g-toggle">
          <button type="button" id="verGrafico" aria-pressed="true">Gráfico</button>
          <button type="button" id="verTabela" aria-pressed="false">Tabela</button>
        </div>
        <div class="barras" id="graficoDespesas">
__BARRAS__
        </div>
        <div class="geixo"><span>R$ 0</span><span>R$ __MEIO__</span><span>R$ __MAIOR__</span></div>
        <div class="tabela-wrap oculto mt-16" id="tabelaDespesas">
          <table class="dados">
            <thead><tr><th>Categoria</th><th class="num">Valor</th><th class="num">Participação</th></tr></thead>
            <tbody>
__TABELA__
            </tbody>
          </table>
        </div>
        <p class="gnota">A mão de obra terceirizada representa mais da metade da despesa mensal. O CFTV é investimento não recorrente, parcelado em 15 vezes. Dados de referência sujeitos à conferência do Conselho Fiscal.</p>
      </div>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Fornecedores</span>
    <h2>Contratos vigentes</h2>
    <p class="sub">Quem presta serviço ao condomínio, com que objeto e em que prazo. Os valores contratados são apresentados ao Conselho Fiscal e à assembleia.</p>
    <div class="tabela-wrap">
      <table class="dados">
        <thead><tr><th>Fornecedor</th><th>Objeto</th><th>Vigência</th><th>Situação</th></tr></thead>
        <tbody>
__CONTRATOS__
        </tbody>
      </table>
    </div>
    <div class="nota alerta mt-32">
      <strong>Atenção do Conselho Fiscal.</strong> O contrato da garantidora DSC tinha vigência inicial de 6 meses (01/12/2025 a 30/05/2026) com renovação automática, e a apólice Allianz vence em 30/11/2026. Ambos merecem revisão antes do vencimento.
    </div>
  </div>
</section>

<section class="secao secao-areia">
  <div class="container">
    <span class="olho">Conformidade</span>
    <h2>Seguros, licenças e laudos</h2>
    <div class="grade g3 mt-40">
      <div class="card"><span class="icone-caixa">__I_ESC__</span><h3>Seguro condominial</h3><p>Allianz · apólice 517720257C160092587, vigente de 30/11/2025 a 30/11/2026.</p><ul class="regra-lista mt-8"><li>Incêndio: R$ 30.000.000,00</li><li>RC Condomínio: R$ 350.000,00</li><li>Danos elétricos: R$ 60.000,00</li></ul></div>
      <div class="card"><span class="icone-caixa turq">__I_DOC2__</span><h3>AVCB</h3><p>Auto de Vistoria do Corpo de Bombeiros em processo de vistoria.</p><span class="tag">Em andamento</span></div>
      <div class="card"><span class="icone-caixa">__I_BAL2__</span><h3>Laudos PGR e PCMSO</h3><p>Programas de gerenciamento de riscos e de saúde ocupacional em elaboração.</p><span class="tag">Em andamento</span></div>
    </div>
  </div>
</section>
"""

TRANSPARENCIA = (TRANSPARENCIA
                 .replace("__BARRAS__", _BARRAS)
                 .replace("__TABELA__", _tabela_despesas())
                 .replace("__CONTRATOS__", _tabela_contratos())
                 .replace("__TOTAL__", brl(_TOTAL))
                 .replace("__MEIO__", brl(_MAIOR / 2))
                 .replace("__MAIOR__", brl(_MAIOR))
                 .replace("__I_CAD__", ic("cadeado")).replace("__I_ESC__", ic("escudo"))
                 .replace("__I_DOC2__", ic("documento")).replace("__I_BAL2__", ic("balanca")))


# ==================================================================
# PORTAIS E LINKS ÚTEIS
# ==================================================================
PORTAIS = topo_pagina(
    "Portais &amp; Links Úteis",
    "Todos os sistemas e serviços que o morador precisa acessar, em um só lugar.",
    "Portais") + """
<section class="secao">
  <div class="container">
    <span class="olho">Sistemas oficiais</span>
    <h2>Chamados e boletos</h2>
    <p class="sub">O login e a senha são individuais de cada morador. Em caso de dúvida de acesso, procure a administração.</p>
    <div class="grade g2">
      <div class="portal-card">
        <span class="icone-caixa">__I_FERR__</span>
        <h3>Portal da construtora</h3>
        <p>Abertura e acompanhamento de <strong>chamados</strong> de assistência técnica, garantias e solicitações à PRIMASA. Acesse com seus dados de cliente.</p>
        <a href="https://primasacamel.cvcrm.com.br/cliente" target="_blank" rel="noopener" class="btn btn-coral">Abrir chamado ↗</a>
      </div>
      <div class="portal-card">
        <span class="icone-caixa turq">__I_CART__</span>
        <h3>Portal da garantidora</h3>
        <p>Emissão de <strong>2ª via de boletos</strong>, consulta de cobranças e declaração de quitação junto à DSC Condominial.</p>
        <a href="https://dsccondominial.app.br/cobcondo/login" target="_blank" rel="noopener" class="btn btn-coral">Gerar boleto ↗</a>
      </div>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Aplicativo</span>
    <h2>GRUVI — o app do condomínio</h2>
    <p class="sub">Reservas, mudanças, documentos normativos e comunicados oficiais.</p>
    <div class="grade g3">
      <a class="doc-item" href="https://apps.apple.com/br/search?term=gruvi" target="_blank" rel="noopener"><span class="doc-ic">🍎</span><span class="doc-txt"><strong>App Store</strong><span>Buscar por "Gruvi"</span></span><span class="doc-seta">↗</span></a>
      <a class="doc-item" href="https://play.google.com/store/search?q=gruvi&c=apps" target="_blank" rel="noopener"><span class="doc-ic">🤖</span><span class="doc-txt"><strong>Google Play</strong><span>Buscar por "Gruvi"</span></span><span class="doc-seta">↗</span></a>
      <a class="doc-item" href="https://wa.me/5579981494415" target="_blank" rel="noopener"><span class="doc-ic">💬</span><span class="doc-txt"><strong>Liberar acesso</strong><span>Excelência Condominial · (79) 98149-4415</span></span><span class="doc-seta">↗</span></a>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Concessionárias e serviços</span>
    <h2>Ligação, transferência e segunda via</h2>
    <p class="sub">Serviços que o morador contrata diretamente, sem intermediação do condomínio.</p>
    <div class="grade g2">
      <a class="doc-item" href="https://wa.me/558004004482" target="_blank" rel="noopener"><span class="doc-ic">💧</span><span class="doc-txt"><strong>IGUÁ Saneamento</strong><span>Ligação e conta de água · 0800 400 4482</span></span><span class="doc-seta">↗</span></a>
      <a class="doc-item" href="https://wa.me/5579981010715" target="_blank" rel="noopener"><span class="doc-ic">⚡</span><span class="doc-txt"><strong>Energisa</strong><span>Ligação e conta de energia · (79) 98101-0715</span></span><span class="doc-seta">↗</span></a>
      <a class="doc-item" href="https://www.supergasbras.com.br/" target="_blank" rel="noopener"><span class="doc-ic">🔥</span><span class="doc-txt"><strong>Supergasbras</strong><span>Fornecimento de gás</span></span><span class="doc-seta">↗</span></a>
      <a class="doc-item" href="https://wa.me/5579996106296" target="_blank" rel="noopener"><span class="doc-ic">🏗️</span><span class="doc-txt"><strong>PRIMASA Engenharia</strong><span>Garantias e assistência técnica · (79) 99610-6296</span></span><span class="doc-seta">↗</span></a>
    </div>
  </div>
</section>

<section class="secao secao-areia">
  <div class="container">
    <span class="olho">Emergência</span>
    <h2>Telefones que você precisa saber de cor</h2>
    <div class="grade g4 mt-40">
      <a class="card centro" href="tel:190"><h3 style="font-size:30px;color:var(--coral)">190</h3><p>Polícia Militar</p></a>
      <a class="card centro" href="tel:192"><h3 style="font-size:30px;color:var(--coral)">192</h3><p>SAMU</p></a>
      <a class="card centro" href="tel:193"><h3 style="font-size:30px;color:var(--coral)">193</h3><p>Bombeiros</p></a>
      <a class="card centro" href="https://wa.me/5579991058273" target="_blank" rel="noopener"><h3 style="font-size:20px;color:var(--coral)">Portaria</h3><p>(79) 99105-8273 · 24h</p></a>
    </div>
  </div>
</section>
"""

PORTAIS = PORTAIS.replace("__I_FERR__", ic("ferramenta")).replace("__I_CART__", ic("cartao"))


# ==================================================================
# CONTATO
# ==================================================================
ZAPS = [
    ("Portaria", "(79) 99105-8273 · 24 horas", "5579991058273"),
    ("Administradora Excelência Condominial", "(79) 98149-4415 · cadastro e financeiro", "5579981494415"),
    ("DSC Condominial", "(11) 99553-0560 · boletos e quitação", "5511995530560"),
    ("PRIMASA Engenharia", "(79) 99610-6296 · garantias da unidade", "5579996106296"),
    ("Energisa", "(79) 98101-0715 · ligação de energia", "5579981010715"),
    ("IGUÁ Saneamento", "0800 400 4482 · ligação de água", "558004004482"),
]


def _zaps():
    out = []
    for nome, det, num in ZAPS:
        out.append(
            f'      <a class="zap-card" href="https://wa.me/{num}" target="_blank" rel="noopener">\n'
            f'        <span class="zap-ic">{ic("zap")}</span>\n'
            f'        <span><b>{nome}</b><span>{det}</span></span>\n'
            f'      </a>'
        )
    return "\n".join(out)


CONTATO = topo_pagina(
    "Contato",
    "Fale com a portaria, a administração ou a sindicância pelo canal certo.",
    "Contato") + """
<section class="secao">
  <div class="container">
    <span class="olho">WhatsApp</span>
    <h2>Fale direto pelo canal certo</h2>
    <p class="sub">Cada assunto tem um responsável. Escolher o canal certo acelera a resposta.</p>
    <div class="grade g2">
__ZAPS__
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <div class="contato-grid">
      <div>
        <span class="olho">Canais oficiais</span>
        <h2>Coral Village Residence</h2>
        <p class="sub" style="margin-bottom:20px">Dados de contato do condomínio.</p>

        <div class="info-linha">
          <span class="icone-caixa mar">__I_PINO__</span>
          <div><strong>Endereço</strong><span>Alameda Barra Village, 163 — Costa Paradiso<br>Barra dos Coqueiros/SE · CEP 49141-058</span></div>
        </div>
        <div class="info-linha">
          <span class="icone-caixa mar">__I_TEL__</span>
          <div><strong>Portaria</strong><a href="tel:+5579991058273">(79) 99105-8273</a></div>
        </div>
        <div class="info-linha">
          <span class="icone-caixa mar">__I_MAIL__</span>
          <div><strong>E-mail do condomínio</strong><a href="mailto:condominiocoralvillage@gmail.com">condominiocoralvillage@gmail.com</a></div>
        </div>
        <div class="info-linha">
          <span class="icone-caixa mar">__I_DOC3__</span>
          <div><strong>Liberação de obras</strong><a href="mailto:condominiocoralvillage@gmail.com?subject=Solicita%C3%A7%C3%A3o%20de%20libera%C3%A7%C3%A3o%20de%20obra">Solicitar por e-mail</a></div>
        </div>
        <div class="info-linha">
          <span class="icone-caixa mar">__I_BAL3__</span>
          <div><strong>CNPJ</strong><span>63.656.388/0001-01</span></div>
        </div>

        <div class="nota mt-24">Para dúvidas sobre normas, reservas, horários e procedimentos, o <a href="coral-assist.html">Coral Assist</a> responde na hora, 24 horas por dia.</div>
      </div>

      <div class="card">
        <h3 style="font-size:20px">Envie uma mensagem</h3>
        <p style="color:var(--texto-suave);font-size:14px;margin-bottom:20px">Para moradores, inquilinos e prestadores de serviço.</p>
        <form id="formContato">
          <input type="hidden" name="access_key" value="__ACESSO_FORM__">
          <input type="hidden" name="subject" value="🐚 Coral Village · Novo recado pelo site">
          <input type="hidden" name="from_name" value="Portal do Coral Village Residence">
          <div class="form-campo"><label for="nome">Nome</label><input id="nome" name="Nome" type="text" required placeholder="Seu nome completo"></div>
          <div class="form-campo"><label for="perfil">Você é</label><select id="perfil" name="Perfil"><option>Morador proprietário</option><option>Inquilino</option><option>Prestador de serviço</option><option>Visitante</option></select></div>
          <div class="form-campo"><label for="unidade">Bloco e unidade</label><input id="unidade" name="Bloco e unidade" type="text" placeholder="Ex.: Bali · apto 101"></div>
          <div class="form-campo"><label for="retorno">E-mail ou telefone</label><input id="retorno" name="Contato de retorno" type="text" required placeholder="Para retorno"></div>
          <div class="form-campo"><label for="assunto">Assunto</label><select id="assunto" name="Assunto"><option>Dúvida sobre normas</option><option>Reserva de área comum</option><option>Solicitação de obra</option><option>Reclamação</option><option>Sugestão</option><option>Outro</option></select></div>
          <div class="form-campo"><label for="msg">Mensagem</label><textarea id="msg" name="Mensagem" required placeholder="Como podemos ajudar?"></textarea></div>
          <input type="checkbox" name="botcheck" style="display:none" tabindex="-1" autocomplete="off" aria-hidden="true">
          <button type="submit" class="btn btn-coral btn-bloco">Enviar mensagem</button>
          <p id="okContato" class="oculto" style="color:var(--turquesa);margin-top:14px;font-weight:600;text-align:center">✓ Mensagem enviada. Em breve retornaremos pelo contato informado.</p>
          <p id="erroContato" class="oculto" style="color:var(--coral);margin-top:14px;font-size:13px;text-align:center">Não consegui enviar agora. Fale com a portaria no WhatsApp <strong>(79) 99105-8273</strong> ou por <strong>condominiocoralvillage@gmail.com</strong>.</p>
        </form>
      </div>
    </div>
  </div>
</section>
"""

CONTATO = (CONTATO.replace("__ZAPS__", _zaps())
           .replace("__I_PINO__", ic("pino")).replace("__I_TEL__", ic("telefone"))
           .replace("__I_MAIL__", ic("email")).replace("__I_DOC3__", ic("documento"))
           .replace("__I_BAL3__", ic("balanca")))


# ==================================================================
# CORAL ASSIST
# ==================================================================
ASSIST = topo_pagina(
    "Coral Assist",
    "O assistente de inteligência artificial do condomínio. Pergunte em português; a resposta vem dos documentos oficiais.",
    "Coral Assist") + """
<section class="secao">
  <div class="container">
    <div class="assist-full">
      <div class="assist-palco">
        <div class="assist-topo">
          <span class="av">__I_CHAT__</span>
          <div><b>Coral Assist</b><small>Base: convenção, regimento, manual e atas</small></div>
        </div>
        <div class="assist-corpo" id="assistCorpoFull"></div>
        <div class="assist-sugestoes" id="assistSugestoesFull"></div>
        <div class="assist-rodape">
          <form class="assist-form" id="assistFormFull">
            <input type="text" id="assistEntradaFull" placeholder="Ex.: posso fazer obra no sábado?" autocomplete="off">
            <button type="submit" aria-label="Enviar">__I_ENV__</button>
          </form>
          <p class="assist-aviso">Protótipo com base de demonstração. Em produção, as respostas virão do RAG conectado aos documentos oficiais.</p>
        </div>
      </div>

      <aside>
        <div class="card">
          <span class="icone-caixa">__I_LIVRO__</span>
          <h3>O que ele já consulta</h3>
          <ul class="regra-lista mt-8">
            <li>Convenção de Condomínio</li>
            <li>Regimento Interno</li>
            <li>Manual do Proprietário e anexos</li>
            <li>Atas de assembleia</li>
            <li>Contratos vigentes</li>
            <li>Comunicados da sindicância</li>
          </ul>
        </div>
        <div class="card mt-16">
          <span class="icone-caixa turq">__I_ESC2__</span>
          <h3>Como ele responde</h3>
          <p>Toda resposta indica o documento e o artigo de origem. Quando a informação não está na base, o assistente diz que não sabe e encaminha para a administração, em vez de inventar.</p>
        </div>
        <div class="card mt-16">
          <span class="icone-caixa mar">__I_REL__</span>
          <h3>Perguntas mais frequentes</h3>
          <ul class="regra-lista mt-8">
            <li>Horários de obra e de silêncio</li>
            <li>Regras da piscina e da academia</li>
            <li>Prazos e taxas de reserva</li>
            <li>Valor e vencimento da taxa</li>
            <li>Regras para animais</li>
          </ul>
        </div>
      </aside>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Como funciona</span>
    <h2 class="centro">De um PDF de 89 páginas para uma resposta em 3 segundos</h2>
    <p class="sub centro">O Coral Assist usa RAG (geração aumentada por recuperação): em vez de "decorar" os documentos, ele busca o trecho exato e responde a partir dele.</p>
    <div class="grade g4 mt-40">
      <div class="card"><span class="icone-caixa">__I_DOC4__</span><h3>1. Ingestão</h3><p>Convenção, regimento, manual, atas e contratos são carregados na base.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_BUS__</span><h3>2. Indexação</h3><p>Cada documento é dividido em trechos e transformado em vetores pesquisáveis.</p></div>
      <div class="card"><span class="icone-caixa">__I_FAI__</span><h3>3. Recuperação</h3><p>A pergunta busca os trechos mais relevantes na base indexada.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_CHAT2__</span><h3>4. Resposta</h3><p>O modelo redige a resposta usando apenas esses trechos, e cita a fonte.</p></div>
    </div>
    <div class="nota mt-40">
      <strong>Estado atual:</strong> esta página é um protótipo funcional com base de demonstração, cobrindo as perguntas mais comuns. A conexão ao acervo completo (cerca de 1 GB de plantas, manual, regimento, convenção e demais arquivos) é a próxima etapa do projeto.
    </div>
  </div>
</section>
"""

ASSIST = (ASSIST.replace("__I_CHAT__", ic("chat")).replace("__I_CHAT2__", ic("chat"))
          .replace("__I_ENV__", ic("envia")).replace("__I_LIVRO__", ic("livro"))
          .replace("__I_ESC2__", ic("escudo")).replace("__I_REL__", ic("relogio"))
          .replace("__I_DOC4__", ic("documento")).replace("__I_BUS__", ic("busca"))
          .replace("__I_FAI__", ic("faisca")))


# ==================================================================
# ÁREA DO MORADOR
# ==================================================================
AREA_MORADOR = topo_pagina(
    "Área do Morador",
    "Espaço reservado aos moradores cadastrados: financeiro detalhado, atas e comunicados.",
    "Área do Morador") + """
<section class="secao">
  <div class="container">
    <div id="gateMorador">
      <div class="gate">
        <span class="cadeado">__I_CAD2__</span>
        <h2>Acesso restrito</h2>
        <p>Informe o código de morador recebido da administração para acessar os conteúdos reservados.</p>
        <div class="form-campo"><label for="unidadeM">Bloco e unidade</label><input type="text" id="unidadeM" placeholder="Ex.: Bali · 101"></div>
        <div class="form-campo"><label for="codigoM">Código de acesso</label><input type="password" id="codigoM" placeholder="••••••••" autocomplete="off"></div>
        <button class="btn btn-coral btn-bloco" id="btnMorador" type="button">Entrar</button>
        <p class="gate-erro" id="erroMorador">Código inválido. Fale com a administração pelo WhatsApp (79) 98149-4415.</p>
        <p style="text-align:center;font-size:12.5px;color:var(--texto-fraco);margin-top:16px">Protótipo: use <strong>coral2026</strong> para visualizar.</p>
      </div>
      <div class="nota mt-40" style="max-width:640px;margin-left:auto;margin-right:auto">
        <strong>Sobre a segurança desta área.</strong> Neste protótipo a verificação é apenas demonstrativa e roda no navegador. Para uso real é necessário um serviço de autenticação no servidor, com cadastro individual por unidade.
      </div>
    </div>

    <div id="painelMorador" class="oculto">
      <span class="olho">Bem-vindo de volta</span>
      <h2>O que está disponível para você</h2>
      <p class="sub">Conteúdos reservados aos moradores cadastrados do Coral Village Residence.</p>
      <div class="grade g3 mt-40">
        <a class="card" href="transparencia.html"><span class="icone-caixa">__I_GRAF__</span><h3>Execução orçamentária</h3><p>Demonstrativo mensal detalhado, com despesas por categoria e saldo de caixa.</p></a>
        <a class="card" href="documentos.html"><span class="icone-caixa turq">__I_DOC5__</span><h3>Documentos completos</h3><p>Manual do proprietário, garantias, manutenção preventiva e plantas as-built.</p></a>
        <a class="card" href="coral-assist.html"><span class="icone-caixa">__I_FAI2__</span><h3>Coral Assist</h3><p>Assistente de IA com acesso ao acervo completo de documentos do condomínio.</p></a>
        <a class="card" href="https://dsccondominial.app.br/cobcondo/login" target="_blank" rel="noopener"><span class="icone-caixa turq">__I_CART2__</span><h3>Meus boletos</h3><p>Portal da garantidora DSC: 2ª via, histórico e declaração de quitação.</p></a>
        <a class="card" href="reservas.html"><span class="icone-caixa">__I_CAL2__</span><h3>Minhas reservas</h3><p>Regras, prazos e taxas. As reservas em si são feitas pelo app GRUVI.</p></a>
        <a class="card" href="governanca.html"><span class="icone-caixa turq">__I_PESS3__</span><h3>Atas e deliberações</h3><p>Histórico das assembleias e das decisões dos conselhos.</p></a>
      </div>
      <div class="nota mt-40"><strong>Próximas entregas previstas.</strong> Repositório de atas com busca, calendário de vencimentos contratuais, registro de ocorrências e chamados de manutenção, e escala da equipe operacional.</div>
    </div>
  </div>
</section>
"""

AREA_MORADOR = (AREA_MORADOR.replace("__I_CAD2__", ic("cadeado")).replace("__I_GRAF__", ic("grafico"))
                .replace("__I_DOC5__", ic("documento")).replace("__I_FAI2__", ic("faisca"))
                .replace("__I_CART2__", ic("cartao")).replace("__I_CAL2__", ic("calendario"))
                .replace("__I_PESS3__", ic("pessoas")))
