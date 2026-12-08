# -*- coding: utf-8 -*-
"""Página: Termos de Uso do portal e do aplicativo (público-alvo e gratuidade)."""
from build import topo_pagina
from tenant import TENANT

_NOME = TENANT["nome"]
_EMAIL = TENANT["email"]

TERMOS = topo_pagina(
    "Termos de Uso",
    "Quem pode usar o portal e o aplicativo do condomínio, e em que condições.",
    "Termos de Uso") + f"""
<section class="secao">
  <div class="container" style="max-width:860px">
    <div class="nota"><strong>Versão {TENANT['termos_versao']} · {TENANT['termos_data']}.</strong>
    Estes termos valem para o portal {TENANT['dominio']} e para o aplicativo Android
    {_NOME}, que abre o mesmo portal.</div>

    <span class="olho mt-40">1. Público-alvo</span>
    <h2 id="publico-alvo">Para quem é o aplicativo</h2>
    <p>O aplicativo é destinado a <strong>pessoas com 18 anos ou mais</strong> que moram no
    {_NOME}, são proprietárias de unidade ou trabalham para o condomínio: proprietários,
    inquilinos, familiares maiores de idade, gestão, portaria e administradora.</p>
    <ul class="regra-lista mt-8">
      <li>Menores de 18 anos não devem criar conta nem usar a conta de outra pessoa.</li>
      <li>O aplicativo não foi feito para crianças e não tem conteúdo dirigido a elas.</li>
      <li>Quando for preciso cadastrar um dependente menor, quem informa os dados é o
      morador responsável.</li>
      <li>Se a administração souber de uma conta usada por menor de idade, o acesso é
      cancelado.</li>
    </ul>

    <span class="olho mt-40">2. Custo</span>
    <h2>O aplicativo é gratuito</h2>
    <p>Não há cobrança para instalar nem para usar. O aplicativo não tem anúncios,
    assinatura ou compras. As cobranças do condomínio aparecem apenas para consulta e
    cópia do código de pagamento; o pagamento é feito fora do aplicativo, no banco do
    morador. Taxas previstas na convenção e no regimento, como a do salão de festas,
    continuam valendo e não são cobranças do aplicativo.</p>

    <span class="olho mt-40">3. Conta</span>
    <h2>Acesso e responsabilidade</h2>
    <ul class="regra-lista mt-8">
      <li>O login é pessoal. Não compartilhe a senha.</li>
      <li>Informe dados verdadeiros e avise a administração quando mudarem.</li>
      <li>O acesso termina quando acaba o vínculo com o condomínio.</li>
      <li>Chamados, ocorrências e anexos devem tratar de assuntos do condomínio. Não é
      permitido enviar conteúdo ofensivo, ilegal ou que exponha outras pessoas.</li>
      <li>O uso indevido pode levar à suspensão do acesso, além do que a convenção e o
      regimento preveem.</li>
    </ul>

    <span class="olho mt-40">4. Assistente</span>
    <h2>Coral Assist</h2>
    <p>O Coral Assist responde com inteligência artificial e pode errar. Em caso de
    diferença, valem a convenção, o regimento e a orientação da administração.</p>

    <span class="olho mt-40">5. Dados e contato</span>
    <h2>Privacidade, exclusão da conta e dúvidas</h2>
    <p>O tratamento dos dados está na <a href="privacidade.html">Política de Privacidade</a>,
    que também explica como <a href="privacidade.html#excluir-conta">excluir a conta</a>.
    Dúvidas sobre estes termos: <a href="mailto:{_EMAIL}">{_EMAIL}</a>. Quando os termos
    mudarem, a nova versão será publicada nesta página, com data e número.</p>
  </div>
</section>
"""
