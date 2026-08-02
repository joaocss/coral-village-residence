# -*- coding: utf-8 -*-
"""Páginas: normas, reservas, guia do morador, documentos."""
from build import ic, topo_pagina

# ==================================================================
# NORMAS DE CONVIVÊNCIA
# ==================================================================
BLOCOS_NORMA = [
    ("silencio", "Horário de silêncio", [
        "<strong>Dias úteis:</strong> das 22h às 7h.",
        "<strong>Sábados, domingos e feriados:</strong> das 22h às 9h.",
        "Som alto que incomode o vizinho deve ser comunicado à portaria, que interfona a unidade.",
        "Persistindo, trata-se de infração legal, passível de acionamento da Polícia Militar (190).",
    ]),
    ("martelo", "Obras e reformas", [
        "<strong>Segunda a sexta:</strong> das 8h às 12h e das 14h às 18h.",
        "<strong>Sábados:</strong> das 8h às 13h.",
        "<strong>Domingos e feriados:</strong> proibido.",
        "Alterações estruturais exigem a apresentação de <strong>ART ou RRT</strong>.",
        "Comunique a obra previamente pelo e-mail condominiocoralvillage@gmail.com.",
    ]),
    ("pata", "Animais de estimação", [
        "Permitidos nas unidades.",
        "Nas áreas comuns: obrigatório <strong>coleira e guia curta</strong>.",
        "Proibidos nas áreas de lazer (piscina, salão, churrasqueira, campinho e academia).",
        "Raças consideradas perigosas: uso obrigatório de <strong>focinheira</strong>.",
        "O tutor deve recolher as fezes do animal.",
    ]),
    ("carro", "Garagem e estacionamento", [
        "Uso exclusivo da vaga vinculada à unidade.",
        "<strong>Proibido</strong> alugar ou ceder a vaga a não residentes.",
        "Vagas de visitantes por ordem de chegada, sem reserva.",
        "Proibido lavar veículos ou fazer reparos na garagem — utilize o car wash.",
    ]),
    ("piscina", "Piscina", [
        "Funcionamento de terça a domingo, das 8h às 23h. Segunda fechada para tratamento.",
        "Menores de 12 anos somente acompanhados.",
        "<strong>Proibido vidro</strong> de qualquer tipo na área da piscina — sujeito a multa.",
        "Proibido som, alimentos, bebidas, mobiliário e churrasqueira móvel.",
        "Não circule pelo condomínio de biquíni, sunga ou sem camisa.",
    ]),
    ("lixo", "Coleta de lixo", [
        "<strong>Segunda a sexta:</strong> manhã das 6h às 10h e tarde das 14h às 15h30 (horário operacional da coleta).",
        "Acondicione o lixo em sacos plásticos fechados nas lixeiras designadas nos corredores.",
        "Proibido deixar sacos no corredor fora do horário de coleta.",
    ]),
    ("halter", "Demais áreas comuns", [
        "<strong>Academia:</strong> proibido menores de 12 anos; de 12 a 16 anos, acompanhados.",
        "<strong>Campinho:</strong> das 5h30 às 22h, uso com chuteira; segunda interditado.",
        "<strong>Beach tennis:</strong> das 5h30 às 22h, todos os dias.",
        "<strong>Salão de festas:</strong> silêncio a partir das 22h.",
    ]),
    ("casa", "Unidade e fachada", [
        "Rede de proteção: obrigatoriamente na cor <strong>preta</strong>.",
        "Película (fumê) liberada em portas e janelas.",
        "Cortina de vidro: somente vidros <strong>transparentes</strong>.",
        "Voltagem do chuveiro: <strong>220v</strong>.",
        "<strong>Proibido</strong> atirar comida, bitucas ou objetos pelas janelas e sacadas.",
    ]),
]


def _cards_normas():
    out = []
    for icone, titulo, itens in BLOCOS_NORMA:
        lis = "\n            ".join(f"<li>{i}</li>" for i in itens)
        out.append(
            f'      <div class="card card-borda" data-busca="{titulo.lower()} {" ".join(itens).lower()}">\n'
            f'        <span class="icone-caixa">{ic(icone)}</span>\n'
            f'        <h3>{titulo}</h3>\n'
            f'        <ul class="regra-lista mt-8">\n            {lis}\n        </ul>\n'
            f'      </div>'
        )
    return "\n".join(out)


NORMAS = topo_pagina(
    "Normas de Convivência",
    "Orientações para moradores, inquilinos, visitantes e prestadores de serviço.",
    "Normas") + """
<section class="secao">
  <div class="container">
    <div class="busca">
      __BUSCA_IC__
      <input type="search" id="buscaNormas" placeholder="Buscar em todas as normas (ex.: furadeira, cachorro, vidro)" aria-label="Buscar normas">
    </div>
    <div class="grade g2" id="listaNormas">
__CARDS__
    </div>
    <p class="sem-resultado" id="semResultado">Nenhuma norma encontrada. Tente outra palavra ou pergunte ao <a href="coral-assist.html">Coral Assist</a>.</p>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Penalidades</span>
    <h2>O que acontece quando uma regra é descumprida</h2>
    <p class="sub">O procedimento está previsto no Regimento Interno e segue a gradação abaixo.</p>
    <div class="grade g3">
      <div class="card"><span class="icone-caixa mar">__I_DOC__</span><h3>1. Advertência</h3><p>Comunicação por escrito ao responsável pela unidade, registrando a ocorrência.</p></div>
      <div class="card"><span class="icone-caixa">__I_BAL__</span><h3>2. Multa</h3><p>Em caso de reincidência, multa de <strong>50% a 400%</strong> da cota condominial, conforme a gravidade.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_PESS__</span><h3>3. Recurso</h3><p>O morador pode recorrer. O <strong>Conselho Consultivo</strong> tem 10 dias úteis para julgar.</p></div>
    </div>
    <div class="nota alerta mt-32">
      <strong>Inadimplência.</strong> O atraso no pagamento da taxa condominial gera multa de 2%, juros de 1% ao mês e correção monetária pelo IPCA. Após 30 dias, incidem ainda 20% de honorários de cobrança.
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <div class="nota">
      <strong>Prestadores de serviço:</strong> respeitem os horários de obras e de coleta, apresentem ART/RRT quando exigido e sigam as orientações da portaria no acesso ao condomínio. Dúvidas podem ser encaminhadas pela página de <a href="contato.html">Contato</a>.
    </div>
    <div class="nota coral mt-16">
      <strong>Esta página é um resumo.</strong> O texto integral das regras está na Convenção de Condomínio (aprovada em 15/09/2025) e no Regimento Interno (aprovado em 25/11/2025), disponíveis no aplicativo GRUVI. Em caso de divergência, prevalece o documento oficial.
    </div>
  </div>
</section>
"""

NORMAS = (NORMAS
          .replace("__BUSCA_IC__", ic("busca"))
          .replace("__CARDS__", _cards_normas())
          .replace("__I_DOC__", ic("documento"))
          .replace("__I_BAL__", ic("balanca"))
          .replace("__I_PESS__", ic("pessoas")))


# ==================================================================
# RESERVAS
# ==================================================================
RESERVAS = topo_pagina(
    "Reservas de Áreas",
    "Prazos, taxas e condições para reservar as áreas comuns do condomínio.",
    "Reservas") + """
<section class="secao">
  <div class="container">
    <span class="olho">Como funciona</span>
    <h2>Três passos para reservar</h2>
    <p class="sub">Todas as reservas são feitas pelo aplicativo oficial do condomínio.</p>
    <div class="grade g3">
      <div class="card"><span class="icone-caixa">__I1__</span><h3>1. Baixe o GRUVI</h3><p>Procure por <strong>"Gruvi"</strong> na App Store ou na Play Store e instale o aplicativo.</p></div>
      <div class="card"><span class="icone-caixa turq">__I2__</span><h3>2. Atualize o cadastro</h3><p>Envie seus dados à administradora Excelência pelo WhatsApp <a href="https://wa.me/5579981494415" target="_blank" rel="noopener">(79) 98149-4415</a> para liberar o acesso.</p></div>
      <div class="card"><span class="icone-caixa">__I3__</span><h3>3. Escolha data e área</h3><p>Reserve salão, churrasqueira, car wash, Espaço Mulher e agende mudanças diretamente no app.</p></div>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Áreas reserváveis</span>
    <h2 class="centro">Prazos, capacidade e taxas</h2>
    <div class="grade g3 mt-40">

      <div class="card">
        <span class="icone-caixa">__I_FESTA__</span>
        <h3>Salão de festas</h3>
        <p>O maior espaço de eventos do condomínio.</p>
        <ul class="regra-lista mt-8">
          <li><strong>Capacidade:</strong> 80 pessoas</li>
          <li><strong>Antecedência:</strong> de 24 horas a 90 dias</li>
          <li><strong>Taxa:</strong> 20% da taxa condominial</li>
          <li><strong>Silêncio:</strong> a partir das 22h</li>
        </ul>
      </div>

      <div class="card">
        <span class="icone-caixa">__I_FOGO__</span>
        <h3>Churrasqueira</h3>
        <p>Espaço gourmet para encontros menores.</p>
        <ul class="regra-lista mt-8">
          <li><strong>Capacidade:</strong> 11 pessoas</li>
          <li><strong>Antecedência:</strong> de 5 a 60 dias</li>
          <li><strong>Taxa:</strong> sem taxa de reserva</li>
          <li><strong>Horário:</strong> das 9h às 22h</li>
        </ul>
      </div>

      <div class="card">
        <span class="icone-caixa">__I_CARRO__</span>
        <h3>Car wash</h3>
        <p>Área dedicada à lavagem de veículos.</p>
        <ul class="regra-lista mt-8">
          <li><strong>Capacidade:</strong> 1 veículo por reserva</li>
          <li><strong>Antecedência:</strong> 48 horas</li>
          <li><strong>Taxa:</strong> sem taxa de reserva</li>
          <li><strong>Duração:</strong> até 2 horas</li>
        </ul>
      </div>

      <div class="card">
        <span class="icone-caixa">__I_MULHER__</span>
        <h3>Espaço Mulher</h3>
        <p>Estética e bem-estar, exclusivo das moradoras.</p>
        <ul class="regra-lista mt-8">
          <li><strong>Uso:</strong> mínimo de 3 horas por reserva</li>
          <li><strong>Antecedência:</strong> 48 horas</li>
          <li><strong>Taxa:</strong> sem taxa de reserva</li>
          <li><strong>Horário:</strong> seg a sex 8h–17h · sáb e dom 8h–14h</li>
        </ul>
      </div>

    </div>

    <h2 class="centro mt-52">Resumo dos prazos e valores</h2>
    <div class="tabela-wrap mt-24">
      <table class="dados">
        <thead><tr><th>Área</th><th>Antecedência mínima</th><th>Antecedência máxima</th><th class="num">Taxa</th><th>Observação</th></tr></thead>
        <tbody>
          <tr><td><strong>Salão de festas</strong></td><td>24 horas</td><td>90 dias</td><td class="num">20%</td><td>Até 80 pessoas · silêncio às 22h</td></tr>
          <tr><td><strong>Churrasqueira</strong></td><td>5 dias</td><td>60 dias</td><td class="num">Grátis</td><td>Até 11 pessoas · 9h às 22h</td></tr>
          <tr><td><strong>Car wash</strong></td><td>48 horas</td><td>—</td><td class="num">Grátis</td><td>Uso de até 2 horas</td></tr>
          <tr><td><strong>Espaço Mulher</strong></td><td>48 horas</td><td>—</td><td class="num">Grátis</td><td>Mín. 3h · seg a sex 8h–17h, sáb e dom 8h–14h · chave na portaria</td></tr>
          <tr><td><strong>Mudança</strong></td><td>Conforme app</td><td>—</td><td class="num">—</td><td>Agendamento obrigatório pelo GRUVI</td></tr>
        </tbody>
      </table>
    </div>
    <p class="nota mt-24">Apenas o <strong>salão de festas</strong> tem taxa de reserva (um percentual da taxa condominial ordinária, lançado no boleto do mês seguinte). As demais áreas são <strong>gratuitas</strong>.</p>
  </div>
</section>

<section class="secao">
  <div class="container">
    <div class="grade g2">
      <div class="card card-borda">
        <h3>Regras gerais de reserva</h3>
        <ul class="regra-lista mt-8">
          <li>A reserva é vinculada à unidade e ao morador responsável.</li>
          <li>Unidades inadimplentes não podem reservar áreas comuns.</li>
          <li>O responsável pela reserva responde por danos causados ao espaço.</li>
          <li>O espaço deve ser devolvido limpo e organizado.</li>
          <li>Animais não são permitidos nas áreas reserváveis.</li>
        </ul>
      </div>
      <div class="card card-borda">
        <h3>Cancelamento e conflito de datas</h3>
        <ul class="regra-lista mt-8">
          <li>As datas são atribuídas por ordem de solicitação no aplicativo.</li>
          <li>Cancelamentos devem ser feitos pelo próprio GRUVI.</li>
          <li>Em caso de indisponibilidade do sistema, procure a administração.</li>
          <li>Dúvidas sobre uma reserva específica: <a href="contato.html">fale com a administração</a>.</li>
        </ul>
      </div>
    </div>
  </div>
</section>
"""

RESERVAS = (RESERVAS
            .replace("__I1__", ic("chat")).replace("__I2__", ic("pessoas")).replace("__I3__", ic("calendario"))
            .replace("__I_FESTA__", ic("festa")).replace("__I_FOGO__", ic("fogo")).replace("__I_CARRO__", ic("carro"))
            .replace("__I_MULHER__", ic("faisca")))


# ==================================================================
# GUIA DO MORADOR
# ==================================================================
FAQ = [
    ("Quanto custa e quando vence a taxa de condomínio?",
     "<p>A taxa condominial ordinária é de <strong>R$ 395,00</strong>, com vencimento todo dia <strong>10</strong>. Pagando até o vencimento, é esse o valor; após a data, incidem juros e multa por atraso, cobrados pela garantidora <strong>DSC</strong>.</p>"
     "<p>A taxa extra em vigor é parcelada em <strong>15x de R$ 72,89</strong> (a parcela anterior, em 6x, já foi concluída).</p>"),
    ("Como emito a 2ª via do boleto?",
     "<p>Os boletos são emitidos pela garantidora <strong>DSC Condominial</strong>. Acesse o portal na página de <a href='portais.html'>Portais</a> ou fale pelo WhatsApp (11) 99553-0560.</p>"),
    ("Como abro um chamado de assistência técnica?",
     "<p>Chamados de garantia e assistência técnica são abertos junto à construtora <strong>PRIMASA</strong>, pelo portal do cliente (veja <a href='portais.html'>Portais</a>), pelo WhatsApp (79) 99610-6296 ou pelo e-mail contato@primasaengenharia.com.br.</p>"
     "<p>Os prazos de garantia por sistema estão no <a href='documentos.html'>Anexo I do Manual do Proprietário</a>.</p>"),
    ("Como agendo uma mudança?",
     "<p>Mudanças são agendadas pelo aplicativo <strong>GRUVI</strong>. A portaria <strong>não</strong> recebe eletrodomésticos de grande porte (geladeira, fogão, máquina de lavar) sem a presença do morador.</p>"),
    ("Vou alugar meu apartamento. O que preciso fazer?",
     "<p>Entregue à administradora uma cópia do contrato de locação autenticada em cartório. O prazo mínimo de locação é de <strong>12 meses</strong>.</p>"
     "<p>Atenção: pela Convenção, <strong>inquilinos não podem se candidatar ao cargo de síndico</strong>.</p>"),
    ("Posso mudar a fachada ou instalar rede de proteção?",
     "<p>Rede de proteção somente na cor <strong>preta</strong>. Película (fumê) liberada em portas e janelas. Cortina de vidro apenas com vidros <strong>transparentes</strong>. A voltagem do chuveiro é <strong>220v</strong>.</p>"),
    ("Como faço para reclamar de barulho?",
     "<p>Comunique a portaria, que interfonará para a unidade. Se o incômodo persistir, trata-se de infração legal e a Polícia Militar pode ser acionada pelo <strong>190</strong> — avise a portaria em seguida.</p>"),
    ("Onde encontro a convenção e o regimento interno?",
     "<p>Os documentos normativos (convenção, regimento interno e atas de assembleia) estão disponíveis no aplicativo <strong>GRUVI</strong>. Manual do proprietário, garantias e plantas estão em <a href='documentos.html'>Documentos</a>.</p>"
     "<p>Você também pode perguntar diretamente ao <a href='coral-assist.html'>Coral Assist</a>.</p>"),
]


def _faq():
    out = []
    for i, (p, r) in enumerate(FAQ):
        out.append(f'      <details class="acordeao"><summary>{p}</summary><div class="conteudo">{r}</div></details>')
    return "\n".join(out)


GUIA = topo_pagina(
    "Guia do Morador",
    "Cartilha de convivência, telefones úteis e respostas para as dúvidas mais frequentes.",
    "Guia do Morador") + """
<section class="secao">
  <div class="container">
    <span class="olho">O essencial</span>
    <h2>Informações básicas do dia a dia</h2>
    <p class="sub">O que todo morador precisa saber antes de perguntar no grupo.</p>
    <div class="grade g3">
      <div class="card"><span class="icone-caixa">__I_CARTAO__</span><h3>Taxa de condomínio</h3><p><strong>R$ 395,00</strong>, vencimento todo dia <strong>10</strong>. Após o vencimento, juros e multa cobrados pela garantidora DSC.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_DOC__</span><h3>Taxa extra</h3><p>Parcelada em <strong>15x de R$ 72,89</strong>.</p></div>
      <div class="card"><span class="icone-caixa">__I_CARRO__</span><h3>Estacionamento</h3><p>Uma vaga por unidade. Visitantes usam as vagas laterais, fora do condomínio.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_FOGO__</span><h3>Gás</h3><p>Fornecimento pela Supergasbras, com medição individual por unidade.</p></div>
      <div class="card"><span class="icone-caixa">__I_CARTAO2__</span><h3>Boletos</h3><p>Emitidos pela garantidora DSC Condominial.</p></div>
      <div class="card"><span class="icone-caixa turq">__I_PESSOAS__</span><h3>Administradora</h3><p>Excelência — cadastro, financeiro e assembleias.</p></div>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <div class="faixa-img">
      <div>
        <span class="olho">Aplicativo oficial</span>
        <h2>Tudo o que o GRUVI resolve</h2>
        <p>O GRUVI é o aplicativo oficial dos moradores do Coral Village. Baixe na loja do seu celular buscando por <strong>"Gruvi"</strong>.</p>
        <ul class="regra-lista">
          <li>Reserva de áreas comuns: salão, churrasqueira, car wash e Espaço Mulher.</li>
          <li>Agendamento de <strong>mudanças</strong>.</li>
          <li>Acesso a <strong>atas de assembleia</strong>, <strong>regimento interno</strong> e <strong>convenção</strong>.</li>
          <li>Comunicados oficiais da administração.</li>
        </ul>
      </div>
      <div class="card card-borda">
        <h3>Atualização de cadastro</h3>
        <p style="color:var(--texto-suave);margin-bottom:14px">Novos proprietários e inquilinos devem atualizar o cadastro com a administradora Excelência pelo WhatsApp <a href="https://wa.me/5579981494415" target="_blank" rel="noopener">(79) 98149-4415</a>, enviando:</p>
        <ul class="regra-lista">
          <li>Nome completo e CPF</li>
          <li>Bloco e número do apartamento</li>
          <li>E-mail e telefone de contato</li>
          <li>Se é proprietário ou inquilino</li>
          <li>Matrícula do imóvel ou contrato de locação digitalizado</li>
        </ul>
      </div>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Contatos</span>
    <h2>Telefones úteis</h2>
    <p class="sub">Cada assunto tem o canal certo. Leia antes de perguntar no grupo.</p>
    <div class="tabela-wrap">
      <table class="dados">
        <thead><tr><th>Assunto</th><th>Canal</th></tr></thead>
        <tbody>
          <tr><td><strong>Portaria</strong> (24h)</td><td>WhatsApp (79) 99105-8273</td></tr>
          <tr><td>2ª via de boleto e declaração de quitação</td><td>DSC · WhatsApp (11) 99553-0560</td></tr>
          <tr><td>Chamado de garantia da unidade</td><td>PRIMASA · WhatsApp (79) 99610-6296 · contato@primasaengenharia.com.br</td></tr>
          <tr><td>Cadastro e acesso ao app GRUVI</td><td>Excelência · WhatsApp (79) 98149-4415</td></tr>
          <tr><td>Liberação de obras na unidade</td><td>condominiocoralvillage@gmail.com</td></tr>
          <tr><td>Ligação de água</td><td>IGUÁ · 0800 400 4482 (WhatsApp)</td></tr>
          <tr><td>Ligação de energia</td><td>Energisa · WhatsApp (79) 98101-0715</td></tr>
          <tr><td><strong>Briga ou barulho excessivo</strong></td><td>Polícia Militar · 190 (e avise a portaria)</td></tr>
          <tr><td><strong>Emergência médica</strong></td><td>SAMU · 192</td></tr>
          <tr><td><strong>Incêndio</strong></td><td>Corpo de Bombeiros · 193</td></tr>
        </tbody>
      </table>
    </div>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container container-estreito">
    <span class="olho">Dúvidas frequentes</span>
    <h2 class="centro">As perguntas que mais aparecem no grupo</h2>
    <p class="sub centro">Se a sua não estiver aqui, pergunte ao <a href="coral-assist.html">Coral Assist</a>.</p>
    <div class="mt-40">
__FAQ__
    </div>
  </div>
</section>
"""

GUIA = (GUIA
        .replace("__FAQ__", _faq())
        .replace("__I_CARTAO__", ic("cartao")).replace("__I_CARTAO2__", ic("cartao"))
        .replace("__I_DOC__", ic("documento")).replace("__I_CARRO__", ic("carro"))
        .replace("__I_FOGO__", ic("fogo")).replace("__I_PESSOAS__", ic("pessoas")))


# ==================================================================
# DOCUMENTOS
# ==================================================================
DOCUMENTOS = topo_pagina(
    "Documentos &amp; Plantas",
    "Manual do proprietário, garantias, manutenção preventiva e plantas do empreendimento.",
    "Documentos") + """
<section class="secao">
  <div class="container">
    <span class="olho">Normativos</span>
    <h2>Convenção, regimento e atas</h2>
    <p class="sub">Os documentos normativos do condomínio ficam disponíveis no aplicativo GRUVI, no perfil de cada morador cadastrado.</p>
    <div class="grade g3">
      <div class="card card-borda"><span class="icone-caixa">__I_BAL__</span><h3>Convenção de Condomínio</h3><p>Aprovada em 15/09/2025. Define direitos, deveres, quóruns e a estrutura de governança.</p><span class="tag tag-neutro">Disponível no GRUVI</span></div>
      <div class="card card-borda"><span class="icone-caixa">__I_DOC__</span><h3>Regimento Interno</h3><p>Aprovado em 25/11/2025. Regula o uso das áreas comuns, horários, penalidades e convivência.</p><span class="tag tag-neutro">Disponível no GRUVI</span></div>
      <div class="card card-borda"><span class="icone-caixa">__I_CAL__</span><h3>Atas de assembleia</h3><p>Registro das deliberações das assembleias ordinárias e extraordinárias.</p><span class="tag tag-neutro">Disponível no GRUVI</span></div>
    </div>
    <p class="nota mt-24">Você também pode consultar o conteúdo desses documentos em linguagem simples pelo <a href="coral-assist.html">Coral Assist</a>, que cita o artigo de origem em cada resposta.</p>
  </div>
</section>

<section class="secao secao-alt">
  <div class="container">
    <span class="olho">Construtora</span>
    <h2>Manual do Proprietário e garantias</h2>
    <p class="sub">Documentação de uso, operação, manutenção e prazos de garantia do imóvel.</p>
    <div class="doc-lista">
      <a class="doc-item" href="documentos/manual-do-proprietario.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">📘</span>
        <span class="doc-txt"><strong>Manual do Proprietário</strong><span>Uso, operação e manutenção do imóvel · 89 páginas · Nov/2025 · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
      <a class="doc-item" href="documentos/anexo-i-garantias.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">📋</span>
        <span class="doc-txt"><strong>Anexo I — Tabela de Garantias</strong><span>Sistemas, componentes e prazos de garantia de 1 a 5 anos · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
      <a class="doc-item" href="documentos/anexo-ii-manutencao-preventiva.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">🔧</span>
        <span class="doc-txt"><strong>Anexo II — Manutenção Preventiva</strong><span>Periodicidade da manutenção preventiva por sistema · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Sua unidade</span>
    <h2>Reformas e comunicados</h2>
    <p class="sub">Regras e autorizações para obras e modificações no apartamento.</p>
    <div class="doc-lista">
      <a class="doc-item" href="documentos/requisitos-reforma.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">🛠️</span>
        <span class="doc-txt"><strong>Requisitos para autorização de reforma</strong><span>O que apresentar e as regras para reformar sua unidade · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
      <a class="doc-item" href="documentos/informativo-cortina-de-vidro.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">🪟</span>
        <span class="doc-txt"><strong>Informativo — Cortina de vidro</strong><span>Padrão e regras para instalação de cortina de vidro nas varandas · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
      <a class="doc-item" href="documentos/comunicado-ar-condicionado.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">❄️</span>
        <span class="doc-txt"><strong>Comunicado — Ar-condicionado</strong><span>Regras para instalação de aparelhos de ar-condicionado · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
    </div>
  </div>
</section>

<section class="secao">
  <div class="container">
    <span class="olho">Projeto legal</span>
    <h2>Plantas de arquitetura</h2>
    <p class="sub">Pranchas do projeto de arquitetura aprovado. Arquivos grandes, cerca de 11 MB cada.</p>
    <div class="doc-lista">
      <a class="doc-item" href="documentos/planta-arquitetura-blocos-a-c.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">📐</span>
        <span class="doc-txt"><strong>Prancha 05/15 — Bali &amp; Maldivas</strong><span>Planta baixa térreo e tipo · projeto aprovado · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
      <a class="doc-item" href="documentos/planta-arquitetura-bloco-b.pdf" target="_blank" rel="noopener">
        <span class="doc-ic">📐</span>
        <span class="doc-txt"><strong>Prancha 06/15 — Capri</strong><span>Planta baixa térreo e tipo · projeto aprovado · PDF</span></span>
        <span class="doc-seta">↗</span>
      </a>
    </div>

    <h2 class="mt-52">Plantas de cadastro (as-built)</h2>
    <p class="sub">Anexo IV — pranchas detalhadas por bloco e coluna, com apartamento, elétrica, hidráulica e ar-condicionado. Cada ZIP reúne o conjunto completo.</p>
    <div class="doc-lista">
      <a class="doc-item" href="documentos/plantas/plantas-cadastro-blocos-ac-terreo.zip">
        <span class="doc-ic">🗂️</span>
        <span class="doc-txt"><strong>Bali &amp; Maldivas — Térreo</strong><span>Colunas 01 a 08 · pranchas de cadastro · ZIP ~18 MB</span></span>
        <span class="doc-seta">↓</span>
      </a>
      <a class="doc-item" href="documentos/plantas/plantas-cadastro-blocos-ac-tipo.zip">
        <span class="doc-ic">🗂️</span>
        <span class="doc-txt"><strong>Bali &amp; Maldivas — Tipo</strong><span>Colunas 01 a 08 · pranchas de cadastro · ZIP ~16 MB</span></span>
        <span class="doc-seta">↓</span>
      </a>
      <a class="doc-item" href="documentos/plantas/plantas-cadastro-bloco-b-terreo.zip">
        <span class="doc-ic">🗂️</span>
        <span class="doc-txt"><strong>Capri — Térreo</strong><span>Colunas 01 a 08, inclui PCD · pranchas de cadastro · ZIP ~18 MB</span></span>
        <span class="doc-seta">↓</span>
      </a>
      <a class="doc-item" href="documentos/plantas/plantas-cadastro-bloco-b-tipo.zip">
        <span class="doc-ic">🗂️</span>
        <span class="doc-txt"><strong>Capri — Tipo</strong><span>Colunas 01 a 08, inclui PCD · pranchas de cadastro · ZIP ~17 MB</span></span>
        <span class="doc-seta">↓</span>
      </a>
    </div>
    <div class="nota mt-32">
      <strong>Não encontrou o documento?</strong> Documentos internos como contratos, prestações de contas e laudos são disponibilizados aos conselhos e podem ser solicitados à administração pela página de <a href="contato.html">Contato</a>.
    </div>
  </div>
</section>
"""

DOCUMENTOS = (DOCUMENTOS
              .replace("__I_BAL__", ic("balanca")).replace("__I_DOC__", ic("documento"))
              .replace("__I_CAL__", ic("calendario")))
