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
    "No primeiro acesso, toque em <strong>Primeiro acesso ou esqueci a senha</strong>, informe o e-mail do seu cadastro no condomínio e abra o link que chega nele para <strong>criar a senha</strong>.",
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
    _card("balanca", "Advertências e multas", [
        "Ficam em <strong>Minha unidade</strong>. Antes de uma multa, a gestão pode abrir um prazo para você escrever a sua <strong>defesa</strong> ali mesmo.",
        "Da multa, cabe recurso em até 5 dias úteis do recebimento (Regimento, art. 271). Você pode enviar o texto pelo portal, mas precisa entregar também o recurso <strong>impresso e assinado</strong> ao Supervisor ou, na ausência dele, na portaria em horário comercial.",
        "O Conselho Consultivo tem 10 dias para o parecer. A decisão aparece no mesmo lugar.",
    ]),
    _card("calendario", "Reservar áreas", [
        "Escolher a área (salão, churrasqueira, car wash), data e horário.",
        "Acompanhar se a reserva foi <strong>aprovada</strong> ou recusada (você recebe e-mail).",
    ]),
    _card("chat", "Enquetes", [
        "Votar nas enquetes abertas. É uma <strong>consulta de opinião</strong>: cada login vota uma vez e o resultado não substitui a assembleia.",
        "A apuração é feita pela administração; você só confirma que já votou.",
    ]),
    _card("ferramenta", "Chamados", [
        "Abrir um chamado de manutenção ou problema.",
        "Acompanhar o andamento e a resposta da gestão.",
    ]),
    _card("carrinho", "Encomendas & visitantes", [
        "Receber no celular o aviso de que chegou encomenda para a sua unidade, e outro quando ela é retirada. Ative os avisos no painel.",
        "<strong>Liberar visitantes</strong>: escrever um nome por linha, escolher de quando até quando e tocar em <strong>Liberar</strong>. Cada pessoa recebe um código, que você manda pelo WhatsApp em <strong>Enviar código</strong>. Vale no máximo 90 dias, e você pode cancelar antes.",
        "Para quem volta nos mesmos dias, marcar <strong>Pode entrar mais de uma vez nesse período</strong>.",
        "Entregador não entra no condomínio (Regimento, art. 13): a encomenda fica na portaria.",
        "Ver as visitas registradas na sua unidade nos últimos 30 dias e quem está liberado como visitante recorrente. Para encerrar um recorrente, toque em <strong>Encerrar</strong>.",
    ]),
    _card("calendario", "Festas e eventos", [
        "Em Encomendas & visitantes, tocar em <strong>Novo evento</strong>, informar o local, a data e o horário e colar a lista de convidados do WhatsApp. O sistema separa os nomes, um por linha. “Ana +2” e “Ana, esposo e filho” contam a Ana e dois acompanhantes. Confira, embaixo da lista, os nomes que a portaria vai ver.",
        "A portaria recebe a lista e libera cada convidado pelo nome, sem interfonar, sem foto e sem documento. Você acompanha quem já chegou.",
        "Dá para alterar a lista até o fim da festa. Depois que o primeiro convidado chega, o local e o início não mudam mais. Quem não está na lista só entra se você liberar na hora.",
        "Limite de convidados: 10 na churrasqueira (11 pessoas com você, Regimento, art. 185) e 80 no salão (art. 128). A piscina não recebe evento particular (art. 137).",
        "Salvar a lista não reserva a área: a reserva continua sendo feita à parte.",
        "Buffet, som e decoração entram como <strong>prestador de serviço</strong>, com nome completo e documento (art. 11). Libere em Liberar visitantes.",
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
    <p class="mt-8">Se uma resposta parecer errada, toque em <strong>Sinalizar resposta</strong>, logo abaixo
    dela. A gestão recebe a pergunta, a resposta e o motivo que você escrever.</p>

    <div class="nota mt-24">Seus dados são tratados conforme a nossa
    <a href="privacidade.html">Política de Privacidade (LGPD)</a>. Você pode solicitar
    acesso, correção ou exclusão pelo canal do Encarregado indicado lá. Para sair do portal,
    toque em <strong>Excluir minha conta</strong>, no fim do painel.</div>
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
        "Ativar os acessos em <strong>Logins dos moradores</strong> (síndico e subsíndico): tocar em Conferir logins, desmarcar quem aluga o apartamento e ativar. <strong>Nenhum e-mail é enviado</strong>.",
        "Orientar o morador a abrir o portal e tocar em <strong>Primeiro acesso ou esqueci a senha</strong>. Melhor avisar um bloco por vez, porque o envio de e-mails tem limite.",
    ]),
    _card("casa", "Proprietário que aluga", [
        "No cadastro do proprietário, marcar <strong>Não mora aqui (alugou)</strong>. Ele deixa de ver encomendas, visitantes, reservas e veículos da unidade, e continua vendo cobranças, advertências e documentos.",
        "Ao salvar, as liberações de visita, festas e reservas futuras que ele fez são canceladas.",
        "No cadastro do inquilino, informar início e fim do contrato. Com o início, ele não vê o que é de antes. Se o contrato for renovado, mudar só o fim.",
        "A gestão recebe um e-mail 30 dias antes do fim e no dia. O acesso só termina quando alguém tocar em <strong>Encerrar acesso</strong>.",
    ]),
    _card("ferramenta", "Chamados", [
        "A resposta ao morador sai em até 72 horas (Regimento, arts. 240 e 241). A lista mostra o prazo e põe os vencidos no topo.",
        "Todo dia de manhã, se houver chamado vencido, o celular da gestão recebe um lembrete.",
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
        "Na multa, a opção <strong>Abrir prazo de defesa antes da multa</strong> vem marcada. O Regimento garante a defesa (art. 270, I) e não fixa o prazo: a tela sugere 5 dias úteis. O aviso sai por e-mail só para o morador escolhido.",
        "O valor vai de 50% a 400% da cota (art. 270, III). Acima disso, só com a ata da assembleia.",
        "Em <strong>Multas em andamento</strong>, tocar em Abrir para ler a defesa, responder e seguir para a multa: enviar por e-mail ou registrar a entrega impressa, feita por duas pessoas, menos o síndico (art. 270, IV).",
        "Marcar em cada prova se o morador pode vê-la. Todas começam escondidas.",
    ]),
    _card("balanca", "Recurso e decisão da multa", [
        "O prazo do recurso é de 5 dias úteis do recebimento (art. 271, II), e o sistema mostra a data.",
        "O recurso vale no papel, assinado. Quando ele chegar ao Supervisor ou à portaria, abrir a multa e tocar em <strong>Registrar recebimento</strong>.",
        "O Conselho Consultivo tem 10 dias para o parecer. Registrar a decisão: mantida, valor reduzido ou convertida em advertência. Se a multa for revogada, usar Cancelar.",
        "Passou o prazo sem decisão, a multa vira advertência (art. 271, III). A tela avisa e mostra o botão; nada muda sozinho.",
        "Para desfazer um registro, usar <strong>Cancelar</strong> e escrever o motivo. O registro continua guardado.",
    ]),
    _card("balanca", "Jurídico", [
        "Encaminhar advertência/multa ao jurídico e receber de volta.",
        "Disparar a notificação formal ao morador e imprimir.",
        "A multa que volta do jurídico segue o mesmo rito: prazo de defesa, limite de valor e recurso.",
    ]),
    _card("cartao", "Fechamento do mês", [
        "Em <strong>Financeiro</strong>, síndico, subsíndico e administradora informam a receita e o saldo do mês.",
        "As despesas vêm dos lançamentos em Gastos &amp; comparativos.",
        "Marcar <strong>Publicar para os moradores</strong>: a página de transparência e o assistente passam a usar o último mês publicado.",
    ]),
    _card("pessoas", "Pedidos de exclusão de conta", [
        "Aparecem em <strong>Moradores</strong>, para síndico e subsíndico, com aviso no celular. Responder em até 15 dias.",
        "<strong>Desativar</strong> tira o acesso e guarda o perfil. <strong>Excluir</strong> apaga o login e não pode ser desfeito.",
    ]),
    _card("chat", "Respostas sinalizadas da IA", [
        "Em <strong>Monitoramento</strong>, o síndico vê as respostas que alguém marcou como erradas, com a pergunta e o motivo.",
        "Corrigir o documento na base quando a resposta estiver errada. A lista guarda 90 dias.",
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
        "Na retirada, escrever o nome de quem levou. Sem o nome, a baixa não é feita.",
        "A portaria não guarda item de grande porte, perecível, valor, chave nem documento.",
    ]),
    _card("chat", "Quem vem com frequência (recorrente)", [
        "Serve para diarista, cuidador, professor particular ou parente que vem sempre. Entregador e menor de idade não entram como recorrentes.",
        "Para cadastrar: registrar a entrada normalmente, com foto, e marcar <strong>Vem com frequência</strong>. Vale a liberação que o morador deu naquela entrada, por no máximo 90 dias.",
        "Nas próximas vezes: achar a pessoa na busca ou no cartão <strong>Recorrentes</strong>, tocar em <strong>Entrada</strong>, conferir a foto e confirmar. A saída é um toque em <strong>Registrar saída</strong>.",
        "Para <strong>renovar</strong>, confirme de novo com o morador e informe quem confirmou. Se o morador pedir, toque em <strong>Encerrar recorrente</strong>.",
        "Recorrente vencido não tem o botão Entrada: renove ou registre pelo formulário comum.",
    ]),
    _card("calendario", "Festas com lista de convidados", [
        "No cartão <strong>Festas e eventos</strong>, abrir a lista do dia, buscar o nome e tocar em <strong>Chegou</strong>. Não precisa de foto, de documento nem de interfone. O nome também aparece na busca principal.",
        "Tocou no nome errado? Use <strong>Desfazer</strong>. Quem foi incluído na hora sai da lista.",
        "Se a pessoa não está na lista, falar com o morador. Se ele liberar, preencher o nome e <strong>quem liberou</strong>.",
        "O sistema não deixa passar do limite de convidados do local.",
        "A tela avisa quando a reserva da área não foi aprovada ou não está no portal: conferir com a administração.",
        "Buffet, som e decoração são prestadores: registrar em <strong>Novo visitante</strong>, com documento.",
        "Se o morador não usa o portal, tocar em <strong>Novo evento a pedido do morador</strong>. No fim da festa, tocar em <strong>Encerrar evento</strong>.",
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
