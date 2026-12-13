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
        "Ver as visitas registradas na sua unidade nos últimos 30 dias e quem está liberado como visitante recorrente. Para encerrar um recorrente, fale com a portaria.",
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
      <li><strong>Portaria:</strong> registro de visitantes, encomendas e ocorrências próprias.</li>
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
        "Publicar comunicado por alcance (todos / síndico / unidades). A tela pede confirmação antes de publicar.",
        "Para mandar também por e-mail, marcar a opção: a confirmação mostra quantas pessoas vão receber, e o resultado diz se algum e-mail não saiu.",
        "Criar enquete; <strong>só o síndico e a administradora veem a apuração</strong>.",
    ]),
    _card("cartao", "Cobranças", [
        "Registrar cobranças por unidade e dar baixa.",
        "Gerar régua de cobrança por IA e enviar por e-mail.",
    ]),
    _card("balanca", "Advertências e multas", [
        "Escolher a unidade e o morador: nada vem selecionado.",
        "Conferir na confirmação o nome, a unidade, o valor e se o morador será avisado por e-mail.",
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

    <span class="olho mt-40" id="visitantes">Portaria</span>
    <h2>Registro de visitantes</h2>
    <p>Fica na aba <strong>Visitantes</strong> do painel. Cada porteiro usa o próprio login:
    é ele que aparece como responsável pela entrada e pela saída.</p>
    <div class="grade g2 mt-24">
""" + "\n".join([
    _card("pessoas", "Registrar a entrada", [
        "Buscar pelo nome, documento ou código da autorização. Quem já veio aparece com a foto; toque nela para ampliar.",
        "Se não achar, tocar em <strong>Novo visitante</strong> e tirar a foto do rosto. O documento é opcional.",
        "Em <strong>Buscar morador</strong>, digitar o nome ou o apartamento e tocar na pessoa: o bloco, o apartamento e <strong>quem liberou</strong> são preenchidos. Se quem liberou foi outra pessoa, trocar o nome. Depois, informar como liberou (interfone, telefone, WhatsApp).",
        "Tocar em <strong>Registrar entrada</strong>. Quem liberou recebe um e-mail, se foi escolhido no cadastro e tem e-mail. Quem tem login na unidade e ativou os avisos também é avisado no celular.",
    ]),
    _card("camera", "Encomendas", [
        "Na aba Encomendas, tirar a foto da etiqueta. O sistema lê o nome e preenche a <strong>unidade</strong> e o <strong>morador</strong> pelo cadastro. Conferir e tocar em <strong>Registrar encomenda</strong>.",
        "Se houver dúvida, aparecem os nomes possíveis: tocar no certo.",
        "Se ninguém for encontrado, usar <strong>Buscar morador</strong> ou escolher a unidade.",
    ]),
    _card("chat", "Quem vem com frequência (recorrente)", [
        "Serve para diarista, cuidador, professor particular ou parente que vem sempre. Entregador e menor de idade não entram como recorrentes.",
        "Para cadastrar: registrar a entrada normalmente, com foto, e marcar <strong>Vem com frequência</strong>. Vale a liberação que o morador deu naquela entrada, por no máximo 90 dias.",
        "Nas próximas vezes: achar a pessoa na busca ou no cartão <strong>Recorrentes</strong>, tocar em <strong>Entrada</strong>, conferir a foto e confirmar. A saída é um toque em <strong>Registrar saída</strong>.",
        "Para <strong>renovar</strong>, confirme de novo com o morador e informe quem confirmou. Se o morador pedir, toque em <strong>Encerrar recorrente</strong>.",
        "Recorrente vencido não tem o botão Entrada: renove ou registre pelo formulário comum.",
    ]),
    _card("seta", "Registrar a saída", [
        "Na lista <strong>Dentro agora</strong>, tocar em <strong>Registrar saída</strong>.",
        "Prestador de serviço sai até as <strong>18h</strong> (Regimento, art. 11). Depois disso a tela destaca quem ficou: avise o síndico.",
    ]),
    _card("calendario", "Troca de plantão (6h e 18h)", [
        "A partir de <strong>5h30</strong> e <strong>17h30</strong>, a <strong>Conferência de plantão</strong> mostra, com foto, quem entrou antes e não tem saída.",
        "Marcar cada um: <strong>Continua dentro</strong> ou <strong>Já saiu</strong>. O próximo plantão confere de novo quem ficou.",
        "Em Já saiu, a saída fica com a hora da conferência e marcada como percebida depois.",
        "Para receber o lembrete, tocar em <strong>🔔 Ativar avisos</strong> no aparelho da portaria. Se ninguém conferir até 6h30 ou 18h30, o síndico também é avisado.",
    ]),
    _card("ferramenta", "Prestador e entregador", [
        "Prestador: nome completo e documento são obrigatórios (Regimento, art. 11).",
        "Entregador não entra (art. 13). A encomenda fica na portaria e é registrada na aba Encomendas.",
        "A exceção precisa de autorização do síndico ou da administração e de justificativa.",
    ]),
    _card("camera", "Foto, recusa e menores", [
        "Menor de idade: marcar a opção. Não se tira foto nem se pede documento.",
        "Se a pessoa recusar a foto ou a câmera falhar, escolher o motivo e seguir com o registro.",
        "Nunca fotografar o documento nem guardar fotos de visitantes no celular.",
    ]),
    _card("relogio", "Sem internet", [
        "Anotar no livro: nome, unidade, quem liberou e o horário.",
        "Quando voltar, registrar marcando <strong>Registro tardio</strong> com a hora real (vale para as últimas 48 horas).",
    ]),
    _card("balanca", "Síndico e subsíndico", [
        "Em <strong>Ficha</strong>, corrigir a unidade ou quem liberou e excluir um visitante a pedido dele.",
        "<strong>Preservar os dados até</strong> guarda o registro ligado a uma ocorrência. Sem isso, tudo é apagado 90 dias depois da última visita.",
    ]),
    _card("escudo", "Consultar e comprovar", [
        "A <strong>Ficha</strong> mostra o número da pessoa e de cada visita, quem registrou a entrada e a saída, os cadastros de recorrente (quem autorizou, validade, renovações e encerramento) e o que foi corrigido, com o valor anterior.",
        "Na aba <strong>Auditoria</strong>, busque por “Pessoa nº” e o número da Ficha para ver quem fez cada registro.",
        "<strong>Relatório por período</strong> imprime ou salva em PDF as visitas, as conferências e as correções, com ou sem a foto. Sai sem o número do documento. Descarte a cópia quando não precisar mais.",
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
    "ESCUDO": "escudo", "SETA": "seta", "CAMERA": "camera", "RELOGIO": "relogio",
}
for _tok, _nome in _ICS.items():
    MANUAL_MORADOR = MANUAL_MORADOR.replace("__IC_%s__" % _tok, ic(_nome))
    MANUAL_GESTAO = MANUAL_GESTAO.replace("__IC_%s__" % _tok, ic(_nome))
