# -*- coding: utf-8 -*-
"""Páginas: início, o condomínio, estrutura & lazer."""
from build import ic, foto, topo_pagina

# ==================================================================
# INÍCIO
# ==================================================================
INDEX = """
<section class="hero">
  <div class="hero-bg">
    <picture>
      <source media="(max-width: 700px)" srcset="imagens/aerea-mobile.webp" type="image/webp">
      <source srcset="imagens/aerea.webp" type="image/webp">
      <img src="imagens/aerea.jpg" alt="Vista aérea do Coral Village Residence" fetchpriority="high">
    </picture>
  </div>
  <div class="container">
    <span class="selo">Portal oficial do condomínio</span>
    <h1>Bem-vindo ao portal do <em>Coral Village Residence</em></h1>
    <p>O canal oficial dos moradores: normas de convivência, documentos, reservas, canais de atendimento e informações da gestão — reunidos em um só lugar, sempre com base nos documentos oficiais do condomínio.</p>
    <div class="hero-acoes">
      <a href="entrar.html" class="btn btn-marinho">Entrar na área do morador</a>
      <a href="coral-assist.html" class="btn btn-coral">__FAISCA__ Perguntar ao Coral Assist</a>
      <a href="normas.html" class="btn btn-linha">Consultar as normas</a>
    </div>
  </div>
</section>

<div class="barra-numeros">
  <div class="container">
    <div class="caixa">
      <div class="item"><b>192</b><span>apartamentos</span></div>
      <div class="item"><b>3</b><span>blocos temáticos</span></div>
      <div class="item"><b>84–109</b><span>m² por unidade</span></div>
      <div class="item"><b>24h</b><span>portaria e monitoramento</span></div>
    </div>
  </div>
</div>

<!-- Coral Assist em destaque -->
<section class="secao">
  <div class="container">
    <div class="faixa-img">
      <div>
        <span class="olho">Novidade</span>
        <h2>Sua dúvida respondida na hora, com base nos documentos oficiais</h2>
        <p>O <strong>Coral Assist</strong> é o assistente de inteligência artificial do condomínio. Ele lê a convenção, o regimento interno, o manual do proprietário, as atas e os comunicados da gestão, e responde em linguagem simples — sempre indicando de qual documento veio a informação.</p>
        <ul class="regra-lista">
          <li><strong>Sem interpretação dúbia:</strong> toda resposta cita o artigo ou o documento de origem.</li>
          <li><strong>Disponível 24 horas:</strong> sem depender do grupo de WhatsApp ou da portaria.</li>
          <li><strong>Sempre atualizado:</strong> quando um documento muda, a base é reindexada.</li>
        </ul>
        <div class="hero-acoes" style="margin-top:26px">
          <a href="coral-assist.html" class="btn btn-coral">Conversar com o Coral Assist</a>
        </div>
      </div>
      <div class="midia" style="background:var(--marinho);padding:26px;display:flex;align-items:center">
        <div style="width:100%;display:flex;flex-direction:column;gap:12px">
          <div class="msg eu" style="align-self:flex-end;max-width:78%">Posso furar parede no domingo de manhã?</div>
          <div class="msg bot" style="max-width:88%">
            <p>Não. Obras e serviços com ruído são <strong>proibidos aos domingos e feriados</strong>.</p>
            <p>Os horários permitidos são de segunda a sexta, das 8h às 12h e das 14h às 18h, e aos sábados das 8h às 13h.</p>
            <span class="fonte">__DOC__ Regimento Interno · Reformas e Obras</span>
          </div>
        </div>
      </div>
    </div>
  </div>
</section>

<!-- Boas-vindas -->
<section class="secao secao-alt">
  <div class="container">
    <div class="faixa-img inverso">
      <div class="midia">__ENTRADA__</div>
      <div>
        <span class="olho">Bem-vindo ao Coral</span>
        <h2>O seu condomínio, organizado e transparente</h2>
        <p>O Coral Village Residence fica na Costa Paradiso, em Barra dos Coqueiros/SE. São 192 apartamentos em três blocos, com portaria 24 horas e áreas comuns de uso coletivo.</p>
        <p>Neste portal você encontra as normas de convivência, as regras de cada área comum, os documentos oficiais, os canais de atendimento e as informações da gestão do condomínio.</p>
        <a href="o-condominio.html" class="btn btn-contorno">Conheça o condomínio</a>
      </div>
    </div>
  </div>
</section>

<!-- Áreas comuns -->
<section class="secao">
  <div class="container centro">
    <span class="olho">Áreas comuns</span>
    <h2>Estrutura pensada para o bem viver</h2>
    <p class="sub">Cada espaço tem horário e regra própria. Toque no cartão para ver as condições de uso.</p>
    <div class="grade g4" style="text-align:left">
      __CARDS_AREAS__
    </div>
    <div class="mt-32"><a href="estrutura.html" class="btn btn-coral">Ver toda a estrutura &amp; lazer</a></div>
  </div>
</section>

<!-- Blocos -->
<section class="secao secao-alt">
  <div class="container centro">
    <span class="olho">Onde você mora</span>
    <h2>Três blocos: Bali, Capri e Maldivas</h2>
    <p class="sub">Os três blocos do condomínio, numerados como Blocos 1, 2 e 3 na convenção.</p>
    <div class="grade g3" style="text-align:left">
      __BLOCOS__
    </div>
  </div>
</section>

<!-- Acesso rápido -->
<section class="secao">
  <div class="container">
    <span class="olho">Acesso rápido</span>
    <h2>O que você precisa resolver hoje?</h2>
    <p class="sub">Os caminhos mais procurados por moradores, inquilinos e prestadores de serviço.</p>
    <div class="grade g3">
      <a href="portais.html" class="card"><span class="icone-caixa">__CARTAO__</span><h3>Boletos &amp; 2ª via</h3><p>Portal da garantidora DSC para emissão e consulta de cobranças.</p></a>
      <a href="portais.html" class="card"><span class="icone-caixa turq">__FERRAMENTA__</span><h3>Chamados da unidade</h3><p>Assistência técnica e garantias junto à construtora PRIMASA.</p></a>
      <a href="reservas.html" class="card"><span class="icone-caixa">__CALENDARIO__</span><h3>Reservar uma área</h3><p>Salão de festas, churrasqueira e car wash pelo app GRUVI.</p></a>
      <a href="normas.html" class="card"><span class="icone-caixa turq">__BALANCA__</span><h3>Normas de convivência</h3><p>Silêncio, obras, animais, garagem, piscina e coleta de lixo.</p></a>
      <a href="documentos.html" class="card"><span class="icone-caixa">__DOCUMENTO__</span><h3>Documentos &amp; plantas</h3><p>Manual do proprietário, garantias, manutenção e as-built.</p></a>
      <a href="contato.html" class="card"><span class="icone-caixa turq">__ZAP__</span><h3>Falar com alguém</h3><p>Portaria, administradora, sindicância e telefones de emergência.</p></a>
    </div>
  </div>
</section>

<!-- Gestão -->
<section class="secao secao-areia">
  <div class="container">
    <div class="grade g23" style="align-items:center">
      <div>
        <span class="olho">Governança</span>
        <h2>Uma gestão que presta contas</h2>
        <p class="sub" style="margin-bottom:24px">O Coral Village é administrado por síndico e subsíndico eleitos em assembleia, com o apoio de um Conselho Fiscal e de um Conselho Consultivo, cada um com três membros titulares. O mandato atual vai de 15/09/2025 a 15/09/2027.</p>
        <div class="hero-acoes" style="margin-top:0">
          <a href="governanca.html" class="btn btn-marinho">Conhecer a gestão</a>
          <a href="transparencia.html" class="btn btn-contorno">Ver transparência</a>
        </div>
      </div>
      <div class="pessoas" style="grid-template-columns:repeat(2,1fr)">
        <div class="pessoa">
          <div class="retrato">__SINDICO__</div>
          <span class="cargo coral">Síndico</span>
          <h3>Tarcísio Malta</h3>
          <p class="obs">2025–2027</p>
        </div>
        <div class="pessoa">
          <div class="retrato">__JOAO__</div>
          <span class="cargo">Subsíndico</span>
          <h3>João Cosme Sena Sá</h3>
          <p class="obs">2025–2027</p>
        </div>
      </div>
    </div>
  </div>
</section>

<section class="faixa-cta">
  <div class="container">
    <span class="olho claro">Precisa de ajuda?</span>
    <h2>Pergunte ao Coral Assist ou fale com a portaria</h2>
    <p>Antes de escrever no grupo, consulte o assistente: ele responde sobre normas, reservas, horários, garantias e procedimentos, sempre com base nos documentos oficiais do condomínio.</p>
    <div class="btn-grupo">
      <a href="coral-assist.html" class="btn btn-claro">Abrir o Coral Assist</a>
      <a href="https://wa.me/5579991058273" target="_blank" rel="noopener" class="btn btn-linha">WhatsApp da portaria</a>
    </div>
  </div>
</section>
"""

AREAS = [
    ("piscina", "Piscinas", "8h–23h", "Área aquática para toda a família. Segunda-feira fechada para tratamento.", "Proibido vidro e animais"),
    ("academia", "Academia", "24h", "Espaço fitness equipado, aberto a qualquer hora do dia.", "Proibido menores de 12 anos"),
    ("confraria", "Espaço gourmet", "Reservável", "Ambiente de confraternização com churrasqueira, para até 11 pessoas.", "8h às 22h"),
    ("espaco-mulher", "Espaço Mulher", "Reservável", "Espaço de estética e bem-estar das moradoras: massagem, lavagem, escovação e manicure.", "Sem taxa"),
    ("beach-tennis", "Beach tennis", "5h30–22h", "Quadra de areia cercada, de uso diário, ao lado do campinho.", "Todos os dias"),
    ("campinho", "Campinho", "5h30–22h", "Futebol society e atividades ao ar livre.", "Segunda em manutenção"),
    ("salao-festas", "Salão de festas", "Reservável", "O maior espaço de eventos do condomínio, para até 80 pessoas.", "Silêncio a partir das 22h"),
    ("car-wash", "Car wash", "Reservável", "Espaço com torneira e mangueira para lavar o carro, até 2 horas por reserva.", "Sem taxa"),
]

BLOCOS = [
    ("bloco-bali", "Bali", "Bloco 1"),
    ("bloco-capri", "Capri", "Bloco 2"),
    ("bloco-maldivas", "Maldivas", "Bloco 3"),
]


def _cards_areas():
    out = []
    for img, nome, selo, txt, tag in AREAS:
        out.append(
            f'<article class="card-foto">\n'
            f'  <div class="foto"><span class="selo-canto">{selo}</span>{foto(img, nome)}</div>\n'
            f'  <div class="corpo"><h3>{nome}</h3><p>{txt}</p><span class="tag tag-agua">{tag}</span></div>\n'
            f'</article>'
        )
    return "\n      ".join(out)


def _blocos():
    out = []
    for img, nome, num in BLOCOS:
        out.append(
            f'<div class="card bloco-card">\n'
            f'  <div class="capa">{foto(img, "Bloco " + nome)}</div>\n'
            f'  <div class="corpo" style="text-align:center"><h3>{nome}</h3><span class="num">{num}</span></div>\n'
            f'</div>'
        )
    return "\n      ".join(out)


INDEX = (INDEX
         .replace("__FAISCA__", ic("faisca"))
         .replace("__DOC__", ic("documento"))
         .replace("__CARTAO__", ic("cartao"))
         .replace("__FERRAMENTA__", ic("ferramenta"))
         .replace("__CALENDARIO__", ic("calendario"))
         .replace("__BALANCA__", ic("balanca"))
         .replace("__DOCUMENTO__", ic("documento"))
         .replace("__ZAP__", ic("zap"))
         .replace("__ENTRADA__", foto("entrada", "Entrada principal e portaria do Coral Village Residence"))
         .replace("__SINDICO__", foto("gestao/sindico", "Tarcísio Rosa Malta, síndico"))
         .replace("__JOAO__", foto("gestao/joao", "João Cosme Sena Sá, subsíndico"))
         .replace("__CARDS_AREAS__", _cards_areas())
         .replace("__BLOCOS__", _blocos()))


# ==================================================================
# O CONDOMÍNIO
# ==================================================================
CONDOMINIO = topo_pagina(
    "O Condomínio",
    "Um refúgio litorâneo em Barra dos Coqueiros, na Costa Paradiso sergipana.",
    "O Condomínio", "aerea") + """
<section class="secao">
  <div class="container">
    <div class="grade g23" style="align-items:start">
      <div>
        <span class="olho">Identidade</span>
        <h2>Um condomínio residencial na Costa Paradiso</h2>
        <p class="sub">O Coral Village Residence é um condomínio residencial situado na Costa Paradiso, em Barra dos Coqueiros/SE, com 192 apartamentos distribuídos em três blocos e áreas comuns de lazer de uso coletivo.</p>
        <p style="color:var(--texto-suave)">Os três blocos levam os nomes Bali, Capri e Maldivas (Blocos 1, 2 e 3 na convenção). A gestão é conduzida por síndico e subsíndico eleitos em assembleia, com apoio de conselhos fiscal e consultivo.</p>
      </div>
      <div class="card card-borda">
        <h3>Ficha do empreendimento</h3>
        <ul class="regra-lista mt-8">
          <li><strong>Nome:</strong> Coral Village Residence</li>
          <li><strong>CNPJ:</strong> 63.656.388/0001-01</li>
          <li><strong>Endereço:</strong> Alameda Barra Village, 163</li>
          <li><strong>Bairro:</strong> Costa Paradiso</li>
          <li><strong>Cidade:</strong> Barra dos Coqueiros / SE</li>
          <li><strong>CEP:</strong> 49141-058</li>
          <li><strong>Unidades:</strong> 192 apartamentos</li>
          <li><strong>Blocos:</strong> 3 (Bali, Capri e Maldivas)</li>
        </ul>
      </div>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container centro">
    <span class="olho">Os três blocos</span>
    <h2>Cada bloco carrega a identidade de um paraíso</h2>
    <p class="sub">Bali, Capri e Maldivas abrigam as 192 unidades do condomínio.</p>
    <div class="grade g3" style="text-align:left">
      __BLOCOS__
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Tipologias</span>
    <h2 class="centro">Plantas e metragens</h2>
    <p class="sub centro">Unidades de aproximadamente 84 m² a 109 m². As unidades térreas têm metragem maior, por incluírem área externa.</p>
    <div class="tabela-wrap">
      <table class="dados">
        <thead><tr><th>Tipo</th><th>Posição</th><th class="num">Área total</th><th class="num">Fração ideal</th></tr></thead>
        <tbody>
          <tr><td><strong>Tipo 1</strong></td><td>Térreo</td><td class="num">109,37 m²</td><td class="num">0,006310</td></tr>
          <tr><td><strong>Tipo 1</strong></td><td>Pavimento tipo</td><td class="num">104,90 m²</td><td class="num">0,006052</td></tr>
          <tr><td><strong>Tipo 2</strong></td><td>Térreo</td><td class="num">91,37 m²</td><td class="num">0,005272</td></tr>
          <tr><td><strong>Tipo 2</strong></td><td>Pavimento tipo</td><td class="num">84,62 m²</td><td class="num">0,004883</td></tr>
          <tr><td><strong>Tipo 3</strong></td><td>Térreo</td><td class="num">95,22 m²</td><td class="num">0,005494</td></tr>
          <tr><td><strong>Tipo 3</strong></td><td>Pavimento tipo</td><td class="num">83,78 m²</td><td class="num">0,004834</td></tr>
          <tr><td><strong>Tipo 4</strong> · Capri</td><td>Térreo</td><td class="num">97,21 m²</td><td class="num">0,005609</td></tr>
          <tr><td><strong>Tipo 4</strong> · Capri</td><td>Pavimento tipo</td><td class="num">84,96 m²</td><td class="num">0,004902</td></tr>
        </tbody>
      </table>
    </div>
    <p class="nota mt-24">A <strong>fração ideal</strong> é a participação de cada unidade no todo do condomínio. Ela define o peso do voto em assembleia e o rateio de despesas extraordinárias.</p>

    <h2 class="centro mt-52">Plantas humanizadas</h2>
    <p class="sub centro">Exemplos de distribuição interna das unidades.</p>
    <div class="grade g3">
      <article class="card-foto"><div class="foto" style="aspect-ratio:1/1;background:#fff">__P1__</div><div class="corpo"><h3>Tipo 01 — Térreo</h3><p>85,05 m² · Blocos Bali e Maldivas (colunas 2 e 3)</p></div></article>
      <article class="card-foto"><div class="foto" style="aspect-ratio:1/1;background:#fff">__P3__</div><div class="corpo"><h3>Tipo 03 — Térreo</h3><p>86,59 m² · Bali e Maldivas (colunas 1 e 8) · Capri (coluna 8)</p></div></article>
      <article class="card-foto"><div class="foto" style="aspect-ratio:1/1;background:#fff">__P4__</div><div class="corpo"><h3>Tipo 04 — Superior</h3><p>Bloco Capri · pavimento tipo</p></div></article>
    </div>
    <p class="nota mt-24">As metragens e distribuições variam conforme o bloco e a coluna. As plantas completas de arquitetura e de cadastro (as-built) estão disponíveis em <a href="documentos.html">Documentos</a>.</p>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container centro">
    <span class="olho">Diferenciais</span>
    <h2>O que torna o Coral Village um endereço único</h2>
    <div class="grade g3 mt-40" style="text-align:left">
      <div class="card"><span class="icone-caixa turq">__PISCINA__</span><h3>Conceito resort</h3><p>Piscinas, campinho, beach tennis e áreas verdes integradas ao dia a dia.</p></div>
      <div class="card"><span class="icone-caixa">__CASA__</span><h3>Blocos temáticos</h3><p>192 unidades distribuídas em Bali, Capri e Maldivas.</p></div>
      <div class="card"><span class="icone-caixa turq">__HALTER__</span><h3>Academia 24 horas</h3><p>Espaço fitness equipado, disponível a qualquer momento.</p></div>
      <div class="card"><span class="icone-caixa">__CARRINHO__</span><h3>Minimercado autônomo</h3><p>Loja de conveniência interna Home Market, aberta 24 horas.</p></div>
      <div class="card"><span class="icone-caixa turq">__CAMERA__</span><h3>Segurança e CFTV</h3><p>Circuito fechado de câmeras e monitoramento contínuo da área comum.</p></div>
      <div class="card"><span class="icone-caixa">__PESSOAS__</span><h3>Gestão profissionalizada</h3><p>Síndico, subsíndico, dois conselhos e supervisor próprio.</p></div>
    </div>
  </div>
</section>
"""

CONDOMINIO = (CONDOMINIO
              .replace("__BLOCOS__", _blocos())
              .replace("__P1__", foto("planta-tipo01", "Planta humanizada Tipo 01"))
              .replace("__P3__", foto("planta-tipo03", "Planta humanizada Tipo 03"))
              .replace("__P4__", foto("planta-tipo04", "Planta humanizada Tipo 04"))
              .replace("__PISCINA__", ic("piscina"))
              .replace("__CASA__", ic("casa"))
              .replace("__HALTER__", ic("halter"))
              .replace("__CARRINHO__", ic("carrinho"))
              .replace("__CAMERA__", ic("camera"))
              .replace("__PESSOAS__", ic("pessoas")))


# ==================================================================
# ESTRUTURA & LAZER
# ==================================================================
ESTRUTURA = topo_pagina(
    "Estrutura &amp; Lazer",
    "Conheça cada área comum do condomínio, com horários, capacidade e regras de uso.",
    "Estrutura &amp; Lazer", "lazer-aereo") + """
<section class="secao">
  <div class="container">
    <span class="olho">Áreas de lazer</span>
    <h2 class="centro">Espaços reais do Coral Village</h2>
    <p class="sub centro">Cada área tem horário próprio e regras específicas. Leia antes de usar — evita multa e desentendimento.</p>
    <div class="grade g3 mt-40">

      <article class="card-foto">
        <div class="foto"><span class="selo-canto coral">8h – 23h</span>__F_PISCINA__</div>
        <div class="corpo">
          <h3>Piscinas</h3>
          <p>Área aquática para toda a família, ao lado do campinho e da quadra de beach tennis.</p>
          <ul class="regra-lista">
            <li>Terça a domingo, das <strong>8h às 23h</strong>. Segunda fechada para tratamento (se for feriado, a limpeza passa para o próximo dia útil).</li>
            <li>Visitantes/hóspedes: até 5 por apartamento, com identificação prévia na portaria.</li>
            <li>Menores de 12 anos somente acompanhados.</li>
            <li><strong>Proibido vidro</strong> (copos, garrafas, taças) — sujeito a multa.</li>
            <li>Proibido som, animais, alimentos, mobiliário e churrasqueira móvel.</li>
            <li>Não circule pelo condomínio de biquíni, sunga ou sem camisa.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto coral">24 horas</span>__F_ACADEMIA__</div>
        <div class="corpo">
          <h3>Academia</h3>
          <p>Espaço fitness equipado, aberto todos os dias, o dia inteiro.</p>
          <ul class="regra-lista">
            <li>Funcionamento <strong>24 horas</strong>.</li>
            <li>Proibido o acesso de menores de 12 anos.</li>
            <li>De 12 a 16 anos, somente acompanhados de responsável.</li>
            <li>Proibida a entrada de animais.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">Reservável</span>__F_CONFRARIA__</div>
        <div class="corpo">
          <h3>Espaço gourmet &amp; churrasqueira</h3>
          <p>Ambiente de confraternização com churrasqueira, para encontros menores.</p>
          <ul class="regra-lista">
            <li>Funcionamento das <strong>8h às 22h</strong>.</li>
            <li>Capacidade para <strong>11 pessoas</strong>.</li>
            <li>Reserva de 5 a 60 dias de antecedência.</li>
            <li>Reserva sem taxa.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">Reservável</span>__F_FESTA__</div>
        <div class="corpo">
          <h3>Salão de festas</h3>
          <p>O maior espaço de eventos do condomínio, para aniversários e confraternizações.</p>
          <ul class="regra-lista">
            <li>Capacidade para <strong>80 pessoas</strong>.</li>
            <li>Reserva de 24 horas a 90 dias de antecedência.</li>
            <li>Taxa de 20% da taxa condominial ordinária.</li>
            <li><strong>Silêncio a partir das 22h.</strong></li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">5h30 – 22h</span>__F_CAMPINHO__</div>
        <div class="corpo">
          <h3>Campinho</h3>
          <p>Área esportiva para futebol society e atividades ao ar livre.</p>
          <ul class="regra-lista">
            <li>Funcionamento das <strong>5h30 às 22h</strong>.</li>
            <li>Uso obrigatório de chuteira apropriada.</li>
            <li>Segunda-feira interditado para manutenção.</li>
            <li>Proibida a entrada de animais.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">Reservável</span>__F_MULHER__</div>
        <div class="corpo">
          <h3>Espaço Mulher</h3>
          <p>Ambiente de estética e bem-estar exclusivo das moradoras, com cadeira de massagem, lavagem de cabelo, escovação e espaço para manicure.</p>
          <ul class="regra-lista">
            <li>Uso <strong>exclusivo das moradoras</strong>, mediante reserva no aplicativo.</li>
            <li>Seg a sex das <strong>8h às 17h</strong>; sábados e domingos das <strong>8h às 14h</strong>.</li>
            <li>Reserva com <strong>48h de antecedência</strong>, mínimo de 3h por uso.</li>
            <li>Reserva <strong>sem taxa</strong> · chave retirada na portaria.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">5h30 – 22h</span>__G_BEACH__</div>
        <div class="corpo">
          <h3>Quadra de beach tennis</h3>
          <p>Quadra de areia cercada, ao lado do campinho.</p>
          <ul class="regra-lista">
            <li>Funcionamento das <strong>5h30 às 22h</strong>, todos os dias.</li>
            <li>Uso livre, <strong>sem reserva</strong>; até 8 pessoas.</li>
            <li>Uso exclusivo (ter a qui 16h às 21h30, sáb 8h às 12h): agendar na portaria com 24h.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto">Reservável</span>__G_CARWASH__</div>
        <div class="corpo">
          <h3>Car wash</h3>
          <p>Espaço com torneira e mangueira para lavar o carro.</p>
          <ul class="regra-lista">
            <li>Reserva com <strong>48h de antecedência</strong>.</li>
            <li>Uso de até <strong>2 horas</strong>, um veículo por vez.</li>
            <li>Reserva <strong>sem taxa</strong>.</li>
          </ul>
        </div>
      </article>

      <article class="card-foto">
        <div class="foto"><span class="selo-canto coral">24 horas</span>__G_MERCADO__</div>
        <div class="corpo">
          <h3>Minimercado autônomo</h3>
          <p>Loja de conveniência operada pela Home Market, ao lado do Espaço Mulher.</p>
          <ul class="regra-lista">
            <li>Aberto <strong>24 horas</strong>, com pagamento no próprio terminal.</li>
          </ul>
        </div>
      </article>

    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Galeria</span>
    <h2 class="centro">Outros cantos do condomínio</h2>
    <div class="grade g3 mt-40">
      <article class="card-foto"><div class="foto">__G_JOGOS__</div><div class="corpo"><h3>Sala de jogos</h3><p>Pebolim e aero hockey ao lado do espaço gourmet.</p></div></article>
      <article class="card-foto"><div class="foto">__G_JARDINS__</div><div class="corpo"><h3>Jardins</h3><p>Caminhos, palmeiras e pergolado com bancos entre os blocos.</p></div></article>
      <article class="card-foto"><div class="foto">__G_PERGOLADO__</div><div class="corpo"><h3>Pergolado</h3><p>Área de convivência com bancos e paisagismo.</p></div></article>
      <article class="card-foto"><div class="foto">__G_EXTERNA__</div><div class="corpo"><h3>Área externa do salão</h3><p>Gramado com balanço junto ao salão de festas.</p></div></article>
      <article class="card-foto"><div class="foto"><span class="selo-canto coral">24 horas</span>__G_ENTRADA__</div><div class="corpo"><h3>Entrada e portaria</h3><p>Acesso principal pela Alameda Barra Village, 163, com portaria 24 horas.</p></div></article>
      <article class="card-foto"><div class="foto">__G_ESTACIONAMENTO__</div><div class="corpo"><h3>Estacionamento</h3><p>Vagas em piso drenante e bicicletário junto às quadras.</p></div></article>
      <article class="card-foto"><div class="foto"><span class="selo-canto">Reservável</span>__G_SALAO__</div><div class="corpo"><h3>Salão de festas por fora</h3><p>Prédio do salão, ao lado do pergolado e do gramado com balanço.</p></div></article>
      <article class="card-foto"><div class="foto">__G_MASSAGEM__</div><div class="corpo"><h3>Sala de massagem</h3><p>Ambiente reservado dentro do Espaço Mulher.</p></div></article>
      <article class="card-foto"><div class="foto"><span class="selo-canto coral">24 horas</span>__G_MUSCULACAO__</div><div class="corpo"><h3>Musculação</h3><p>Estação de musculação, halteres e bolas de pilates na academia.</p></div></article>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Mais comodidades</span>
    <h2 class="centro">Serviços que completam o dia a dia</h2>
    <div class="grade g3 mt-40">
      <div class="card"><span class="icone-caixa">__I_CAMERA__</span><h3>Segurança &amp; CFTV</h3><p>Circuito fechado de câmeras cobrindo as áreas comuns, com portaria 24 horas.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_CASA__</span><h3>Elevadores</h3><p>Presentes nos três blocos, com contrato de manutenção preventiva mensal.</p></div>
      <div class="card"><span class="icone-caixa">__I_ARVORE__</span><h3>Áreas verdes</h3><p>Paisagismo com manutenção contínua em todo o perímetro do condomínio.</p></div>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Resumo</span>
    <h2 class="centro">Horários de funcionamento</h2>
    <p class="sub centro">Guarde esta tabela: ela responde a maior parte das dúvidas do grupo.</p>
    <div class="tabela-wrap mt-40">
      <table class="dados">
        <thead><tr><th>Área</th><th>Funcionamento</th><th>Capacidade</th><th>Observação</th></tr></thead>
        <tbody>
          <tr><td><strong>Piscinas</strong></td><td>Ter a dom · 8h às 23h</td><td>—</td><td>Segunda fechada para tratamento e limpeza</td></tr>
          <tr><td><strong>Academia</strong></td><td>24 horas</td><td>—</td><td>Proibido menores de 12 anos</td></tr>
          <tr><td><strong>Campinho</strong></td><td>5h30 às 22h</td><td>—</td><td>Uso com chuteira · segunda interditado</td></tr>
          <tr><td><strong>Beach tennis</strong></td><td>5h30 às 22h</td><td>—</td><td>Uso diário, sem interdição fixa</td></tr>
          <tr><td><strong>Churrasqueira</strong></td><td>8h às 22h</td><td>11 pessoas</td><td>Reserva de 5 a 60 dias · sem taxa</td></tr>
          <tr><td><strong>Salão de festas</strong></td><td>Sob reserva</td><td>80 pessoas</td><td>Reserva de 24h a 90 dias · taxa de 20% · silêncio às 22h</td></tr>
          <tr><td><strong>Car wash</strong></td><td>Sob reserva</td><td>1 veículo</td><td>Antecedência de 48h · uso de até 2h · sem taxa</td></tr>
          <tr><td><strong>Minimercado</strong></td><td>24 horas</td><td>—</td><td>Home Market · autônomo, ao lado do Espaço Mulher</td></tr>
          <tr><td><strong>Espaço Mulher</strong></td><td>Seg a sex 8h–17h · sáb e dom 8h–14h</td><td>—</td><td>Reserva com 48h · mín. 3h · sem taxa · chave na portaria</td></tr>
        </tbody>
      </table>
    </div>
    <p class="nota mt-24">Entre as áreas reserváveis, apenas o <strong>salão de festas</strong> tem taxa (calculada sobre a taxa condominial ordinária); as demais são gratuitas. As regras completas estão no <a href="normas.html">Regimento Interno</a>; para reservar, veja <a href="reservas.html">Reservas de áreas</a>.</p>
  </div>
</section>
"""

ESTRUTURA = (ESTRUTURA
             .replace("__F_PISCINA__", foto("piscina", "Deck e piscina do Coral Village"))
             .replace("__F_ACADEMIA__", foto("academia", "Academia do Coral Village"))
             .replace("__F_CONFRARIA__", foto("confraria", "Espaço gourmet e churrasqueira"))
             .replace("__F_FESTA__", foto("salao-festas", "Salão de festas do Coral Village"))
             .replace("__G_JOGOS__", foto("sala-jogos", "Sala de jogos com pebolim e aero hockey", extra='loading="lazy"'))
             .replace("__G_BEACH__", foto("beach-tennis", "Quadra de beach tennis", extra='loading="lazy"'))
             .replace("__G_MERCADO__", foto("minimercado", "Minimercado autônomo Home Market", extra='loading="lazy"'))
             .replace("__G_JARDINS__", foto("jardins", "Jardins entre os blocos", extra='loading="lazy"'))
             .replace("__G_PERGOLADO__", foto("pergolado", "Pergolado com bancos", extra='loading="lazy"'))
             .replace("__G_EXTERNA__", foto("area-externa-salao", "Área externa do salão de festas", extra='loading="lazy"'))
             .replace("__G_CARWASH__", foto("car-wash", "Car wash do Coral Village", extra='loading="lazy"'))
             .replace("__G_ENTRADA__", foto("entrada", "Entrada principal e portaria", extra='loading="lazy"'))
             .replace("__G_ESTACIONAMENTO__", foto("estacionamento", "Estacionamento e bicicletário", extra='loading="lazy"'))
             .replace("__G_SALAO__", foto("salao-fachada", "Prédio do salão de festas", extra='loading="lazy"'))
             .replace("__G_MASSAGEM__", foto("espaco-mulher-massagem", "Sala de massagem do Espaço Mulher", extra='loading="lazy"'))
             .replace("__G_MUSCULACAO__", foto("academia-musculacao", "Área de musculação da academia", extra='loading="lazy"'))
             .replace("__F_CAMPINHO__", foto("campinho", "Campinho society do Coral Village"))
             .replace("__F_MULHER__", foto("espaco-mulher", "Espaço Mulher"))
             .replace("__I_CAMERA__", ic("camera"))
             .replace("__I_CASA__", ic("casa"))
             .replace("__I_ARVORE__", ic("arvore")))
