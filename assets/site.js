/* ============================================================
   Coral Village Residence — comportamento do portal
   ============================================================ */
(function () {
  "use strict";

  // Chave do token de sessão no localStorage — vem do config do tenant
  // (assets/config.js); fallback para o projeto do Coral se o config não carregar.
  var CHAVE_SESSAO = (window.CVCONFIG && window.CVCONFIG.STORAGE_KEY) || "sb-ghavsszbgdpzdvzwyafu-auth-token";

  /* ---------- Menu mobile e submenus ---------- */
  var nav = document.getElementById("nav");
  var menuBtn = document.getElementById("menuBtn");

  if (menuBtn && nav) {
    menuBtn.addEventListener("click", function () {
      var aberto = nav.classList.toggle("aberto");
      menuBtn.setAttribute("aria-expanded", String(aberto));
      menuBtn.textContent = aberto ? "✕" : "☰";
    });
  }

  var grupos = document.querySelectorAll("[data-grupo]");
  var ehTouch = window.matchMedia("(max-width: 900px)");

  grupos.forEach(function (grupo) {
    var botao = grupo.querySelector("button");

    botao.addEventListener("click", function (evento) {
      evento.stopPropagation();
      var jaAberto = grupo.hasAttribute("aberto");
      grupos.forEach(function (outro) {
        outro.removeAttribute("aberto");
        outro.querySelector("button").setAttribute("aria-expanded", "false");
      });
      if (!jaAberto) {
        grupo.setAttribute("aberto", "");
        botao.setAttribute("aria-expanded", "true");
      }
    });

    grupo.addEventListener("mouseenter", function () {
      if (ehTouch.matches) return;
      grupos.forEach(function (outro) { outro.removeAttribute("aberto"); });
      grupo.setAttribute("aberto", "");
    });
    grupo.addEventListener("mouseleave", function () {
      if (ehTouch.matches) return;
      grupo.removeAttribute("aberto");
    });
  });

  document.addEventListener("click", function () {
    if (ehTouch.matches) return;
    grupos.forEach(function (grupo) { grupo.removeAttribute("aberto"); });
  });

  /* ---------- Busca nas normas ---------- */
  var campoBusca = document.getElementById("buscaNormas");
  if (campoBusca) {
    var cartoes = Array.prototype.slice.call(
      document.querySelectorAll("#listaNormas [data-busca]")
    );
    var vazio = document.getElementById("semResultado");

    campoBusca.addEventListener("input", function () {
      var termo = campoBusca.value.trim().toLowerCase();
      var achou = 0;
      cartoes.forEach(function (cartao) {
        var casa = !termo || cartao.getAttribute("data-busca").indexOf(termo) !== -1;
        cartao.style.display = casa ? "" : "none";
        if (casa) achou++;
      });
      if (vazio) vazio.style.display = achou === 0 ? "block" : "none";
    });
  }

  /* ---------- Alternância gráfico / tabela ---------- */
  var btnGrafico = document.getElementById("verGrafico");
  var btnTabela = document.getElementById("verTabela");
  if (btnGrafico && btnTabela) {
    var grafico = document.getElementById("graficoDespesas");
    var tabela = document.getElementById("tabelaDespesas");
    var eixo = document.querySelector(".geixo");

    var trocar = function (mostrarGrafico) {
      grafico.classList.toggle("oculto", !mostrarGrafico);
      if (eixo) eixo.classList.toggle("oculto", !mostrarGrafico);
      tabela.classList.toggle("oculto", mostrarGrafico);
      btnGrafico.setAttribute("aria-pressed", String(mostrarGrafico));
      btnTabela.setAttribute("aria-pressed", String(!mostrarGrafico));
    };
    btnGrafico.addEventListener("click", function () { trocar(true); });
    btnTabela.addEventListener("click", function () { trocar(false); });
  }

  /* ---------- Portões de acesso (sessão real do morador) ---------- */
  function temSessaoValida() {
    try {
      var bruto = localStorage.getItem(CHAVE_SESSAO);
      if (!bruto) return false;
      var s = JSON.parse(bruto);
      var exp = (s && s.expires_at) || (s && s.currentSession && s.currentSession.expires_at) || 0;
      return !exp || exp * 1000 > Date.now();
    } catch (e) { return false; }
  }
  function liberarPorSessao(idPortao, idPainel) {
    var portao = document.getElementById(idPortao);
    var painel = document.getElementById(idPainel);
    if (!portao || !painel) return;
    if (temSessaoValida()) {
      portao.classList.add("oculto");
      painel.classList.remove("oculto");
      animarBarras();
    }
  }
  liberarPorSessao("gateFinanceiro", "painelFinanceiro");
  liberarPorSessao("gateMorador", "painelMorador");

  function animarBarras(raiz) {
    (raiz || document).querySelectorAll(".bpreenche").forEach(function (barra) {
      var alvo = barra.getAttribute("data-largura") || barra.style.width;
      barra.style.width = "0";
      requestAnimationFrame(function () {
        requestAnimationFrame(function () { barra.style.width = alvo; });
      });
    });
  }

  /* ---------- Financeiro (valores só para quem está logado) ---------- */
  // A página de transparência mostra "•••" nos valores; quando há sessão
  // válida, busca /api/financeiro (endpoint autenticado) e preenche. Sem login,
  // os números não existem no HTML — só o placeholder.
  (function () {
    if (!document.querySelector("[data-fin]")) return; // não é a transparência
    if (!temSessaoValida()) return;                    // sem login: mantém mascarado
    var token = "";
    try {
      var s = JSON.parse(localStorage.getItem(CHAVE_SESSAO));
      token = (s && s.access_token) || (s && s.currentSession && s.currentSession.access_token) || "";
    } catch (e) { return; }
    if (!token) return;

    function brl(v) { return "R$ " + Number(v).toLocaleString("pt-BR", { minimumFractionDigits: 2, maximumFractionDigits: 2 }); }
    function escTxt(t) {
      return String(t == null ? "" : t).replace(/[&<>"]/g, function (c) {
        return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c];
      });
    }
    function setFin(chave, valor) {
      document.querySelectorAll('[data-fin="' + chave + '"]').forEach(function (el) { el.textContent = valor; });
    }
    function renderDespesas(despesas) {
      if (!despesas.length) {
        document.getElementById("graficoDespesas").textContent = "As despesas deste mês ainda não foram lançadas.";
        setFin("dem_despesas", "—"); setFin("dem_qtd", "Ainda não lançadas");
        return;
      }
      var maior = despesas.reduce(function (m, d) { return Math.max(m, d[2]); }, 0);
      var total = despesas.reduce(function (a, d) { return a + d[2]; }, 0);
      var grafico = document.getElementById("graficoDespesas");
      if (grafico) grafico.innerHTML = despesas.map(function (d) {
        var largura = Math.max(d[2] / maior * 100, 0.4).toFixed(2);
        var parte = (d[2] / total * 100).toFixed(1);
        return '<div class="barra-linha"><span class="brotulo">' + escTxt(d[0]) + '</span>' +
          '<span class="btrilho"><span class="bpreenche" data-largura="' + largura + '%" style="width:0"></span></span>' +
          '<span class="bvalor"><b>' + brl(d[2]) + '</b></span>' +
          '<span class="barra-dica"><b>' + escTxt(d[0]) + '</b>' + escTxt(d[1]) + '<br>' + brl(d[2]) + ' · ' + parte + '% do total</span></div>';
      }).join("");
      var corpo = document.getElementById("corpoTabelaDespesas");
      if (corpo) corpo.innerHTML = despesas.map(function (d) {
        return '<tr><td><strong>' + escTxt(d[0]) + '</strong><br><span style="font-size:13px;color:var(--texto-fraco)">' + escTxt(d[1]) +
          '</span></td><td class="num">' + brl(d[2]) + '</td><td class="num">' + (d[2] / total * 100).toFixed(1) + '%</td></tr>';
      }).join("") + '<tr><td><strong>Total</strong></td><td class="num"><strong>' + brl(total) + '</strong></td><td class="num">100,0%</td></tr>';
      setFin("dem_despesas", brl(total));
      setFin("dem_qtd", despesas.length === 1 ? "1 lançamento" : "Soma de " + despesas.length + " lançamentos");
      setFin("eixo_meio", brl(maior / 2));
      setFin("eixo_maior", brl(maior));
      animarBarras(grafico);
    }

    fetch("/api/financeiro", { headers: { "Authorization": "Bearer " + token } })
      .then(function (r) { return r.ok ? r.json() : null; })
      .then(function (dados) {
        if (!dados || !dados.taxa) return;
        setFin("taxa_ordinaria", brl(dados.taxa.ordinaria));
        setFin("taxa_extra", brl(dados.taxa.extra));
        setFin("taxa_fundo", dados.taxa.fundo);
        setFin("taxa_investimentos", dados.taxa.investimentos);
        setFin("mes", dados.mes);
        setFin("observacao", dados.observacao || "");
        setFin("saldo_em", dados.demonstrativo.saldo_em ? "Saldo em " + dados.demonstrativo.saldo_em.split("-").reverse().join("/") : "Saldo");
        setFin("dem_saldo", brl(dados.demonstrativo.saldo));
        setFin("dem_receita", brl(dados.demonstrativo.receita));
        setFin("dem_cftv", brl(dados.demonstrativo.cftv));
        renderDespesas(dados.despesas || []);
        var nota = document.getElementById("notaTaxaGate");
        if (nota) nota.style.display = "none";
      })
      .catch(function () {});
  })();

  /* ---------- Formulário de contato (Web3Forms) ---------- */
  var formContato = document.getElementById("formContato");
  if (formContato) {
    formContato.addEventListener("submit", function (evento) {
      evento.preventDefault();
      var ok = document.getElementById("okContato");
      var erro = document.getElementById("erroContato");
      var campoChave = formContato.querySelector('input[name="access_key"]');
      var chave = campoChave ? campoChave.value.trim() : "";
      if (ok) ok.classList.add("oculto");
      if (erro) erro.classList.add("oculto");

      // Sem chave configurada: mantém o modo demonstrativo, nunca quebra.
      if (!chave || chave.indexOf("__") === 0) {
        if (ok) ok.classList.remove("oculto");
        formContato.reset();
        return;
      }

      // Assunto do e-mail em português, dinâmico: deixa claro que veio do site
      var campoAssunto = formContato.querySelector('[name="Assunto"]');
      var campoNome = formContato.querySelector('[name="Nome"]');
      var campoSubject = formContato.querySelector('[name="subject"]');
      if (campoSubject) {
        var assunto = campoAssunto && campoAssunto.value ? campoAssunto.value : "Contato";
        var nome = campoNome && campoNome.value ? campoNome.value.trim() : "";
        campoSubject.value = "🐚 Coral Village · " + assunto +
          (nome ? " — " + nome : "") + " (recado pelo site)";
      }

      var botao = formContato.querySelector('button[type="submit"]');
      var rotulo = botao ? botao.textContent : "";
      if (botao) { botao.disabled = true; botao.textContent = "Enviando…"; }

      fetch("https://api.web3forms.com/submit", {
        method: "POST",
        headers: { "Accept": "application/json" },
        body: new FormData(formContato)
      }).then(function (r) { return r.json(); })
        .then(function (dados) {
          if (dados && dados.success) {
            if (ok) ok.classList.remove("oculto");
            formContato.reset();
          } else {
            if (erro) erro.classList.remove("oculto");
          }
        })
        .catch(function () {
          if (erro) erro.classList.remove("oculto");
        })
        .then(function () {
          if (botao) { botao.disabled = false; botao.textContent = rotulo; }
        });
    });
  }

  /* ---- Autocadastro do morador (cadastro.html) ---- */
  var formCadastro = document.getElementById("formCadastro");
  if (formCadastro) {
    formCadastro.addEventListener("submit", function (evento) {
      evento.preventDefault();
      var ok = document.getElementById("okCadastro");
      var erro = document.getElementById("erroCadastro");
      if (ok) { ok.classList.add("oculto"); ok.textContent = ""; }
      if (erro) { erro.classList.add("oculto"); erro.textContent = ""; }

      function val(id) { var e = document.getElementById(id); return e ? e.value.trim() : ""; }
      var consent = document.getElementById("cadConsent");
      if (!consent || !consent.checked) {
        if (erro) { erro.textContent = "É necessário aceitar o termo de tratamento de dados (LGPD)."; erro.classList.remove("oculto"); }
        return;
      }
      var corpo = {
        nome: val("cadNome"), cpf: val("cadCpf"),
        bloco_nome: val("cadBloco"), numero: val("cadNumero"),
        email: val("cadEmail"), telefone: val("cadTelefone"),
        tipo: val("cadTipo"), consentimento: true, consent_versao: "1.0"
      };
      var botao = formCadastro.querySelector('button[type="submit"]');
      var rotulo = botao ? botao.textContent : "";
      if (botao) { botao.disabled = true; botao.textContent = "Enviando…"; }

      obterTokenTurnstile().then(function (tsToken) {
        if (tsToken) corpo.turnstileToken = tsToken;
        return fetch("/api/cadastro/solicitar", {
          method: "POST", headers: { "Content-Type": "application/json" }, body: JSON.stringify(corpo)
        });
      }).then(function (r) {
        return r.json().then(function (d) { return { status: r.status, d: d }; });
      }).then(function (res) {
        if (res.status >= 200 && res.status < 300 && res.d && res.d.ok) {
          var msg = res.d.status === "auto_aprovado"
            ? "✓ Acesso liberado! Enviamos um e-mail para você definir a sua senha. Confira a caixa de entrada (e o spam)."
            : "✓ Solicitação enviada! A administração vai conferir os seus dados e você receberá o acesso por e-mail.";
          if (ok) { ok.textContent = msg; ok.classList.remove("oculto"); }
          formCadastro.reset();
        } else {
          var m = (res.d && res.d.mensagem) || (res.d && res.d.erro) || "Não consegui enviar agora. Tente novamente ou fale com a administração.";
          if (erro) { erro.textContent = m; erro.classList.remove("oculto"); }
        }
      }).catch(function () {
        if (erro) { erro.textContent = "Falha de conexão. Tente novamente em instantes."; erro.classList.remove("oculto"); }
      }).then(function () {
        if (botao) { botao.disabled = false; botao.textContent = rotulo; }
      });
    });
  }

  /* ============================================================
     CORAL ASSIST — base de respostas OFFLINE (fallback)
     O assistente responde pelo RAG real (/api/chat). Esta base local só
     é usada quando a rede falha, e a resposta é marcada como "modo offline".
     ============================================================ */
  var BASE = [
    {
      chaves: ["obra", "obras", "reforma", "furadeira", "furar", "quebra", "martelo", "barulho de obra", "ruido", "pedreiro", "domingo"],
      resposta: "<p>Obras e serviços com ruído só podem ser feitos nos seguintes horários:</p><ul><li><strong>Segunda a sexta:</strong> das 8h às 12h e das 14h às 18h</li><li><strong>Sábados:</strong> das 8h às 13h</li><li><strong>Domingos e feriados:</strong> proibido</li></ul><p>Alterações estruturais exigem apresentação de ART ou RRT, e a obra deve ser comunicada previamente pelo e-mail condominiocoralvillage@gmail.com.</p>",
      fonte: "Regimento Interno · Reformas e Obras"
    },
    {
      chaves: ["silencio", "silêncio", "barulho", "som alto", "vizinho barulhento", "sossego", "musica"],
      resposta: "<p>O horário de silêncio é:</p><ul><li><strong>Dias úteis:</strong> das 22h às 7h</li><li><strong>Sábados, domingos e feriados:</strong> das 22h às 9h</li></ul><p>Se o som incomodar, comunique a portaria — ela interfona para a unidade. Persistindo, é infração legal e a Polícia Militar pode ser acionada pelo 190.</p>",
      fonte: "Regimento Interno · Horário de Silêncio"
    },
    {
      chaves: ["piscina", "nadar", "vidro na piscina", "copo", "garrafa", "biquini", "sunga"],
      resposta: "<p>A piscina funciona de <strong>terça a domingo, das 8h às 23h</strong>. Segunda-feira fica fechada para tratamento e limpeza.</p><ul><li>Menores de 12 anos somente acompanhados</li><li><strong>Proibido vidro</strong> de qualquer tipo, sob pena de multa</li><li>Proibido som, animais, alimentos e mobiliário</li><li>Não circule pelo condomínio de biquíni, sunga ou sem camisa</li></ul>",
      fonte: "Regimento Interno · Áreas de Lazer"
    },
    {
      chaves: ["academia", "musculacao", "treinar", "fitness"],
      resposta: "<p>A academia funciona <strong>24 horas</strong>, todos os dias.</p><ul><li>Proibido o acesso de menores de 12 anos</li><li>De 12 a 16 anos, somente acompanhados de responsável</li><li>Proibida a entrada de animais</li></ul>",
      fonte: "Regimento Interno · Áreas de Lazer"
    },
    {
      chaves: ["animal", "animais", "cachorro", "cao", "gato", "pet", "coleira", "focinheira"],
      resposta: "<p>Animais são permitidos nas unidades. Nas áreas comuns:</p><ul><li>Obrigatório <strong>coleira e guia curta</strong></li><li>Raças consideradas perigosas devem usar <strong>focinheira</strong></li><li>O tutor deve recolher as fezes</li><li><strong>Proibidos</strong> nas áreas de lazer: piscina, salão de festas, churrasqueira, campinho e academia</li></ul>",
      fonte: "Regimento Interno · Animais"
    },
    {
      chaves: ["salao", "salão", "festa", "aniversario", "evento", "reservar salao"],
      resposta: "<p>O salão de festas comporta <strong>80 pessoas</strong>.</p><ul><li>Reserva de <strong>24 horas a 90 dias</strong> de antecedência</li><li>Taxa de <strong>20%</strong> da taxa condominial ordinária</li><li>Silêncio obrigatório a partir das 22h</li></ul><p>A reserva é feita pelo aplicativo GRUVI.</p>",
      fonte: "Regimento Interno · Reservas"
    },
    {
      chaves: ["churrasqueira", "churrasco", "espaco gourmet", "gourmet"],
      resposta: "<p>A churrasqueira funciona das <strong>8h às 22h</strong> e comporta <strong>11 pessoas</strong>.</p><ul><li>Reserva de <strong>5 a 60 dias</strong> de antecedência</li><li>Reserva sem taxa</li></ul><p>A reserva é feita pelo aplicativo GRUVI.</p>",
      fonte: "Regimento Interno · Reservas"
    },
    {
      chaves: ["car wash", "carwash", "lavar carro", "lavagem", "lavar o carro"],
      resposta: "<p>O car wash é reservado com <strong>48 horas</strong> de antecedência, para uso de até <strong>2 horas</strong>, <strong>sem taxa</strong>.</p><p>É proibido lavar veículos ou fazer reparos nas vagas da garagem.</p>",
      fonte: "Regimento Interno · Garagens e Reservas"
    },
    {
      chaves: ["espaco mulher", "espaço mulher", "sala das mulheres", "estetica", "estética", "beleza", "manicure", "cabelo", "massagem"],
      resposta: "<p>O <strong>Espaço Mulher</strong> é de uso exclusivo das moradoras, para estética e bem-estar (cadeira de massagem, lavagem de cabelo, escovação e manicure).</p><ul><li>Uso <strong>mediante reserva no app</strong>, com <strong>48h de antecedência</strong> e tempo mínimo de <strong>3 horas</strong>.</li><li>Horário: <strong>seg a sex das 8h às 17h</strong>; sábados e domingos das 8h às 14h.</li><li>Reserva <strong>sem taxa</strong>.</li><li>A chave é retirada na portaria; proibido uso comercial.</li></ul>",
      fonte: "Regimento Interno · Art. 169 e 170"
    },
    {
      chaves: ["taxa", "condominio quanto", "valor do condominio", "boleto", "mensalidade", "vencimento", "quanto pago"],
      resposta: "<p>Os valores da taxa condominial são informados aos moradores na <strong>área logada</strong> do portal.</p><p>Entre com o seu acesso para ver os valores, ou fale com a administração pelo WhatsApp <strong>(79) 98149-4415</strong>. A 2ª via do boleto é emitida no portal da DSC.</p>",
      fonte: "Administração · Coral Village Residence"
    },
    {
      chaves: ["garagem", "vaga", "estacionar", "estacionamento", "visitante"],
      resposta: "<p>Cada unidade tem <strong>uma vaga</strong> de uso exclusivo.</p><ul><li>Proibido alugar ou ceder a vaga a não residentes</li><li>Vagas de visitantes: por ordem de chegada, sem reserva</li><li>Proibido lavar veículos ou fazer reparos na garagem</li></ul>",
      fonte: "Regimento Interno · Garagens"
    },
    {
      chaves: ["lixo", "coleta", "descartar", "sacola"],
      resposta: "<p>A coleta de lixo acontece <strong>todos os dias da semana, inclusive sábados e domingos</strong>, na <strong>manhã (6h às 10h)</strong> e na <strong>tarde (14h às 15h30)</strong>.</p><p>Acondicione o lixo em sacos plásticos fechados nas lixeiras designadas nos corredores. Não deixe sacos no corredor fora do horário de coleta.</p><p>Dúvidas sobre a coleta? Fale com a portaria pelo WhatsApp <a href=\"https://wa.me/5579991058273\">(79) 99105-8273</a>.</p>",
      fonte: "Regimento Interno · Coleta de Lixo"
    },
    {
      chaves: ["mudanca", "mudança", "caminhao", "geladeira", "fogao", "entrega", "movel"],
      resposta: "<p>Mudanças são agendadas pelo aplicativo <strong>GRUVI</strong>.</p><p>A portaria <strong>não</strong> recebe eletrodomésticos de grande porte (geladeira, fogão, máquina de lavar) sem a presença do morador.</p>",
      fonte: "Guia do Morador · Mudanças e Entregas"
    },
    {
      chaves: ["multa", "penalidade", "advertencia", "recurso", "infracao"],
      resposta: "<p>O procedimento é gradual:</p><ul><li><strong>1ª ocorrência:</strong> advertência por escrito</li><li><strong>Reincidência:</strong> multa de 50% a 400% da cota condominial, conforme a gravidade, com direito de defesa</li></ul><p>Da multa, cabe recurso ao <strong>Conselho Consultivo</strong> em até <strong>5 dias úteis</strong> do recebimento, digitado, assinado e entregue ao Supervisor ou, na ausência dele, na portaria. O Conselho tem 10 dias para o parecer.</p>",
      fonte: "Regimento Interno · Arts. 268 a 271"
    },
    {
      chaves: ["sindico", "síndico", "subsindico", "conselho", "gestao", "quem administra", "mandato"],
      resposta: "<p>A gestão 2025–2027 é composta por:</p><ul><li><strong>Síndico:</strong> Tarcísio Rosa Malta</li><li><strong>Subsíndico:</strong> João Cosme Sena Sá</li><li><strong>Conselho Fiscal:</strong> Marilda Marques, Jéssica Santos e Eriberto Tavares Neto</li><li><strong>Conselho Consultivo:</strong> Mayra Caroline, Ana Carolina Menezes e David Anderson</li></ul><p>Mandato de 15/09/2025 a 15/09/2027. A convenção veda a candidatura de inquilinos ao cargo de síndico.</p>",
      fonte: "Convenção e Ata de Instalação de 15/09/2025"
    },
    {
      chaves: ["assembleia", "quorum", "quórum", "votacao", "votar", "alterar convencao"],
      resposta: "<p>Os quóruns principais são:</p><ul><li><strong>Alteração da convenção:</strong> 2/3 dos condôminos</li><li><strong>Destituição do síndico:</strong> 2/3 dos condôminos</li><li><strong>Obras úteis e voluptuárias:</strong> 2/3 dos condôminos</li><li><strong>Obras necessárias:</strong> independem de assembleia</li><li><strong>Regimento Interno:</strong> maioria simples dos presentes</li></ul>",
      fonte: "Convenção de Condomínio · Código Civil"
    },
    {
      chaves: ["garantia", "chamado", "infiltracao", "defeito", "construtora", "primasa", "assistencia"],
      resposta: "<p>Chamados de garantia são abertos junto à construtora <strong>PRIMASA</strong>:</p><ul><li>Portal do cliente (link na página Portais)</li><li>WhatsApp (79) 99610-6296</li><li>E-mail contato@primasaengenharia.com.br</li></ul><p>Os prazos por sistema estão no Anexo I — Tabela de Garantias.</p>",
      fonte: "Manual do Proprietário · Anexo I"
    },
    {
      chaves: ["gruvi", "aplicativo", "app", "cadastro", "acesso ao app"],
      resposta: "<p>O <strong>GRUVI</strong> é o aplicativo oficial do condomínio. Nele você reserva áreas, agenda mudanças e consulta atas, regimento e convenção.</p><p>Para liberar o acesso, atualize o cadastro com a administradora Excelência pelo WhatsApp (79) 98149-4415, enviando nome, CPF, bloco e unidade, e-mail, telefone e a matrícula do imóvel ou o contrato de locação.</p>",
      fonte: "Guia do Morador · App GRUVI"
    },
    {
      chaves: ["alugar", "aluguel", "inquilino", "locacao", "locatario"],
      resposta: "<p>Para alugar sua unidade, entregue à administradora uma cópia do contrato de locação <strong>autenticada em cartório</strong>. O prazo mínimo de locação é de <strong>12 meses</strong>.</p><p>Atenção: pela convenção, inquilinos <strong>não podem</strong> se candidatar ao cargo de síndico.</p>",
      fonte: "Convenção e Guia do Morador"
    },
    {
      chaves: ["rede de protecao", "pelicula", "fume", "cortina de vidro", "fachada", "chuveiro", "voltagem", "220"],
      resposta: "<p>Alterações permitidas na unidade:</p><ul><li>Rede de proteção: obrigatoriamente na cor <strong>preta</strong></li><li>Película (fumê): liberada em portas e janelas</li><li>Cortina de vidro: somente vidros <strong>transparentes</strong></li><li>Voltagem do chuveiro: <strong>220v</strong></li></ul>",
      fonte: "Guia do Morador · Alterações na Unidade"
    },
    {
      chaves: ["campinho", "futebol", "beach tennis", "quadra", "chuteira"],
      resposta: "<p><strong>Campinho:</strong> das 5h30 às 22h, uso obrigatório de chuteira. Segunda-feira interditado para manutenção.</p><p><strong>Beach tennis:</strong> das 5h30 às 22h, todos os dias, sem interdição fixa.</p>",
      fonte: "Regimento Interno · Áreas de Lazer"
    },
    {
      chaves: ["bloco", "bali", "capri", "maldivas", "quantas unidades", "192", "apartamentos", "metragem", "area do apartamento"],
      resposta: "<p>O Coral Village Residence tem <strong>192 apartamentos</strong> em três blocos: <strong>Bali</strong> (bloco 1), <strong>Capri</strong> (bloco 2) e <strong>Maldivas</strong> (bloco 3).</p><p>As unidades vão de aproximadamente <strong>83,78 m² a 109,37 m²</strong>. As unidades térreas têm metragem maior.</p>",
      fonte: "Convenção · Quadro de Áreas"
    },
    {
      chaves: ["emergencia", "policia", "samu", "bombeiro", "190", "192", "193", "portaria"],
      resposta: "<p>Telefones de emergência:</p><ul><li><strong>Polícia Militar:</strong> 190</li><li><strong>SAMU:</strong> 192</li><li><strong>Bombeiros:</strong> 193</li><li><strong>Portaria (24h):</strong> (79) 99105-8273</li></ul><p>Ao acionar um serviço externo, avise também a portaria.</p>",
      fonte: "Guia do Morador · Telefones Úteis"
    }
  ];

  // Sugestões de perguntas mais frequentes. `logado:true` só aparece com login
  // (ex.: valores financeiros, que o assistente público não responde).
  var SUGESTOES = [
    { texto: "Posso fazer obra no sábado?" },
    { texto: "Qual o horário da piscina?" },
    { texto: "Como reservo o salão de festas?" },
    { texto: "Posso instalar um segundo ar-condicionado?" },
    { texto: "Posso ter animais no apartamento?" },
    { texto: "Como funciona a cortina de vidro na varanda?" },
    { texto: "Quanto custa a taxa de condomínio?", logado: true }
  ];

  var SAUDACAO = "<p>Olá! Sou o <strong>Coral Assist</strong>, o assistente do Coral Village Residence.</p><p>Posso responder sobre normas de convivência, horários das áreas comuns, reservas, taxas, garantias e procedimentos do condomínio. Toda resposta indica o documento de origem.</p><p>O que você quer saber?</p>";

  var SEM_RESPOSTA = "<p>Não encontrei essa informação nos documentos que consulto hoje.</p><p>Sugiro falar com a administração pelo WhatsApp <strong>(79) 98149-4415</strong> ou com a portaria pelo <strong>(79) 99105-8273</strong>. Prefiro dizer que não sei a arriscar uma resposta errada.</p>";

  // Endpoint do backend do Coral Assist (Worker Cloudflare) — RAG real
  // (Supabase + OpenAI), com streaming e memória de conversa. Em falha de rede,
  // o site cai para a base local (marcada como "modo offline") — nunca inventa.
  var API_CHAT = "/api/chat";

  function normalizar(texto) {
    return texto.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
  }

  function buscarResposta(pergunta) {
    var alvo = normalizar(pergunta);
    var melhor = null;
    var melhorNota = 0;

    BASE.forEach(function (item) {
      var nota = 0;
      item.chaves.forEach(function (chave) {
        var termo = normalizar(chave);
        if (alvo.indexOf(termo) !== -1) nota += termo.length;
      });
      if (nota > melhorNota) {
        melhorNota = nota;
        melhor = item;
      }
    });

    return melhorNota >= 3 ? melhor : null;
  }

  // Sanitiza o HTML vindo do backend: mantém só uma lista de tags segura,
  // remove atributos perigosos (on*, style) e força links externos seguros.
  // Defesa contra HTML malicioso que pudesse chegar via conteúdo indexado.
  function limparHtml(html) {
    var permitidas = { P: 1, UL: 1, OL: 1, LI: 1, STRONG: 1, EM: 1, B: 1, I: 1, BR: 1, A: 1 };
    // DOMParser monta um documento inerte: <img onerror> e afins nao executam
    // durante a limpeza, como acontecia com innerHTML numa div do documento.
    var raiz = htmlInerte(html);
    (function limpar(no) {
      Array.prototype.slice.call(no.childNodes).forEach(function (filho) {
        if (filho.nodeType === 1) {
          if (!permitidas[filho.tagName]) {
            filho.replaceWith(document.createTextNode(filho.textContent));
            return;
          }
          Array.prototype.slice.call(filho.attributes).forEach(function (attr) {
            var ok = filho.tagName === "A" && attr.name.toLowerCase() === "href" &&
              /^https?:/i.test(attr.value);
            if (!ok) filho.removeAttribute(attr.name);
          });
          if (filho.tagName === "A") {
            filho.setAttribute("target", "_blank");
            filho.setAttribute("rel", "noopener noreferrer");
          }
          limpar(filho);
        } else if (filho.nodeType !== 3) {
          filho.remove();
        }
      });
    })(raiz);
    return raiz.innerHTML;
  }

  // Texto puro a partir de HTML (para o preview enquanto a resposta faz streaming
  // — evita mostrar tags/parciais quebradas) e para guardar no histórico.
  function textoDeHtml(html) {
    return (htmlInerte(html).textContent || "").trim();
  }
  function htmlInerte(html) {
    return new DOMParser().parseFromString("<!doctype html><body>" + String(html || ""), "text/html").body;
  }
  function escaparTexto(t) {
    return String(t == null ? "" : t).replace(/[&<>]/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;" }[c];
    });
  }

  // Selo de fontes: lista os documentos/artigos citados (reusa o estilo .fonte).
  // `fontes` é o array rico (nível de artigo); cai para `fonte` (string) quando
  // vier da base local. `offline` sinaliza resposta do fallback sem rede.
  function montarFontes(fontes, fonte, offline) {
    var itens = (fontes && fontes.length) ? fontes : (fonte ? [fonte] : []);
    var selo = "";
    if (itens.length) {
      selo += '<span class="fonte">' + ICONE_FONTE + itens.map(escaparTexto).join(" · ") + "</span>";
    }
    if (offline) {
      selo += '<span class="fonte" style="opacity:.7">modo offline — confirme com a administração</span>';
    }
    return selo;
  }

  // Decide a origem da resposta: backend RAG (se configurado) ou base local.
  // Sempre resolve a promessa; em falha de rede cai para a base local e,
  // não achando nada, o chamador exibe SEM_RESPOSTA. Nunca inventa.
  // Token da sessão (se logado) — enviado ao chat para liberar o nível 'morador'
  // (conteúdo com valores financeiros). Sem login, a IA responde só o público.
  function tokenSessao() {
    try {
      if (!temSessaoValida()) return "";
      var s = JSON.parse(localStorage.getItem(CHAVE_SESSAO));
      return (s && s.access_token) || (s && s.currentSession && s.currentSession.access_token) || "";
    } catch (e) { return ""; }
  }

  // ---- Turnstile (anti-bot só para anônimo; inerte se não configurado) ----
  var TS_SITEKEY;                       // undefined=não buscado, null=off, string=ativo
  var TS_WIDGET_ID = null, TS_RESOLVE = null;
  function carregarScriptTurnstile() {
    return new Promise(function (res, rej) {
      if (window.turnstile) return res();
      var s = document.createElement("script");
      s.src = "https://challenges.cloudflare.com/turnstile/v0/api.js";
      s.async = true; s.defer = true;
      s.onload = function () { res(); };
      s.onerror = function () { rej(new Error("turnstile")); };
      document.head.appendChild(s);
    });
  }
  function siteKeyTurnstile() {
    if (TS_SITEKEY !== undefined) return Promise.resolve(TS_SITEKEY);
    return fetch("/api/turnstile/site").then(function (r) { return r.json(); })
      .then(function (d) { TS_SITEKEY = (d && d.chave) || null; return TS_SITEKEY; })
      .catch(function () { TS_SITEKEY = null; return null; });
  }
  function obterTokenTurnstile() {
    if (temSessaoValida()) return Promise.resolve("");   // logado não precisa
    return siteKeyTurnstile().then(function (key) {
      if (!key || !window.crypto) return "";
      return carregarScriptTurnstile().then(function () {
        var cont = document.getElementById("ts-container");
        if (!cont) { cont = document.createElement("div"); cont.id = "ts-container"; document.body.appendChild(cont); }
        return new Promise(function (resolve) {
          TS_RESOLVE = resolve;
          try {
            if (TS_WIDGET_ID === null) {
              TS_WIDGET_ID = window.turnstile.render(cont, {
                sitekey: key, execution: "execute", appearance: "interaction-only",
                callback: function (t) { var f = TS_RESOLVE; TS_RESOLVE = null; if (f) f(t); },
                "error-callback": function () { var f = TS_RESOLVE; TS_RESOLVE = null; if (f) f(""); },
                "timeout-callback": function () { var f = TS_RESOLVE; TS_RESOLVE = null; if (f) f(""); }
              });
            } else {
              window.turnstile.reset(TS_WIDGET_ID);
            }
            window.turnstile.execute(TS_WIDGET_ID);
          } catch (e) { TS_RESOLVE = null; resolve(""); }
        });
      }).catch(function () { return ""; });
    });
  }

  function obterResposta(pergunta, historico, onDelta) {
    historico = historico || [];
    if (!API_CHAT) {
      return new Promise(function (resolve) {
        setTimeout(function () {
          var achado = buscarResposta(pergunta);
          resolve(achado ? { resposta: achado.resposta, fonte: achado.fonte, offline: true } : null);
        }, 500 + Math.min(pergunta.length * 12, 700));
      });
    }
    var cabecalhos = { "Content-Type": "application/json" };
    var tk = tokenSessao();
    if (tk) cabecalhos["Authorization"] = "Bearer " + tk;
    return obterTokenTurnstile().then(function (tsToken) {
      var corpo = { pergunta: pergunta, historico: historico, stream: true };
      if (tsToken) corpo.turnstileToken = tsToken;
      return fetch(API_CHAT, { method: "POST", headers: cabecalhos, body: JSON.stringify(corpo) });
    }).then(function (r) {
      // 429 = limite de perguntas: mostra a mensagem educada (não cai na base local).
      if (r.status === 429) {
        return r.json().then(function (d) {
          return { limite: true, resposta: "<p>" + limparHtml((d && d.mensagem) || "Muitas perguntas em pouco tempo. Aguarde alguns minutos.") + "</p>", fontes: [] };
        });
      }
      // 403 turnstile = falhou a verificação anti-robô.
      if (r.status === 403) {
        return r.json().then(function (d) {
          if (d && d.turnstile) return { limite: true, resposta: "<p>" + limparHtml(d.mensagem || "Verificação de segurança falhou. Recarregue a página.") + "</p>", fontes: [] };
          throw new Error("http 403");
        });
      }
      if (!r.ok) throw new Error("http " + r.status);
      // Streaming (NDJSON) quando o navegador suporta; senão, cai no JSON único.
      if (r.body && r.body.getReader) return lerFluxo(r, onDelta);
      return r.json().then(function (d) {
        if (d && d.resposta) return { resposta: limparHtml(d.resposta), fontes: d.fontes || [], fonte: d.fonte || "" };
        return null;
      });
    }).catch(function () {
      var achado = buscarResposta(pergunta);
      return achado ? { resposta: achado.resposta, fonte: achado.fonte, offline: true } : null;
    });
  }

  // Lê o fluxo NDJSON do backend: {d:"delta"}* seguido de {done:true, fonte, fontes}.
  // Chama onDelta(textoParcialPuro) enquanto cresce; resolve com o HTML final
  // sanitizado + fontes. Sem conteúdo ("não sei"), resolve null.
  function lerFluxo(r, onDelta) {
    var reader = r.body.getReader();
    var dec = new TextDecoder();
    var buffer = "", full = "", meta = {};
    function passo() {
      return reader.read().then(function (res) {
        if (res.done) return finalizar();
        buffer += dec.decode(res.value, { stream: true });
        var idx;
        while ((idx = buffer.indexOf("\n")) >= 0) {
          var linha = buffer.slice(0, idx); buffer = buffer.slice(idx + 1);
          linha = linha.trim();
          if (!linha) continue;
          var j; try { j = JSON.parse(linha); } catch (e) { continue; }
          if (j.d) { full += j.d; if (onDelta) onDelta(textoDeHtml(full)); }
          if (j.done) meta = j;
        }
        return passo();
      });
    }
    function finalizar() {
      if (!full) return null;
      return { resposta: limparHtml(full), fontes: meta.fontes || [], fonte: meta.fonte || "" };
    }
    return passo();
  }

  var ICONE_FONTE = '<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round"><path d="M6 2.5h8L19 8v13.5H6V2.5Z"/><path d="M14 2.5V8h5"/></svg>';

  // Botão de sinalizar: só aparece quando o servidor já tem onde guardar.
  var SINALIZAR_ATIVO;
  function sinalizarAtivo() {
    if (!SINALIZAR_ATIVO) SINALIZAR_ATIVO = fetch("/api/ia/sinalizar").then(function (r) { return r.json(); })
      .then(function (d) { return !!(d && d.ativo); }).catch(function () { return false; });
    return SINALIZAR_ATIVO;
  }
  function oferecerSinalizar(bolha, pergunta, resposta) {
    sinalizarAtivo().then(function (ativo) {
      if (!ativo) return;
      var caixa = document.createElement("div");
      caixa.className = "sinalizar";
      caixa.innerHTML = '<button type="button">Sinalizar resposta</button>';
      bolha.appendChild(caixa);
      caixa.firstChild.addEventListener("click", function () {
        caixa.innerHTML = '<label>O que está errado? (opcional)<input type="text" maxlength="500"></label>' +
          '<button type="button">Enviar</button><span role="status"></span>';
        var campo = caixa.querySelector("input"), botao = caixa.querySelector("button"), aviso = caixa.querySelector("span");
        campo.focus();
        botao.scrollIntoView({ block: "nearest" });
        botao.addEventListener("click", function () {
          var cab = { "Content-Type": "application/json" }, tk = tokenSessao();
          if (tk) cab["Authorization"] = "Bearer " + tk;
          botao.disabled = true; aviso.textContent = "Enviando…";
          fetch("/api/ia/sinalizar", { method: "POST", headers: cab,
            body: JSON.stringify({ pergunta: pergunta, resposta: resposta, motivo: campo.value }) })
            .then(function (r) { return r.json().catch(function () { return {}; }).then(function (d) { return { ok: r.ok, d: d }; }); })
            .catch(function () { return { ok: false, d: { mensagem: "Sem conexão. Tente de novo." } }; })
            .then(function (r) {
              if (r.ok) { caixa.textContent = "Obrigado. A gestão vai conferir esta resposta."; return; }
              botao.disabled = false; aviso.textContent = r.d.mensagem || "Não foi possível enviar agora. Tente de novo.";
            });
        });
      });
    });
  }

  function criarConversa(idCorpo, idForm, idEntrada, idSugestoes) {
    var corpo = document.getElementById(idCorpo);
    if (!corpo) return null;
    var form = document.getElementById(idForm);
    var entrada = document.getElementById(idEntrada);
    var caixaSugestoes = document.getElementById(idSugestoes);
    var iniciado = false;

    function rolar() {
      corpo.scrollTop = corpo.scrollHeight;
    }

    function adicionar(classe, html) {
      var balao = document.createElement("div");
      balao.className = "msg " + classe;
      balao.innerHTML = html;
      corpo.appendChild(balao);
      rolar();
      return balao;
    }

    var historico = [];

    function responder(pergunta) {
      adicionar("eu", pergunta.replace(/</g, "&lt;"));

      var espera = document.createElement("div");
      espera.className = "digitando";
      espera.innerHTML = "<i></i><i></i><i></i>";
      corpo.appendChild(espera);
      rolar();

      // Trocas anteriores (sem a pergunta atual) para o follow-up funcionar.
      var envio = historico.slice(-6);
      var bolha = null;
      function aoDelta(textoParcial) {
        if (espera.parentNode) espera.remove();
        if (!bolha) bolha = adicionar("bot", "");
        bolha.innerHTML = escaparTexto(textoParcial) + '<span class="cursor" aria-hidden="true">▍</span>';
        rolar();
      }

      obterResposta(pergunta, envio, aoDelta).then(function (achado) {
        if (espera.parentNode) espera.remove();
        if (!bolha) bolha = adicionar("bot", "");
        if (achado && achado.limite) {
          bolha.innerHTML = achado.resposta;
        } else if (achado && achado.resposta) {
          bolha.innerHTML = achado.resposta + montarFontes(achado.fontes, achado.fonte, achado.offline);
          historico.push({ papel: "user", texto: pergunta });
          historico.push({ papel: "assistant", texto: textoDeHtml(achado.resposta) });
          if (historico.length > 12) historico = historico.slice(-12);
        } else {
          bolha.innerHTML = SEM_RESPOSTA;
        }
        if (!achado || !achado.limite) oferecerSinalizar(bolha, pergunta, achado && achado.resposta || SEM_RESPOSTA);
        rolar();
      });
    }

    function montarSugestoes() {
      if (!caixaSugestoes) return;
      caixaSugestoes.innerHTML = "";
      var logado = temSessaoValida();
      SUGESTOES.filter(function (s) { return !s.logado || logado; }).forEach(function (s) {
        var texto = s.texto;
        var botao = document.createElement("button");
        botao.type = "button";
        botao.textContent = texto;
        botao.addEventListener("click", function () {
          responder(texto);
          caixaSugestoes.innerHTML = "";
        });
        caixaSugestoes.appendChild(botao);
      });
    }

    function iniciar() {
      if (iniciado) return;
      iniciado = true;
      adicionar("bot", SAUDACAO);
      montarSugestoes();
    }

    if (form) {
      form.addEventListener("submit", function (evento) {
        evento.preventDefault();
        var texto = entrada.value.trim();
        if (!texto) return;
        entrada.value = "";
        if (caixaSugestoes) caixaSugestoes.innerHTML = "";
        responder(texto);
      });
    }

    return { iniciar: iniciar };
  }

  /* Widget flutuante */
  var conversaWidget = criarConversa("assistCorpo", "assistForm", "assistEntrada", "assistSugestoes");
  var lanca = document.getElementById("assistLanca");
  var painel = document.getElementById("assistPainel");
  var fechar = document.getElementById("assistFechar");

  if (lanca && painel && conversaWidget) {
    lanca.addEventListener("click", function () {
      painel.setAttribute("aberto", "");
      lanca.style.display = "none";
      conversaWidget.iniciar();
      var campo = document.getElementById("assistEntrada");
      if (campo && !ehTouch.matches) campo.focus();
    });
    fechar.addEventListener("click", function () {
      painel.removeAttribute("aberto");
      lanca.style.display = "";
    });
    document.addEventListener("keydown", function (evento) {
      if (evento.key === "Escape" && painel.hasAttribute("aberto")) {
        painel.removeAttribute("aberto");
        lanca.style.display = "";
      }
    });
  }

  /* Página dedicada */
  var conversaPagina = criarConversa("assistCorpoFull", "assistFormFull", "assistEntradaFull", "assistSugestoesFull");
  if (conversaPagina) conversaPagina.iniciar();

  /* ---------- Animação das barras quando visíveis ---------- */
  var grafico = document.getElementById("graficoDespesas");
  if (grafico && "IntersectionObserver" in window) {
    var observador = new IntersectionObserver(function (entradas) {
      entradas.forEach(function (entrada) {
        if (!entrada.isIntersecting) return;
        animarBarras(entrada.target);
        observador.unobserve(entrada.target);
      });
    }, { threshold: 0.2 });
    observador.observe(grafico);
  }

  /* ---------- Sessão: botão de acesso + auto-preenchimento de formulários ---------- */
  function decodificarJwt(token) {
    try {
      var p = token.split(".")[1].replace(/-/g, "+").replace(/_/g, "/");
      return JSON.parse(decodeURIComponent(escape(atob(p))));
    } catch (e) { return null; }
  }
  function preencherSeVazio(id, valor) {
    var el = document.getElementById(id);
    if (el && !el.value && valor) el.value = valor;
  }
  function escNome(t) {
    return String(t == null ? "" : t).replace(/[&<>"]/g, function (c) {
      return { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;" }[c];
    });
  }
  (function () {
    var botoes = document.querySelectorAll("[data-acesso]");
    var bruto;
    try { bruto = localStorage.getItem(CHAVE_SESSAO); } catch (e) { return; }
    if (!bruto) return;
    var s; try { s = JSON.parse(bruto); } catch (e) { return; }
    var exp = (s && s.expires_at) || (s && s.currentSession && s.currentSession.expires_at) || 0;
    if (exp && exp * 1000 <= Date.now()) return; // sessão expirada
    // dados da sessão (nome/e-mail) para o indicador de logado e o auto-preenchimento
    var token = (s && s.access_token) || (s && s.currentSession && s.currentSession.access_token);
    var dados = token ? decodificarJwt(token) : null;
    var nome = dados && dados.user_metadata && dados.user_metadata.nome;
    var primeiro = nome ? String(nome).trim().split(/\s+/)[0] : "";
    // botões de acesso viram "Minha área" e apontam ao painel. O botão do
    // cabeçalho (#btnAcesso) mostra "● Nome" (verde) deixando claro que está logado.
    for (var i = 0; i < botoes.length; i++) {
      botoes[i].setAttribute("href", "painel.html");
      if (botoes[i].id === "btnAcesso") {
        botoes[i].innerHTML = '<span style="color:#2fb344" aria-hidden="true">●</span> ' +
          escNome(primeiro || "Minha área");
        botoes[i].setAttribute("title", "Você está logado — abrir Minha área");
      } else {
        botoes[i].textContent = botoes[i].getAttribute("data-acesso-logado") || "Minha área";
      }
    }
    if (dados) {
      preencherSeVazio("nome", nome);
      preencherSeVazio("retorno", dados.email);
    }
  })();
})();

/* PWA — botão "Instalar app" (aparece só quando o navegador permite instalar).
   Fica no canto inferior esquerdo: o direito é do botão do Coral Assist.
   Fechado pelo "×", volta só depois de 15 dias. */
(function () {
  var dp = null, caixa = null, CHAVE = "pwa_instalar_fechado_ate";
  function dispensado() {
    try { return Number(localStorage.getItem(CHAVE) || 0) > Date.now(); } catch (e) { return false; }
  }
  function remover() { if (caixa) { caixa.remove(); caixa = null; } }
  function criarBotao() {
    if (caixa || dispensado()) return;
    caixa = document.createElement("div");
    caixa.className = "pwa-instalar";
    var btn = document.createElement("button");
    btn.type = "button"; btn.className = "pwa-instalar-btn"; btn.textContent = "📲 Instalar app";
    var fechar = document.createElement("button");
    fechar.type = "button"; fechar.className = "pwa-instalar-fechar"; fechar.setAttribute("aria-label", "Fechar"); fechar.textContent = "×";
    btn.addEventListener("click", function () {
      if (!dp) return;
      dp.prompt();
      dp.userChoice.finally(function () { dp = null; remover(); });
    });
    fechar.addEventListener("click", function () {
      try { localStorage.setItem(CHAVE, String(Date.now() + 15 * 86400000)); } catch (e) {}
      remover();
    });
    caixa.appendChild(btn); caixa.appendChild(fechar);
    (document.body || document.documentElement).appendChild(caixa);
  }
  // Aberto pelo app (Play ou atalho instalado), nao ha o que instalar.
  var noApp = matchMedia("(display-mode: standalone), (display-mode: fullscreen)").matches ||
    document.referrer.indexOf("android-app://") === 0;
  window.addEventListener("beforeinstallprompt", function (e) {
    e.preventDefault();
    if (noApp) return;
    dp = e; criarBotao();
  });
  window.addEventListener("appinstalled", remover);
})();
