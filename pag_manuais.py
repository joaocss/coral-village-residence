# -*- coding: utf-8 -*-
"""Páginas: Manual do Morador e Manual da Gestão (uso do portal e do painel)."""
from build import ic, topo_pagina


def _passos(itens):
    lis = "\n".join("      <li>%s</li>" % t for t in itens)
    return '    <ol class="regra-lista mt-8">\n%s\n    </ol>' % lis


def _card(icone, titulo, itens):
    return (
        '      <div class="card">\n'
        '        <span class="icone-caixa">__IC_%s__</span>\n'
        '        <h3>%s</h3>\n'
        '        <ul class="regra-lista mt-8">\n%s\n        </ul>\n'
        '      </div>' % (icone.upper(), titulo, "\n".join("          <li>%s</li>" % t for t in itens))
    )


# ==================================================================
# MANUAL DO MORADOR
# ==================================================================
MANUAL_MORADOR = topo_pagina(
    "Manual do Morador",
    "Como usar o portal e o aplicativo do condomínio no dia a dia.",
    "Manual do Morador") + """
<section class="secao">
  <div class="container" style="max-width:900px">
    <div class="nota"><strong>Bem-vindo!</strong> Este manual mostra, passo a passo, o que
    você consegue fazer pelo portal do Coral Village Residence. Para entrar, use o e-mail
    cadastrado na administração — se ainda não tem acesso, peça pela página de
    <a href="contato.html">Contato</a>.</div>

    <span class="olho mt-40">Primeiros passos</span>
    <h2>Entrar e instalar o app</h2>
""" + _passos([
    "Acesse <strong>Entrar</strong> no topo do site e use seu e-mail e senha.",
    "No primeiro acesso, você recebe um convite por e-mail para <strong>definir a senha</strong>.",
    "No celular, toque em <strong>“Adicionar à tela de início”</strong> (menu do navegador) para instalar o app.",
    "Dentro do painel, toque em <strong>🔔 Ativar avisos</strong> para receber notificações de comunicados e reservas.",
]) + """
    <span class="olho mt-40">No dia a dia</span>
    <h2>O que você pode fazer</h2>
    <div class="grade g2 mt-24">
""" + "\n".join([
    _card("casa", "Minha unidade", [
        "Ver os dados da sua unidade e moradores.",
        "Acompanhar comunicados da administração.",
    ]),
    _card("calendario", "Reservar áreas", [
        "Escolher a área (salão, churrasqueira, car wash), data e horário.",
        "Acompanhar se a reserva foi <strong>aprovada</strong> ou recusada (você recebe e-mail).",
    ]),
    _card("chat", "Enquetes", [
        "Votar nas enquetes abertas — <strong>seu voto é secreto</strong>.",
        "A apuração é feita pela administração; você só confirma que já votou.",
    ]),
    _card("ferramenta", "Chamados", [
        "Abrir um chamado de manutenção ou problema.",
        "Acompanhar o andamento e a resposta da gestão.",
    ]),
    _card("carrinho", "Encomendas & visitantes", [
        "Ser avisado quando chega uma encomenda para você.",
        "Pré-autorizar um visitante com código de acesso.",
    ]),
    _card("cartao", "2ª via de cobrança", [
        "Ver suas taxas e a situação de pagamento.",
        "Copiar o PIX / linha digitável para pagar.",
    ]),
]) + """
    </div>

    <span class="olho mt-40">Tire dúvidas</span>
    <h2>Coral Assist (assistente de IA)</h2>
    <p>O <a href="coral-assist.html">Coral Assist</a> responde dúvidas sobre a convenção,
    o regimento, normas e documentos oficiais. Logado, ele também informa valores como a
    taxa condominial. Ele nunca informa dados pessoais de outras pessoas.</p>

    <div class="nota mt-24">Seus dados são tratados conforme a nossa
    <a href="privacidade.html">Política de Privacidade (LGPD)</a>. Você pode solicitar
    acesso, correção ou exclusão pelo canal do Encarregado indicado lá.</div>
  </div>
</section>
"""

# ==================================================================
# MANUAL DA GESTÃO
# ==================================================================
MANUAL_GESTAO = topo_pagina(
    "Manual da Gestão",
    "Guia do painel administrativo para síndico, conselho, portaria e administradora.",
    "Manual da Gestão") + """
<section class="secao">
  <div class="container" style="max-width:900px">
    <div class="nota"><strong>Para a equipe de gestão.</strong> O painel administrativo
    mostra apenas o que cada papel pode ver. Este manual resume as principais rotinas.
    O acesso é definido pela administração em <em>Logins &amp; papéis</em>.</div>

    <span class="olho mt-40">Acessos</span>
    <h2>Papéis do sistema</h2>
    <ul class="regra-lista mt-8">
      <li><strong>Síndico / Subsíndico:</strong> visão completa da gestão.</li>
      <li><strong>Conselho (gestão):</strong> contratos, licenças e documentos.</li>
      <li><strong>Supervisor:</strong> cadastros e reservas (sem financeiro).</li>
      <li><strong>Portaria:</strong> encomendas, visitantes e ocorrências próprias.</li>
      <li><strong>Jurídico:</strong> advertências e multas encaminhadas.</li>
      <li><strong>Administradora:</strong> dashboard, comunicados e documentos.</li>
    </ul>

    <span class="olho mt-40">Rotinas</span>
    <h2>Principais tarefas</h2>
    <div class="grade g2 mt-24">
""" + "\n".join([
    _card("pessoas", "Cadastrar moradores", [
        "Adicionar morador com nome, unidade e contato.",
        "Anexar <strong>foto</strong> (arquivo ou câmera) — exige marcar o <strong>consentimento LGPD</strong>.",
        "Importar em massa por planilha (.xlsx/.csv).",
    ]),
    _card("calendario", "Aprovar reservas", [
        "Ver as solicitações e <strong>aprovar/recusar</strong> (recusa pede motivo).",
        "O morador é avisado por e-mail automaticamente.",
    ]),
    _card("chat", "Comunicados & enquetes", [
        "Publicar comunicado por alcance (todos / síndico / unidades).",
        "Criar enquete; <strong>só o síndico e a administradora veem a apuração</strong>.",
    ]),
    _card("cartao", "Cobranças", [
        "Registrar cobranças por unidade e dar baixa.",
        "Gerar régua de cobrança por IA e enviar por e-mail.",
    ]),
    _card("balanca", "Jurídico", [
        "Encaminhar advertência/multa ao jurídico e receber de volta.",
        "Disparar a notificação formal ao morador e imprimir.",
    ]),
    _card("escudo", "Auditoria", [
        "Consultar o registro de ações (quem fez o quê e quando).",
        "Filtrar por tipo e buscar por texto.",
    ]),
]) + """
    </div>

    <span class="olho mt-40">Administradora</span>
    <h2>Dashboard e documentos</h2>
    <p>A administradora vê indicadores (unidades, moradores, reservas pendentes, chamados
    abertos, cobranças vencidas, comunicados e documentos) e publica documentos por alcance.
    O acesso é somente-leitura aos dados operacionais — ela é <strong>operadora</strong> de
    dados (ver <a href="privacidade.html">Política de Privacidade</a>).</p>

    <span class="olho mt-40">Configuração</span>
    <h2>Módulos e integrações</h2>
    <ul class="regra-lista mt-8">
      <li>O vendedor do sistema (superadmin) liga/desliga módulos do portal.</li>
      <li>Integração de controle de acesso/facial fica pré-configurada e é ativada por chave.</li>
      <li>Notificações push são ativadas com as chaves VAPID no servidor.</li>
    </ul>

    <div class="nota mt-24">Tratamento de imagem/biometria exige consentimento registrado e
    deve constar do RIPD e do contrato de operador. Consulte a governança sobre LGPD.</div>
  </div>
</section>
"""

_ICS = {
    "CASA": "casa", "CALENDARIO": "calendario", "CHAT": "chat", "FERRAMENTA": "ferramenta",
    "CARRINHO": "carrinho", "CARTAO": "cartao", "PESSOAS": "pessoas", "BALANCA": "balanca",
    "ESCUDO": "escudo",
}
for _tok, _nome in _ICS.items():
    MANUAL_MORADOR = MANUAL_MORADOR.replace("__IC_%s__" % _tok, ic(_nome))
    MANUAL_GESTAO = MANUAL_GESTAO.replace("__IC_%s__" % _tok, ic(_nome))
