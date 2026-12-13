# -*- coding: utf-8 -*-
"""Página: Política de Privacidade (LGPD) e canal do titular de dados."""
from build import ic, topo_pagina
from tenant import TENANT

_ENC = TENANT["encarregado"]
_EMAILP = TENANT["email_privacidade"]
_WPP_ADMIN = TENANT["whatsapp_admin"]
_VER = TENANT["politica_versao"]
_DATA = TENANT["politica_data"]


def _li(titulo, texto):
    return f'<li><strong>{titulo}</strong> {texto}</li>'


PRIVACIDADE = topo_pagina(
    "Política de Privacidade",
    "Como o condomínio trata os seus dados pessoais, conforme a Lei Geral de "
    "Proteção de Dados (Lei nº 13.709/2018).",
    "Privacidade") + f"""
<section class="secao">
  <div class="container" style="max-width:860px">
    <div class="nota">
      <strong>Versão {_VER} · {_DATA}.</strong> Este portal e o sistema de gestão do
      condomínio são operados em nome do <strong>{TENANT['nome']}</strong>
      (CNPJ 63.656.388/0001-01), controlador dos dados aqui descritos. Esta política
      explica o que coletamos, por quê, com quem compartilhamos e como você exerce
      os seus direitos.
    </div>

    <span class="olho mt-40">1. Quais dados tratamos</span>
    <h2>Dados pessoais coletados</h2>
    <p class="sub">Tratamos apenas o necessário para administrar o condomínio e prestar
    os serviços do portal.</p>
    <ul class="regra-lista mt-8">
      {_li('Cadastro do morador:', 'nome, unidade, tipo de vínculo (proprietário/inquilino/dependente), CPF, e-mail e telefone.')}
      {_li('Acesso ao sistema:', 'e-mail de login, papel de acesso e registros de uso (auditoria) das ações realizadas no painel.')}
      {_li('Financeiro:', 'taxas, cobranças, situação de pagamento e 2ª via — restritos ao próprio morador e à gestão/administradora.')}
      {_li('Portaria:', 'encomendas (destinatário, transportadora, foto da etiqueta) e visitantes pré-autorizados pelo morador (nome, documento quando informado e validade).')}
      {_li('Registro de visitantes:', 'nome, foto do rosto, número do documento, unidade visitada, quem autorizou a entrada e os horários de entrada e saída. Os detalhes estão em <a href="#visitantes">Visitantes e prestadores de serviço</a>.')}
      {_li('Imagem:', 'foto do morador, quando cadastrada, usada para identificação na portaria e controle de acesso.')}
      {_li('Dado biométrico (facial):', 'quando o condomínio adota reconhecimento facial no controle de acesso. É dado pessoal SENSÍVEL (art. 11 da LGPD) e só é tratado mediante CONSENTIMENTO ESPECÍFICO E DESTACADO do titular.')}
      {_li('Comunicação:', 'mensagens enviadas ao assistente Coral Assist e aos canais de atendimento. Ao tocar em Sinalizar resposta, guardamos a pergunta, a resposta e o motivo informado.')}
    </ul>

    <span class="olho mt-40">2. Por que tratamos (finalidade e base legal)</span>
    <h2>Finalidades e bases legais</h2>
    <ul class="regra-lista mt-8">
      {_li('Administração do condomínio:', 'cumprimento de obrigação legal e da convenção condominial (arts. 7º, II e 7º, V da LGPD).')}
      {_li('Segurança e controle de acesso:', 'legítimo interesse na segurança de moradores e do patrimônio (art. 7º, IX).')}
      {_li('Biometria facial:', 'consentimento específico do titular (art. 11, I). A recusa não impede o acesso — há alternativa não biométrica (chave/tag/portaria).')}
      {_li('Cobrança e financeiro:', 'execução de obrigações do condômino e exercício regular de direitos (arts. 7º, VI e 7º, II).')}
      {_li('Comunicados e atendimento:', 'legítimo interesse na comunicação com os moradores (art. 7º, IX).')}
    </ul>

    <h3 id="visitantes" class="mt-24">Visitantes e prestadores de serviço</h3>
    <p>A portaria registra quem entra no condomínio para a segurança de moradores e
    visitantes, com base no legítimo interesse (art. 7º, IX da LGPD) e no controle de
    acesso previsto no art. 15 do Regimento Interno.</p>
    <ul class="regra-lista mt-8">
      {_li('Foto do rosto:', 'serve para a portaria conferir quem é a pessoa. Não passa por reconhecimento facial nem gera dado biométrico. Quem não quiser ser fotografado pode dizer à portaria, que registra a recusa.')}
      {_li('Documento:', 'opcional para visitantes. De prestadores de serviço, nome completo e documento são obrigatórios (art. 11 do Regimento Interno). Guardamos só o número, sem foto do documento.')}
      {_li('Menores de idade:', 'não são fotografados e não têm documento registrado.')}
      {_li('Quem vê:', 'a portaria, o supervisor, o síndico, o subsíndico e o responsável técnico pelo sistema. O morador vê as visitas feitas à própria unidade nos últimos 30 dias, com nome, horários e quem autorizou, sem foto e sem documento.')}
      {_li('Visitante recorrente:', 'quem vem com frequência (diarista, cuidador, parente) pode ficar liberado para uma unidade a pedido do morador, por no máximo 90 dias, renováveis só com nova confirmação do morador. O morador vê quem está liberado na própria unidade e pode pedir o encerramento à portaria a qualquer momento.')}
      {_li('Convidado de festa ou evento:', 'o morador informa à portaria a lista de nomes. De cada convidado guardamos só o nome, a hora de chegada, quem registrou e, se estava fora da lista, quem liberou, sem foto e sem documento. Do evento, o nome, o local, o horário, a unidade e o morador responsável. A lista é vista pela portaria, pela gestão e pela unidade que a criou, e é apagada automaticamente 90 dias depois do evento.')}
      {_li('Por quanto tempo:', 'o registro é apagado automaticamente 90 dias depois da última visita. Enquanto a liberação de recorrente estiver válida, o cadastro (nome, foto e documento) é mantido, e as visitas com mais de 90 dias são apagadas do mesmo jeito. O síndico pode guardar por mais tempo o registro ligado a uma ocorrência em apuração.')}
      {_li('Direitos:', 'o visitante pode pedir acesso, correção ou exclusão pelo canal do Encarregado (seção 6), mesmo sem ter login no portal.')}
    </ul>

    <span class="olho mt-40">3. Com quem compartilhamos</span>
    <h2>Compartilhamento e operadores</h2>
    <p class="sub">Não vendemos dados. Compartilhamos o mínimo, com quem opera serviços
    para o condomínio, sob contrato e dever de sigilo.</p>
    <ul class="regra-lista mt-8">
      {_li('Administradora do condomínio:', 'na qualidade de OPERADORA, para gestão de comunicados, documentos e indicadores.')}
      {_li('Garantidora / meios de cobrança:', 'para emissão e conciliação de boletos e cobranças, quando aplicável.')}
      {_li('Provedores de tecnologia:', 'infraestrutura de hospedagem, banco de dados, envio de e-mails e o modelo de IA do assistente — todos como operadores, tratando dados só sob instrução do condomínio.')}
      {_li('Autoridades:', 'quando houver obrigação legal ou requisição de autoridade competente.')}
    </ul>

    <span class="olho mt-40">4. Por quanto tempo guardamos</span>
    <h2>Retenção e descarte</h2>
    <p>Mantemos os dados enquanto durar o vínculo do morador com o condomínio e pelos
    prazos legais aplicáveis (fiscais, contábeis e de prescrição). Encerrado o vínculo
    e os prazos, os dados são eliminados ou anonimizados. Registros biométricos são
    excluídos ao término do vínculo ou à revogação do consentimento, o que ocorrer antes.
    O registro de visitantes tem prazo próprio: 90 dias depois da última visita ou,
    para o visitante recorrente, do fim da liberação.
    A lista de convidados de um evento sai 90 dias depois dele
    (<a href="#visitantes">ver detalhes</a>). As respostas do assistente sinalizadas
    por você são apagadas depois de 90 dias. Do seu pedido de exclusão de conta, o nome,
    o e-mail e o motivo saem 90 dias depois da resposta.</p>

    <span class="olho mt-40">5. Seus direitos</span>
    <h2>Direitos do titular (art. 18 da LGPD)</h2>
    <p class="sub">Você pode, a qualquer tempo e gratuitamente, solicitar:</p>
    <ul class="regra-lista mt-8">
      <li>Confirmação de que tratamos seus dados e acesso a eles;</li>
      <li>Correção de dados incompletos, inexatos ou desatualizados;</li>
      <li>Anonimização, bloqueio ou eliminação de dados desnecessários ou tratados em desconformidade;</li>
      <li>Portabilidade e informação sobre com quem compartilhamos;</li>
      <li>Eliminação dos dados tratados com base no seu consentimento;</li>
      <li>Revogação do consentimento — em especial o da biometria facial — a qualquer momento.</li>
    </ul>

    <span class="olho mt-40">6. Fale com o Encarregado</span>
    <h2>Canal de privacidade (DPO)</h2>
    <div class="grade g2 mt-24">
      <div class="card">
        <span class="icone-caixa">__I_ESC__</span>
        <h3>Encarregado pelo Tratamento de Dados</h3>
        <p>{_ENC}</p>
      </div>
      <div class="card">
        <span class="icone-caixa turq">__I_MAIL__</span>
        <h3>Como solicitar</h3>
        <p>E-mail: <a href="mailto:{_EMAILP}?subject=LGPD%20-%20Direitos%20do%20titular">{_EMAILP}</a><br>
        WhatsApp da administração: <a href="https://wa.me/{_WPP_ADMIN}" target="_blank" rel="noopener">falar agora</a></p>
      </div>
    </div>
    <div class="nota mt-24">Respondemos os pedidos nos prazos da LGPD. Se entender que
    seus direitos não foram atendidos, você pode acionar a Autoridade Nacional de
    Proteção de Dados (ANPD).</div>

    <h3 id="excluir-conta" class="mt-24">Excluir minha conta e meus dados</h3>
    <p>Entre no <a href="painel.html#excluir-conta">painel do portal ou do aplicativo</a> e toque em
    <strong>Excluir minha conta</strong>, no fim da página. A gestão recebe o pedido e
    responde em até 15 dias.</p>
    <p>Se não conseguir entrar, escreva para
    <a href="mailto:{_EMAILP}?subject=Excluir%20minha%20conta%20no%20portal">{_EMAILP}</a>
    com o assunto "Excluir minha conta no portal", a partir do e-mail que você usa para
    entrar, com o seu nome e a sua unidade.</p>
    <ul class="regra-lista mt-8">
      {_li('O que é excluído:', 'o login, as inscrições de notificação dos seus aparelhos, a sua foto e os dados de contato que não precisem ser mantidos.')}
      {_li('O que pode ficar:', 'os dados que o condomínio precisa guardar por obrigação legal ou para exercer direitos, como cobranças, pagamentos, advertências, atas e o registro de propriedade da unidade, pelo prazo que a lei exigir, e o registro de auditoria das ações feitas no painel.')}
      {_li('Sem excluir a conta:', 'pelo mesmo e-mail você pode pedir a exclusão só de alguns dados, como a foto ou um familiar cadastrado.')}
    </ul>

    <span class="olho mt-40">7. Segurança e cookies</span>
    <h2>Como protegemos</h2>
    <p>Adotamos controle de acesso por papel, isolamento por unidade, criptografia em
    trânsito, armazenamento restrito de documentos e imagens (acesso por link assinado)
    e registro de auditoria das ações. O portal usa apenas armazenamento técnico no seu
    navegador (sessão de login) — <strong>não usamos cookies de rastreamento ou
    publicidade</strong>.</p>

    <span class="olho mt-40">8. Menores e atualizações</span>
    <h2>Dependentes e mudanças nesta política</h2>
    <p>O portal e o aplicativo são destinados a pessoas com 18 anos ou mais
    (<a href="termos.html#publico-alvo">Termos de Uso</a>). Dados de dependentes menores são tratados no interesse do morador responsável e
    limitados à finalidade condominial. Visitantes menores de idade não são fotografados
    nem têm documento registrado. Podemos atualizar esta política; a versão vigente
    é sempre a publicada nesta página, com data e número de versão no topo.</p>

    <p class="sub mt-40" style="text-align:center">Dúvidas? Fale com o Encarregado pelo
    canal acima ou pela página de <a href="contato.html">Contato</a>.</p>
  </div>
</section>
"""

PRIVACIDADE = (PRIVACIDADE.replace("__I_ESC__", ic("escudo"))
               .replace("__I_MAIL__", ic("email")))
