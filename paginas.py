# -*- coding: utf-8 -*-
"""Registro de todas as páginas do site."""
import pag_a
import pag_b
import pag_c
import pag_lgpd
import pag_manuais
import pag_termos

PAGINAS = {
    "index.html": (
        "Coral Village Residence — Portal oficial do condomínio",
        "Portal oficial do Coral Village Residence, em Barra dos Coqueiros/SE: áreas comuns, normas de convivência, reservas, documentos, gestão e o assistente de IA Coral Assist.",
        pag_a.INDEX,
    ),
    "o-condominio.html": (
        "O Condomínio — Coral Village Residence",
        "Identidade, blocos Bali, Capri e Maldivas, tipologias de apartamentos e plantas do Coral Village Residence.",
        pag_a.CONDOMINIO,
    ),
    "estrutura.html": (
        "Estrutura & Lazer — Coral Village Residence",
        "Piscinas, academia 24h, salão de festas, churrasqueira, campinho, beach tennis e car wash: horários, capacidade e regras de uso.",
        pag_a.ESTRUTURA,
    ),
    "normas.html": (
        "Normas de Convivência — Coral Village Residence",
        "Horários de silêncio, obras e reformas, animais, garagem, piscina, coleta de lixo e penalidades no Coral Village Residence.",
        pag_b.NORMAS,
    ),
    "reservas.html": (
        "Reservas de Áreas — Coral Village Residence",
        "Prazos, capacidade e taxas para reservar salão de festas, churrasqueira e car wash pelo aplicativo GRUVI.",
        pag_b.RESERVAS,
    ),
    "guia.html": (
        "Guia do Morador — Coral Village Residence",
        "Taxa de condomínio, app GRUVI, telefones úteis e as dúvidas mais frequentes dos moradores do Coral Village.",
        pag_b.GUIA,
    ),
    "documentos.html": (
        "Documentos & Plantas — Coral Village Residence",
        "Manual do proprietário, tabela de garantias, manutenção preventiva e plantas de arquitetura e cadastro do Coral Village Residence.",
        pag_b.DOCUMENTOS,
    ),
    "governanca.html": (
        "Governança — Coral Village Residence",
        "Síndico, subsíndico, Conselho Fiscal, Conselho Consultivo, equipe operacional e quóruns de assembleia do Coral Village Residence.",
        pag_c.GOVERNANCA,
    ),
    "transparencia.html": (
        "Transparência — Coral Village Residence",
        "Composição da taxa condominial, execução orçamentária, contratos vigentes, seguros e licenças do Coral Village Residence.",
        pag_c.TRANSPARENCIA,
    ),
    "portais.html": (
        "Portais & Links Úteis — Coral Village Residence",
        "Boletos, chamados de garantia, app GRUVI, concessionárias e telefones de emergência do Coral Village Residence.",
        pag_c.PORTAIS,
    ),
    "contato.html": (
        "Contato — Coral Village Residence",
        "WhatsApp da portaria, administradora, garantidora e construtora, além de e-mail e endereço do Coral Village Residence.",
        pag_c.CONTATO,
    ),
    "coral-assist.html": (
        "Coral Assist — Assistente de IA do Coral Village Residence",
        "Assistente de inteligência artificial que responde dúvidas sobre convenção, regimento interno, manual do proprietário e atas do Coral Village Residence.",
        pag_c.ASSIST,
    ),
    "area-morador.html": (
        "Área do Morador — Coral Village Residence",
        "Espaço reservado aos moradores cadastrados do Coral Village Residence: financeiro detalhado, documentos e comunicados.",
        pag_c.AREA_MORADOR,
    ),
    "cadastro.html": (
        "Cadastro do Morador — Coral Village Residence",
        "Crie o seu acesso ao Portal do Morador do Coral Village Residence: cadastro com aprovação da administração e consentimento LGPD.",
        pag_c.CADASTRO,
    ),
    "privacidade.html": (
        "Política de Privacidade — Coral Village Residence",
        "Como o Coral Village Residence trata os seus dados pessoais conforme a LGPD (Lei nº 13.709/2018): dados coletados, finalidades, direitos do titular e canal do Encarregado (DPO).",
        pag_lgpd.PRIVACIDADE,
    ),
    "termos.html": (
        "Termos de Uso — Coral Village Residence",
        "Quem pode usar o portal e o aplicativo do Coral Village Residence: público de 18 anos ou mais, uso gratuito, responsabilidades da conta e contato.",
        pag_termos.TERMOS,
    ),
    "manual-morador.html": (
        "Manual do Morador — Coral Village Residence",
        "Como usar o portal do Coral Village Residence: entrar, instalar o app, reservar áreas, votar em enquetes, abrir chamados, encomendas e 2ª via de cobrança.",
        pag_manuais.MANUAL_MORADOR,
    ),
    "manual-gestao.html": (
        "Manual da Gestão — Coral Village Residence",
        "Guia do painel administrativo do Coral Village Residence para síndico, conselho, portaria e administradora: cadastros, reservas, comunicados, cobranças, jurídico e auditoria.",
        pag_manuais.MANUAL_GESTAO,
    ),
}
