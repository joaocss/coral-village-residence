// Testes do Worker (src/index.js) com banco, e-mail e IA simulados: nada sai da maquina.
// Nomes ficticios. Rode: node --test db/testes/api.test.mjs
import test from "node:test"; import assert from "node:assert/strict";
import worker from "../../src/index.js";

const U_SINDICO = "00000000-0000-4000-8000-000000000001", U_MORADOR = "00000000-0000-4000-8000-000000000002";
const U_OUTRO = "00000000-0000-4000-8000-000000000003";
const USUARIOS = {
  sindico: { id: U_SINDICO, email: "sindico@exemplo.test", user_metadata: { nome: "Sindico Teste" } },
  morador: { id: U_MORADOR, email: "morador@exemplo.test" }
};
const PAPEIS = { [U_SINDICO]: "sindico", [U_MORADOR]: "morador" };
const env = { SUPABASE_URL: "http://banco.test", SUPABASE_SERVICE_KEY: "chave", RESEND_API_KEY: "r", OPENAI_API_KEY: "o",
  ORIGEM_PERMITIDA: "http://site.test", ASSETS: { fetch: async () => new Response("<html></html>", { headers: { "Content-Type": "text/html" } }) } };
const realFetch = globalThis.fetch, realLog = console.log;

// Cada teste diz o que o banco responde (extra); o resto devolve vazio e conta as chamadas.
function simular(extra) {
  const chamadas = [];
  globalThis.fetch = async (u, o) => {
    const url = String(u.url || u), metodo = (o && o.method) || "GET";
    let corpo = null; try { corpo = o && o.body ? JSON.parse(o.body) : null; } catch (e) { corpo = String(o.body); }
    const c = { url, metodo, corpo }; chamadas.push(c);
    if (url.includes("/auth/v1/user")) {
      const token = ((o.headers.Authorization || "").replace("Bearer ", ""));
      return USUARIOS[token] ? Response.json(USUARIOS[token]) : new Response("{}", { status: 401 });
    }
    if (url.includes("/rest/v1/perfis?select=papel,ativo&id=eq.")) {
      const papel = PAPEIS[url.split("id=eq.")[1]];
      return Response.json(papel ? [{ papel: papel, ativo: true }] : []);
    }
    if (url.includes("api.openai.com/v1/embeddings")) return Response.json({ data: corpo.input.map(() => ({ embedding: [0.1] })) });
    const r = extra ? await extra(c) : undefined;
    if (r instanceof Response) return r;
    if (r !== undefined) return Response.json(r);
    if (url.includes("api.resend.com")) return Response.json({ id: "e" });
    return Response.json(metodo === "GET" ? [] : [{ id: 99 }]);
  };
  return chamadas;
}
function chamar(caminho, corpo, token, metodo) {
  const cab = { "Content-Type": "application/json" }; if (token) cab.Authorization = "Bearer " + token;
  return worker.fetch(new Request("http://site.test" + caminho, { method: metodo || "POST", headers: cab,
    body: metodo === "GET" ? undefined : JSON.stringify(corpo || {}) }), env, { waitUntil() {} });
}
const emails = (chamadas) => chamadas.filter((c) => c.url.includes("api.resend.com"));
const posts = (chamadas, tabela) => chamadas.filter((c) => c.metodo === "POST" && c.url.includes("/rest/v1/" + tabela));
test.afterEach(() => { globalThis.fetch = realFetch; console.log = realLog; });

const pedido = { id: 5, status: "pendente", nome: "Maria Teste", cpf: "00000000000", email: "maria@exemplo.test",
  unidade_id: 11, morador_id: null, tipo: "proprietario", consent_versao: "1.0" };
const decidirExtra = (pedidoAtual, moradores) => (c) => {
  if (c.url.includes("/rest/v1/cadastros_solicitacoes?id=eq.") && c.metodo === "GET") return [pedidoAtual];
  if (c.url.includes("/auth/v1/invite")) return { id: U_OUTRO };
  if (c.url.includes("/rest/v1/moradores?select=id,email,cpf,tipo&user_id=is.null")) return moradores || [];
  if (c.url.includes("/rest/v1/perfis") && c.metodo === "POST") return new Response("", { status: 201 });
};

test("9/31: dependente aprovado continua dependente; sem tipo vira proprietario", async () => {
  for (const [tipo, esperado] of [["dependente", "dependente"], ["inquilino", "inquilino"], ["proprietario", "proprietario"], [null, "proprietario"]]) {
    const ch = simular(decidirExtra(Object.assign({}, pedido, { tipo: tipo })));
    const r = await chamar("/api/cadastro/decidir", { id: 5, decisao: "aprovar" }, "sindico");
    assert.equal(r.status, 200);
    assert.equal(posts(ch, "moradores")[0].corpo.tipo, esperado, String(tipo));
  }
});

test("44: sem CPF no cadastro, liga ao morador da unidade com o mesmo e-mail e sem login", async () => {
  const ch = simular(decidirExtra(pedido, [{ id: 2, email: "MARIA@exemplo.test", cpf: null, tipo: "proprietario" }, { id: 3, email: "outra@exemplo.test" }]));
  const r = await chamar("/api/cadastro/decidir", { id: 5, decisao: "aprovar" }, "sindico");
  assert.equal(r.status, 200);
  assert.equal(posts(ch, "moradores").length, 0, "nao cria segundo morador");
  const liga = ch.find((c) => c.metodo === "PATCH" && c.url.includes("/rest/v1/moradores?id=eq.2"));
  assert.equal(liga.corpo.user_id, U_OUTRO); assert.equal(liga.corpo.cpf, pedido.cpf);
  assert.ok(!("telefone" in liga.corpo), "nao apaga o telefone da planilha");
  assert.equal(ch.find((c) => c.metodo === "PATCH" && c.url.includes("cadastros_solicitacoes")).corpo.morador_id, 2);
});

test("44: dois cadastros com o mesmo e-mail na unidade nao ligam sozinhos", async () => {
  const ch = simular(decidirExtra(pedido, [{ id: 2, email: "maria@exemplo.test" }, { id: 3, email: "maria@exemplo.test" }]));
  await chamar("/api/cadastro/decidir", { id: 5, decisao: "aprovar" }, "sindico");
  assert.equal(posts(ch, "moradores").length, 1);
});

test("44: mesmo e-mail com outro tipo ou outro CPF e outra pessoa: cria cadastro proprio", async () => {
  for (const [tipo, cadastro] of [["dependente", { cpf: null, tipo: "proprietario" }], ["proprietario", { cpf: "22222222222", tipo: "proprietario" }]]) {
    const ch = simular(decidirExtra(Object.assign({}, pedido, { tipo: tipo }), [Object.assign({ id: 2, email: "maria@exemplo.test" }, cadastro)]));
    await chamar("/api/cadastro/decidir", { id: 5, decisao: "aprovar" }, "sindico");
    assert.equal(posts(ch, "moradores").length, 1);
    assert.equal(ch.filter((c) => c.metodo === "PATCH" && c.url.includes("/rest/v1/moradores")).length, 0);
  }
});

test("33: aprovar e recusar cadastro vao para a auditoria sem CPF nem e-mail", async () => {
  for (const decisao of ["aprovar", "recusar"]) {
    const ch = simular(decidirExtra(pedido));
    await chamar("/api/cadastro/decidir", { id: 5, decisao: decisao }, "sindico");
    const a = posts(ch, "auditoria")[0].corpo;
    assert.equal(a.ator_id, U_SINDICO); assert.equal(a.papel, "sindico"); assert.equal(a.entidade, "cadastro"); assert.equal(a.entidade_id, 5);
    assert.ok(!/00000000000|maria@exemplo/.test(a.descricao), a.descricao);
  }
});

const loginAlvo = { nome: "Ana Teste", email: "ana@exemplo.test", papel: "morador", ativo: true, unidade_id: 7 };
const adminExtra = (c) => {
  if (c.url.includes("/rest/v1/perfis?select=papel&id=eq.")) return [{ papel: "morador" }];
  if (c.url.includes("/rest/v1/perfis?select=nome,email,papel,ativo,unidade_id")) return [loginAlvo];
  if (c.url.includes("/rest/v1/perfis?id=eq.") && c.metodo !== "GET") return new Response(null, { status: 204 });
  if (c.url.includes("/auth/v1/admin/users") ) return Response.json({});
};

test("40: gestor nao muda o proprio papel nem se desativa, mas pode mudar a propria unidade", async () => {
  let ch = simular(adminExtra);
  assert.equal((await chamar("/api/admin/atualizar", { id: U_SINDICO, papel: "morador" }, "sindico")).status, 400);
  assert.equal((await chamar("/api/admin/atualizar", { id: U_SINDICO, ativo: false }, "sindico")).status, 400);
  USUARIOS.letras = { id: "abcdef00-0000-4000-8000-00000000000a", email: "letras@exemplo.test", user_metadata: { nome: "Nome Forjado" } }; PAPEIS[USUARIOS.letras.id] = "sindico";
  assert.equal((await chamar("/api/admin/atualizar", { id: USUARIOS.letras.id.toUpperCase(), papel: "morador" }, "letras")).status, 400);
  assert.equal(ch.filter((c) => c.metodo === "PATCH").length, 0);
  ch = simular(adminExtra);
  assert.equal((await chamar("/api/admin/atualizar", { id: U_SINDICO, unidade_id: 3 }, "sindico")).status, 200);
});

test("33: atualizar e excluir login gravam quem fez e papel antes e depois", async () => {
  let ch = simular(adminExtra);
  assert.equal((await chamar("/api/admin/atualizar", { id: U_OUTRO, papel: "supervisor" }, "sindico")).status, 200);
  let a = posts(ch, "auditoria")[0].corpo;
  assert.equal(a.ator_id, U_SINDICO); assert.equal(a.papel, "sindico"); assert.equal(a.acao, "atualizar");
  assert.match(a.descricao, /papel morador para supervisor/);
  assert.ok(!a.descricao.includes("ana@exemplo.test") && !a.ator_nome.includes("sindico@exemplo.test"));
  ch = simular(adminExtra);
  assert.equal((await chamar("/api/admin/excluir", { id: U_OUTRO }, "sindico")).status, 200);
  a = posts(ch, "auditoria")[0].corpo;
  assert.equal(a.acao, "excluir"); assert.match(a.descricao, /papel morador/);
  assert.ok(!a.descricao.includes("ana@exemplo.test"));
});

test("33: criar login grava na auditoria; falha na auditoria nao derruba a acao", async () => {
  const criar = (c) => {
    if (c.url.includes("/auth/v1/admin/users")) return Response.json({ id: U_OUTRO });
    if (c.url.includes("/rest/v1/perfis") && c.metodo === "POST") return new Response("", { status: 201 });
    if (c.url.includes("/rest/v1/auditoria")) return new Response("{}", { status: 500 });
  };
  console.log = () => {};
  let ch = simular(criar);
  const r = await chamar("/api/admin/criar", { email: "novo@exemplo.test", papel: "morador", nome: "Novo Teste", senha: "senha-teste-1" }, "sindico");
  assert.equal(r.status, 200);
  const a = posts(ch, "auditoria")[0].corpo;
  assert.equal(a.acao, "registrar"); assert.match(a.descricao, /Login criado com senha/);
  assert.ok(!a.descricao.includes("novo@exemplo.test"));
});

const pedidoNovo = { nome: "Carlos Teste", cpf: "111.111.111-11", email: "carlos@exemplo.test", bloco_nome: "Bali", numero: "101", consentimento: true };
const solicitarExtra = (pendentesIguais, pendentesNaHora) => (c) => {
  if (c.url.includes("select=email,cpf&status=eq.pendente&email=eq.")) return pendentesIguais === true ? [{ email: "carlos@exemplo.test", cpf: "11111111111" }] : [];
  if (c.url.includes("select=email,cpf&status=eq.pendente&cpf=eq.")) return pendentesIguais ? [{ email: pendentesIguais === true ? "carlos@exemplo.test" : pendentesIguais, cpf: "11111111111" }] : [];
  if (c.url.includes("criado_em=gte.")) return Array.from({ length: pendentesNaHora }, (_, i) => ({ id: i }));
  if (c.url.includes("select=email&papel=in.")) return [{ email: "gestor@exemplo.test" }];
};

test("29: pedido pendente repetido nao grava nem avisa e responde igual", async () => {
  const ch = simular(solicitarExtra(true, 0));
  const r = await chamar("/api/cadastro/solicitar", pedidoNovo);
  assert.deepEqual(await r.json(), { ok: true, status: "pendente" });
  assert.equal(posts(ch, "cadastros_solicitacoes").length, 0); assert.equal(emails(ch).length, 0);
});

test("29: mesmo CPF com outro e-mail aparece para a gestao com a observacao, sem novo aviso", async () => {
  const ch = simular(solicitarExtra("outro@exemplo.test", 0));
  await chamar("/api/cadastro/solicitar", pedidoNovo);
  assert.match(posts(ch, "cadastros_solicitacoes")[0].corpo.motivo_match, /outro pedido pendente com o mesmo CPF/); assert.equal(emails(ch).length, 0);
});

test("29: pedido novo grava e avisa; acima de 5 pendentes na hora grava sem avisar", async () => {
  let ch = simular(solicitarExtra(false, 0));
  await chamar("/api/cadastro/solicitar", pedidoNovo);
  assert.equal(posts(ch, "cadastros_solicitacoes").length, 1); assert.equal(emails(ch).length, 1);
  ch = simular(solicitarExtra(false, 6));
  const r = await chamar("/api/cadastro/solicitar", pedidoNovo);
  assert.equal((await r.json()).status, "pendente");
  assert.equal(posts(ch, "cadastros_solicitacoes").length, 1); assert.equal(emails(ch).length, 0);
});

test("39: erro inesperado em /api/ vira JSON simples com status 500 e vai ao log", async () => {
  const log = []; console.log = (t) => log.push(String(t));
  simular((c) => { if (c.url.includes("cadastros_solicitacoes?id=eq.")) throw new Error("falha de rede simulada"); });
  const r = await chamar("/api/cadastro/decidir", { id: 5, decisao: "aprovar" }, "sindico");
  assert.equal(r.status, 500);
  assert.match(r.headers.get("content-type"), /json/);
  const corpo = await r.json();
  assert.ok(corpo.erro && !/falha de rede/.test(corpo.erro));
  assert.ok(log.some((l) => /falha de rede simulada/.test(l)));
});

test("39: id da decisao que nao e numero volta 400", async () => {
  simular();
  assert.equal((await chamar("/api/cadastro/decidir", { id: "abc", decisao: "aprovar" }, "sindico")).status, 400);
});

const docExistente = { id: 7, titulo: "ata-2026-1", id_versao_ativa: 3, nivel_acesso: "gestao" };
const ingerirExtra = (c) => {
  if (c.url.includes("/rest/v1/ia_documentos?select=")) return [docExistente];
  if (c.metodo === "POST" && c.url.endsWith("/rest/v1/ia_documentos")) return [{ id: 50, nivel_acesso: c.corpo.nivel_acesso }];
};

test("34: titulo parecido (underline no lugar de hifen) nao substitui outro documento", async () => {
  const ch = simular(ingerirExtra);
  const r = await chamar("/api/ia/ingerir", { titulo: "ata_2026_1", nivel_acesso: "publico", hash_arquivo: "h1", texto: "Texto da ata. ".repeat(5) }, "sindico");
  assert.equal(r.status, 200);
  assert.equal(posts(ch, "ia_documentos").length, 1, "cria documento novo");
  assert.equal(ch.filter((c) => c.metodo === "PATCH" && c.url.includes("ia_documentos")).length, 0, "nao mexe no nivel do outro");
});

test("34: arquivo sem texto nao troca o nivel do documento", async () => {
  const ch = simular(ingerirExtra);
  const r = await chamar("/api/ia/ingerir", { titulo: "ATA-2026-1", nivel_acesso: "publico", hash_arquivo: "h2", texto: "" }, "sindico");
  assert.equal((await r.json()).status, "falhou");
  assert.equal(ch.filter((c) => c.metodo === "PATCH" && c.url.includes("ia_documentos")).length, 0);
});

test("34: com texto valido o nivel muda so depois de publicar a versao", async () => {
  const ch = simular((c) => {
    if (c.url.includes("/rest/v1/ia_documentos?select=")) return [docExistente];
    if (c.url.includes("ia_publicar_versao")) return new Response("null", { status: 200 });
  });
  const r = await chamar("/api/ia/ingerir", { titulo: "Ata-2026-1", nivel_acesso: "publico", hash_arquivo: "h3", texto: "Texto da ata. ".repeat(5) }, "sindico");
  assert.equal((await r.json()).status, "ativo");
  const iPublicar = ch.findIndex((c) => c.url.includes("ia_publicar_versao"));
  const iNivel = ch.findIndex((c) => c.metodo === "PATCH" && c.url.includes("ia_documentos?id=eq.7"));
  assert.ok(iPublicar >= 0 && iNivel > iPublicar);
  assert.equal(ch[iNivel].corpo.nivel_acesso, "publico");
});

test("34: para restringir, o nivel muda antes de publicar; se falhar, nada e publicado", async () => {
  const ch = simular((c) => {
    if (c.url.includes("/rest/v1/ia_documentos?select=")) return [Object.assign({}, docExistente, { nivel_acesso: "publico" })];
    if (c.metodo === "PATCH" && c.url.includes("ia_documentos?id=eq.7")) return new Response("", { status: 503 });
  });
  await chamar("/api/ia/ingerir", { titulo: "ata-2026-1", nivel_acesso: "gestao", hash_arquivo: "h4", texto: "Texto interno. ".repeat(5) }, "sindico");
  assert.equal(ch.filter((c) => c.url.includes("ia_publicar_versao")).length, 0);
});

test("38: cada pessoa mantem as 5 inscricoes de push mais recentes", async () => {
  const sub = { endpoint: "https://fcm.googleapis.com/fcm/send/abc", keys: { p256dh: "p", auth: "a" } };
  const ch = simular((c) => { if (c.url.includes("push_inscricoes?select=id") && c.metodo === "GET") return [{ id: 40 }, { id: 41 }]; });
  const r = await chamar("/api/push/inscrever", { subscription: sub }, "morador");
  assert.equal(r.status, 200);
  const busca = ch.find((c) => c.metodo === "GET" && c.url.includes("push_inscricoes?select=id"));
  assert.match(busca.url, /usuario_id=eq\.00000000-0000-4000-8000-000000000002/); assert.match(busca.url, /order=criado_em\.desc,id\.desc&offset=5/);
  const apaga = ch.find((c) => c.metodo === "DELETE" && c.url.includes("push_inscricoes"));
  assert.match(apaga.url, /id=in\.\(40,41\)/);
  assert.ok(posts(ch, "push_inscricoes")[0].corpo.criado_em);
});

const reserva = { id: 8, data: "2026-12-20", hora_inicio: "10:00:00", hora_fim: "12:00:00", status: "solicitada", observacao: null,
  motivo_resposta: null, solicitado_por: U_MORADOR, solicitante_nome: "Maria Teste", solicitante_email: "morador@exemplo.test",
  areas_comuns: { nome: "Salão de festas" }, unidades: { identificador: "Bali 101" }, avisos_enviados: [] };
const reservaExtra = (rv) => (c) => {
  if (c.url.includes("/rest/v1/reservas?select=") && c.metodo === "GET") return [rv];
  if (c.url.includes("/rest/v1/reservas?id=eq.") && c.metodo === "PATCH") return [{ id: rv.id }];
  if (c.url.includes("select=email&papel=in.")) return [{ email: "gestor@exemplo.test" }];
  if (c.url.includes("select=email&email=ilike.")) return [{ email: "morador@exemplo.test" }];
};

test("32: o aviso de reserva sai do banco, nao do corpo, e so para a dona da reserva", async () => {
  let ch = simular(reservaExtra(reserva));
  let r = await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "solicitada", area: "INVENTADA", unidade: "Outra 999", solicitante_nome: "Fulano Falso" }, "morador");
  assert.equal(r.status, 200);
  const texto = emails(ch).map((c) => c.corpo.html).join(" ");
  assert.match(texto, /Salão de festas/); assert.ok(!/INVENTADA|Fulano Falso|Outra 999/.test(texto));
  r = await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "solicitada" }, "sindico");
  assert.equal(r.status, 200);
  ch = simular(reservaExtra(Object.assign({}, reserva, { solicitado_por: U_OUTRO })));
  assert.equal((await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "solicitada" }, "morador")).status, 403);
  assert.equal(emails(ch).length, 0);
  assert.equal((await chamar("/api/reserva/notificar", { evento: "solicitada", area: "x" }, "morador")).status, 400);
  assert.equal((await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "confirmada" }, "morador")).status, 403);
});

test("32: aviso repetido nao reenvia, e a falta da coluna avisos_enviados e tolerada", async () => {
  let ch = simular(reservaExtra(Object.assign({}, reserva, { avisos_enviados: ["solicitada"] })));
  let r = await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "solicitada" }, "morador");
  assert.equal((await r.json()).aviso, "aviso já enviado"); assert.equal(emails(ch).length, 0);
  const semColuna = Object.assign({}, reserva); delete semColuna.avisos_enviados;
  ch = simular((c) => {
    if (c.url.includes("select=") && c.url.includes(",avisos_enviados")) return new Response('{"message":"column avisos_enviados does not exist"}', { status: 400 });
    return reservaExtra(semColuna)(c);
  });
  r = await chamar("/api/reserva/notificar", { reserva_id: 8, evento: "solicitada" }, "morador");
  assert.equal(r.status, 200); assert.ok(emails(ch).length >= 1);
});

const chamado = { id: 21, titulo: "Vazamento no corredor", prioridade: "urgente", status: "aberto", resposta: null,
  aberto_por: U_MORADOR, unidades: { identificador: "Bali 101" } };
const chamadoExtra = (ch0, jaMarcado) => {
  let marcas = jaMarcado ? [{ id: 500 }] : [];
  return (c) => {
    if (c.url.includes("/rest/v1/chamados?select=")) return [ch0];
    if (c.url.includes("/rest/v1/auditoria?select=id") ) return marcas;
    if (c.url.includes("/rest/v1/auditoria") && c.metodo === "POST") { marcas = [{ id: 501 }]; return [{ id: 501 }]; }
    if (c.url.includes("select=email&papel=in.")) return [{ email: "gestor@exemplo.test" }];
    if (c.url.includes("/rest/v1/perfis?select=nome,email")) return [{ nome: "Maria Teste", email: "morador@exemplo.test" }];
  };
};

test("43: chamado urgente aberto avisa a gestao por e-mail; so quem abriu ou a gestao chama", async () => {
  let ch = simular(chamadoExtra(chamado));
  let r = await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "aberto" }, "morador");
  const corpo = await r.json();
  assert.equal(r.status, 200); assert.equal(corpo.ok, true); assert.equal(corpo.avisados, 1);
  assert.equal(emails(ch).length, 1); assert.match(emails(ch)[0].corpo.subject, /urgente/i);
  assert.equal(posts(ch, "auditoria")[0].corpo.acao, "aviso");
  ch = simular(chamadoExtra(Object.assign({}, chamado, { aberto_por: U_OUTRO })));
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "aberto" }, "morador")).status, 403);
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "aberto" }, null)).status, 403);
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "outro" }, "sindico")).status, 400);
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: "x", evento: "aberto" }, "sindico")).status, 400);
  assert.equal(emails(ch).length, 0);
});

test("43: prioridade media nao manda e-mail; repetir a chamada nao reenvia", async () => {
  let ch = simular(chamadoExtra(Object.assign({}, chamado, { prioridade: "media" })));
  const r = await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "aberto" }, "morador");
  assert.equal((await r.json()).avisados, 0); assert.equal(emails(ch).length, 0);
  ch = simular(chamadoExtra(chamado, true));
  const r2 = await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "aberto" }, "morador");
  assert.equal((await r2.json()).aviso, "aviso já enviado"); assert.equal(emails(ch).length, 0);
});

test("43: resposta da gestao avisa quem abriu; morador nao dispara 'respondido'", async () => {
  const respondido = Object.assign({}, chamado, { status: "resolvido", resposta: "Consertado hoje." });
  let ch = simular(chamadoExtra(respondido));
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "respondido" }, "morador")).status, 403);
  const r = await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "respondido" }, "sindico");
  assert.equal((await r.json()).avisados, 1);
  assert.deepEqual(emails(ch)[0].corpo.to, "morador@exemplo.test"); assert.match(emails(ch)[0].corpo.html, /Consertado hoje/);
  ch = simular(chamadoExtra(chamado));
  assert.equal((await chamar("/api/chamado/notificar", { chamado_id: 21, evento: "respondido" }, "sindico")).status, 400);
});

test("1: o e-mail de multa cita o artigo violado, o prazo de 5 dias uteis e o Conselho Consultivo", async () => {
  const ch = simular((c) => { if (c.url.includes("email=ilike.")) return [{ email: "morador@exemplo.test" }]; });
  const r = await chamar("/api/admin/notificar", { email: "morador@exemplo.test", nome: "Maria Teste", tipo: "multa", valor: 100,
    titulo: "Barulho após as 22h", artigo: "Art. 12, III <b>" }, "sindico");
  assert.equal(r.status, 200);
  const html = emails(ch)[0].corpo.html;
  assert.match(html, /Artigo violado:<\/strong> Art\. 12, III &lt;b&gt;/);
  assert.match(html, /Conselho Consultivo/); assert.match(html, /art\. 271, II/); assert.match(html, /5 dias úteis/);
  assert.match(html, /Supervisor/); assert.ok(!/procure a administração pelo WhatsApp [^<]*para recurso/.test(html));
});

test("1: advertencia sem artigo informado nao inventa artigo e nao promete o rito da multa", async () => {
  const ch = simular((c) => { if (c.url.includes("email=ilike.")) return [{ email: "morador@exemplo.test" }]; });
  await chamar("/api/admin/notificar", { email: "morador@exemplo.test", tipo: "advertencia", titulo: "Aviso" }, "sindico");
  const html = emails(ch)[0].corpo.html;
  assert.ok(!/Artigo violado/.test(html)); assert.match(html, /art\. 268/); assert.ok(!/5 dias úteis/.test(html));
});

test("35: paginas saem com HSTS, camera so do proprio site e CSP em modo de relato", async () => {
  simular();
  const r = await chamar("/painel.html", null, null, "GET");
  assert.match(r.headers.get("strict-transport-security"), /max-age=31536000/);
  assert.match(r.headers.get("permissions-policy"), /camera=\(self\)/);
  const csp = r.headers.get("content-security-policy-report-only");
  for (const parte of ["challenges.cloudflare.com", "*.supabase.co", "fonts.googleapis.com", "fonts.gstatic.com", "object-src 'none'"]) assert.ok(csp.includes(parte), parte);
  assert.ok(!csp.includes("unsafe-eval"));
  assert.equal(r.headers.get("content-security-policy"), "frame-ancestors 'none'");
});

test("52: alerta de vencimentos ignora licenca dispensada e registra falha de envio e falta de destinatario", async () => {
  const log = []; console.log = (t) => log.push(String(t));
  const hoje = new Date().toISOString().slice(0, 10);
  let ch = simular((c) => {
    if (c.url.includes("/rest/v1/licencas?")) return [{ nome: "Licenca Teste", vencimento: hoje, status: "vigente", alerta_dias: 30 }];
    if (c.url.includes("select=email&papel=in.")) return [{ email: "gestor@exemplo.test" }];
    if (c.url.includes("api.resend.com")) return new Response("{}", { status: 429 });
  });
  await worker.scheduled({ cron: "0,20 12 * * *", scheduledTime: Date.UTC(2026, 0, 1, 12, 0) }, env, { waitUntil: (p) => p });
  await new Promise((f) => setTimeout(f, 50));
  assert.match(ch.find((c) => c.url.includes("/rest/v1/licencas?")).url, /status=neq\.dispensada/);
  assert.ok(log.some((l) => /alerta de vencimentos não enviado/.test(l)), log.join("|"));
  log.length = 0;
  ch = simular((c) => { if (c.url.includes("/rest/v1/licencas?")) return [{ nome: "Licenca Teste", vencimento: hoje, status: "vigente", alerta_dias: 30 }]; });
  await worker.scheduled({ cron: "0,20 12 * * *", scheduledTime: Date.UTC(2026, 0, 1, 12, 0) }, env, { waitUntil: (p) => p });
  await new Promise((f) => setTimeout(f, 50));
  assert.ok(log.some((l) => /nenhum destinatário/.test(l)), log.join("|"));
});

test("12: o assistente recebe o saldo com a data a que ele se refere", async () => {
  const ch = simular((c) => c.url.includes("chat/completions") ? { choices: [{ message: { content: "ok" } }] } : undefined);
  await chamar("/api/financeiro/perguntar", { pergunta: "qual o saldo?" }, "morador");
  const contexto = JSON.stringify(ch.find((c) => c.url.includes("chat/completions")).corpo);
  assert.match(contexto, /Saldo em 31\/03\/2026 \(antes da receita e das despesas de abril de 2026\): R\$ 108911\.99/);
});
