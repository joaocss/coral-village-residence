// Testes do Worker para quem mora na unidade, dono que alugou, encomendas, chamados e contratos.
// Banco, e-mail e aviso no celular simulados: nada sai da maquina. Nomes ficticios.
// Rode: node --test db/testes/ciclo-2-moradia.test.mjs
import test from "node:test"; import assert from "node:assert/strict"; import { webcrypto } from "node:crypto";
import worker from "../../src/index.js";

const PORTARIA = "00000000-0000-4000-8000-000000000001", INQUILINO = "00000000-0000-4000-8000-000000000002";
const DONO = "00000000-0000-4000-8000-000000000003", FILHA = "00000000-0000-4000-8000-000000000004";
const b64 = (b) => Buffer.from(b).toString("base64url");
const par = await webcrypto.subtle.generateKey({ name: "ECDH", namedCurve: "P-256" }, true, ["deriveBits"]);
const publica = b64(await webcrypto.subtle.exportKey("raw", par.publicKey)), privada = (await webcrypto.subtle.exportKey("jwk", par.privateKey)).d;
const env = { SUPABASE_URL: "http://banco.test", SUPABASE_SERVICE_KEY: "chave", RESEND_API_KEY: "r", ORIGEM_PERMITIDA: "http://site.test",
  VAPID_PUBLIC_KEY: publica, VAPID_PRIVATE_KEY: privada };
const aparelho = (id, n) => ({ usuario_id: id, endpoint: "http://celular.test/" + id + "/" + (n || 1), p256dh: publica, auth: b64(new Uint8Array(16)) });
const realFetch = globalThis.fetch, realLog = console.log;
test.afterEach(() => { globalThis.fetch = realFetch; console.log = realLog; });

const semColuna = () => Response.json({ code: "42703", message: "column does not exist" }, { status: 400 });
const PERFIS = [{ id: INQUILINO, email: "inquilino@exemplo.test", papel: "morador", unidade_id: 11 },
  { id: FILHA, email: "filha@exemplo.test", papel: "morador", unidade_id: 11 }, { id: DONO, email: "dono@exemplo.test", papel: "morador", unidade_id: 11 }];
const ALUGOU = [{ id: 70, user_id: DONO }];

// banco: [trecho da url, resposta ou funcao]; o primeiro que casar responde.
function simular(banco) {
  const chamadas = [];
  globalThis.fetch = async (u, o) => {
    const url = decodeURIComponent(String(u.url || u)), metodo = (o && o.method) || "GET";
    let corpo = null; try { corpo = JSON.parse(o.body); } catch (e) { corpo = null; }
    const c = { url, metodo, corpo }; chamadas.push(c);
    if (url.includes("/auth/v1/user")) return Response.json({ id: PORTARIA, email: "portaria@exemplo.test" });
    if (url.includes("perfis?select=papel,ativo&id=eq.")) return Response.json([{ papel: "portaria", ativo: true }]);
    for (const [trecho, r] of banco) if (url.includes(trecho)) { const v = typeof r === "function" ? r(c) : r; if (v !== undefined) return v instanceof Response ? v : Response.json(v); }
    if (url.includes("push_inscricoes")) return Response.json([INQUILINO, FILHA, DONO].filter((id) => url.includes(id)).map((id) => aparelho(id)));
    if (url.includes("celular.test")) return new Response("", { status: 201 });
    if (url.includes("api.resend.com")) return Response.json({ id: "e" });
    return Response.json([]);
  };
  return chamadas;
}
const chamar = (caminho, corpo) => worker.fetch(new Request("http://site.test" + caminho, { method: "POST",
  headers: { "Content-Type": "application/json", Authorization: "Bearer t" }, body: JSON.stringify(corpo) }), env, { waitUntil() {} });
const emails = (ch) => ch.filter((c) => c.url.includes("api.resend.com"));
const celulares = (ch) => ch.filter((c) => c.url.includes("celular.test")).map((c) => c.url.split("/")[3]);
async function rotina(banco) {
  const ch = simular(banco), espera = [];
  await worker.scheduled({ cron: "0,20 12 * * *", scheduledTime: Date.UTC(2026, 0, 1, 12, 20) }, env, { waitUntil: (p) => espera.push(p) });
  await Promise.all(espera);
  return ch;
}
const encomenda = (extra) => [Object.assign({ id: 5, status: "aguardando", descricao: "Caixa", unidade_id: 11, unidades: { identificador: "Capri 307" }, moradores: null }, extra)];
const diasAtras = (n) => new Date(Date.now() - n * 86400000).toISOString();
const dia = (n) => new Date(Date.now() + n * 86400000).toLocaleDateString("sv-SE", { timeZone: "America/Maceio" });

test("encomenda sem morador escolhido avisa o celular de quem mora, sem e-mail e sem o dono que alugou", async () => {
  const ch = simular([["encomendas?select=", encomenda()], ["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]]);
  const r = await chamar("/api/encomenda/notificar", { encomenda_id: 5 });
  assert.deepEqual(await r.json(), { ok: true, avisados: 2, emails: 0, falhou: false, aviso: "nenhum morador escolhido" });
  assert.deepEqual(celulares(ch).sort(), [INQUILINO, FILHA].sort());
  assert.equal(emails(ch).length, 0);
});

test("encomenda com morador escolhido manda um e-mail so, para ele", async () => {
  const ch = simular([["encomendas?select=", encomenda({ moradores: { id: 71, nome: "Ana Teste", email: "ana@exemplo.test" } })], ["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]]);
  const d = await (await chamar("/api/encomenda/notificar", { encomenda_id: 5 })).json();
  assert.equal(d.emails, 1); assert.equal(d.avisados, 2);
  assert.equal(emails(ch).length, 1); assert.deepEqual([].concat(emails(ch)[0].corpo.to), ["ana@exemplo.test"]);
});

test("encomenda em nome do dono que alugou nao manda e-mail a ele", async () => {
  const ch = simular([["encomendas?select=", encomenda({ moradores: { id: 70, nome: "Dono Teste", email: "dono@exemplo.test" } })], ["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]]);
  const d = await (await chamar("/api/encomenda/notificar", { encomenda_id: 5 })).json();
  assert.equal(d.emails, 0); assert.match(d.aviso, /não mora/); assert.equal(emails(ch).length, 0);
});

test("baixa da encomenda: o e-mail diz quem retirou", async () => {
  const ch = simular([["encomendas?select=", encomenda({ status: "retirada", retirado_por: "Bia Teste", moradores: { id: 71, nome: "Ana Teste", email: "ana@exemplo.test" } })], ["perfis?select=id,email", PERFIS]]);
  await chamar("/api/encomenda/notificar", { encomenda_id: 5 });
  assert.match(emails(ch)[0].corpo.html, /Bia Teste/);
});

test("sem a coluna nao_reside ninguem esta marcado; outra falha do banco nao avisa o dono", async () => {
  const banco = (falha) => [["encomendas?select=", encomenda()], ["nao_reside=is.true", falha], ["perfis?select=id,email", PERFIS]];
  let ch = simular(banco(semColuna));
  assert.equal((await (await chamar("/api/encomenda/notificar", { encomenda_id: 5 })).json()).avisados, 3);
  console.log = () => {};
  ch = simular(banco(() => new Response("", { status: 500 })));
  assert.equal((await chamar("/api/encomenda/notificar", { encomenda_id: 5 })).status, 502);
  assert.equal(celulares(ch).length, 0);
});

test("encomenda: painel antigo, aberto antes da troca, continua mandando o e-mail", async () => {
  const ch = simular([["moradores?", [{ email: "ana@exemplo.test" }]]]);
  const r = await chamar("/api/encomenda/notificar", { email: "ana@exemplo.test", nome: "Ana Teste", unidade: "Capri 307" });
  assert.equal(r.status, 200); assert.equal(emails(ch).length, 1);
});

test("encomenda: numero invalido e encomenda inexistente sao recusados", async () => {
  simular([]);
  assert.equal((await chamar("/api/encomenda/notificar", { encomenda_id: "5 or 1" })).status, 400);
  assert.equal((await chamar("/api/encomenda/notificar", { encomenda_id: 5 })).status, 404);
});

test("visita: nem celular nem e-mail para o dono que alugou, mesmo que ele tenha liberado", async () => {
  const visita = (m) => [{ unidade_id: 11, tipo: "visitante", entrada_em: new Date().toISOString(), liberacao_meio: "interfone", liberado_por_nome: "X",
    liberado_por_morador_id: m, unidades: { identificador: "Capri 307" }, moradores: { email: m === 70 ? "dono@exemplo.test" : "ana@exemplo.test" }, pessoas_visitantes: { nome: "Y" } }];
  const banco = (m) => [["visitas?id=eq.", visita(m)], ["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]];
  let ch = simular(banco(70)); await chamar("/api/visita/avisar", { visita_id: 9 });
  assert.ok(!celulares(ch).includes(DONO)); assert.equal(celulares(ch).length, 2);
  assert.ok(emails(ch).length); assert.ok(!JSON.stringify(emails(ch).map((c) => c.corpo)).includes("dono@exemplo.test"));
  ch = simular(banco(71)); await chamar("/api/visita/avisar", { visita_id: 9 });
  assert.ok(JSON.stringify(emails(ch).map((c) => c.corpo)).includes("ana@exemplo.test"));
});

test("reserva: quem alugou depois de pedir nao recebe e-mail", async () => {
  const rv = [{ id: 3, status: "confirmada", data: "2026-12-20", solicitado_por: DONO, unidade_id: 11, solicitante_email: "dono@exemplo.test", areas_comuns: { nome: "Salão" }, unidades: { identificador: "Capri 307" } }];
  for (const [fora, esperado] of [[ALUGOU, 0], [[], 1]]) {
    const ch = simular([["reservas?select=", rv], ["nao_reside=is.true", fora], ["moradores?", [{ email: "dono@exemplo.test" }]], ["perfis?", [{ email: "dono@exemplo.test" }]]]);
    assert.equal((await chamar("/api/reserva/notificar", { evento: "confirmada", reserva_id: 3 })).status, 200);
    assert.equal(emails(ch).filter((c) => JSON.stringify(c.corpo.to).includes("dono@")).length, esperado);
  }
});

test("rotina: encomenda parada ha 3 dias uteis vira um lembrete no celular, marcado antes do envio e sem e-mail", async () => {
  const lista = [{ id: 1, unidade_id: 11, recebida_em: diasAtras(8), unidades: { identificador: "Capri 307" } }, { id: 2, unidade_id: 11, recebida_em: diasAtras(7), unidades: { identificador: "Capri 307" } }];
  const ch = await rotina([["encomendas?select=", lista], ["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]]);
  const marca = ch.findIndex((c) => c.metodo === "PATCH" && c.url.includes("encomendas?id=in.(1,2)")), envio = ch.findIndex((c) => c.url.includes("celular.test"));
  assert.ok(marca >= 0 && marca < envio); assert.ok(ch[marca].corpo.lembrete_em);
  assert.deepEqual(celulares(ch).sort(), [INQUILINO, FILHA].sort(), "um por aparelho, mesmo com duas encomendas");
  assert.equal(emails(ch).length, 0);
});

test("rotina: feriado nao conta, unidade sem aparelho nao e marcada, e sem a coluna nada acontece", async () => {
  const lista = [{ id: 1, unidade_id: 11, recebida_em: diasAtras(7), unidades: { identificador: "Capri 307" } }];
  const feriados = [1, 2, 3, 4, 5, 6, 7].map((n) => ({ data: dia(1 - n) }));
  const casa = [["nao_reside=is.true", ALUGOU], ["perfis?select=id,email", PERFIS]];
  let ch = await rotina([["encomendas?select=", lista], ["feriados?", feriados], ...casa]);
  assert.equal(celulares(ch).length, 0);
  ch = await rotina([["encomendas?select=", lista], ["push_inscricoes", []], ...casa]);
  assert.ok(!ch.some((c) => c.metodo === "PATCH" && !c.url.includes("pedidos_exclusao")));
  console.log = () => {};
  ch = await rotina([["encomendas?select=", semColuna], ...casa]);
  assert.equal(celulares(ch).length, 0); assert.ok(!ch.some((c) => c.metodo === "PATCH" && !c.url.includes("pedidos_exclusao")));
});

test("rotina: chamados vencidos viram um aviso a gestao; sem vencidos, nenhum", async () => {
  const gestao = ["push_inscricoes", (c) => c.url.includes("papel=in.(sindico,subsindico,supervisor)") ? [aparelho("gestao")] : undefined];
  let ch = await rotina([["chamados?select=id&status=in.(aberto,em_andamento)&resposta=is.null", [{ id: 1 }, { id: 2 }]], gestao]);
  assert.deepEqual(celulares(ch), ["gestao"]);
  ch = await rotina([gestao]); assert.equal(celulares(ch).length, 0);
});

test("rotina: contrato a 30 dias e no dia vira um e-mail so a gestao, e nenhum login e desligado", async () => {
  const ch = await rotina([["tipo=eq.inquilino&contrato_fim=in.(" + dia(0) + "," + dia(30) + ")", [{ nome: "Ana <b>Teste", contrato_fim: dia(0), unidades: { identificador: "Capri 307" } },
    { nome: "Beto Teste", contrato_fim: dia(30), unidades: { identificador: "Bali 101" } }]], ["perfis?select=email&papel=in.(sindico,subsindico)", [{ email: "sindico@exemplo.test" }]]]);
  assert.equal(emails(ch).length, 1);
  const html = emails(ch)[0].corpo.html; assert.match(html, /vence hoje/); assert.match(html, /Bali 101/); assert.ok(!html.includes("<b>Teste"));
  assert.ok(!ch.some((c) => c.metodo === "PATCH" && !c.url.includes("pedidos_exclusao")));
});

test("rotina cheia fica dentro das 50 chamadas do Worker gratuito", async () => {
  const unidades = Array.from({ length: 40 }, (_, i) => i + 1), id = (u) => "00000000-0000-4000-9000-" + String(u).padStart(12, "0");
  const ch = await rotina([["encomendas?select=", unidades.map((u) => ({ id: u, unidade_id: u, recebida_em: diasAtras(9), unidades: { identificador: "U" + u } }))],
    ["perfis?select=id,email", unidades.map((u) => ({ id: id(u), email: "x@exemplo.test", papel: "morador", unidade_id: u }))],
    ["push_inscricoes", (c) => c.url.includes("papel=in.") ? [1, 2, 3, 4, 5].map((n) => aparelho("gestao", n)) : unidades.map((u) => aparelho(id(u)))],
    ["chamados?", [{ id: 1 }]], ["advertencias?select=", [{ id: 1, recurso_em: "x" }]], ["contrato_fim=in.", [{ nome: "Ana", contrato_fim: dia(0), unidades: null }]], ["perfis?select=email", [{ email: "sindico@exemplo.test" }]]]);
  assert.equal(celulares(ch).filter((x) => x !== "gestao").length, 10);
  assert.ok(ch.length <= 50, "chamadas: " + ch.length);
  realLog("chamadas na rotina cheia: " + ch.length);
});

test("sugestao de logins: dono marcado como quem alugou nao vem desmarcado por causa do inquilino", async () => {
  globalThis.fetch = async (u) => {
    const url = decodeURIComponent(String(u));
    if (url.includes("/auth/v1/user")) return Response.json({ id: PORTARIA, email: "s@exemplo.test" });
    if (url.includes("perfis?select=papel,ativo")) return Response.json([{ papel: "sindico", ativo: true }]);
    if (url.includes("moradores?select=id,nome,email,tipo")) return Response.json([
      { id: 1, nome: "Dono", email: "dono@exemplo.test", tipo: "proprietario", unidade_id: 11, user_id: null, nao_reside: true, unidades: null },
      { id: 2, nome: "Inq", email: null, tipo: "inquilino", unidade_id: 11, user_id: null, unidades: null },
      { id: 3, nome: "Outro", email: "outro@exemplo.test", tipo: "proprietario", unidade_id: 12, user_id: null, nao_reside: false, unidades: null },
      { id: 4, nome: "Inq2", email: null, tipo: "inquilino", unidade_id: 12, user_id: null, unidades: null }]);
    return Response.json([]);
  };
  const d = await (await chamar("/api/admin/ativar-moradores", {})).json(), avisos = Object.fromEntries(d.ativar.map((i) => [i.nome, i.aviso]));
  assert.equal(avisos.Dono, ""); assert.match(avisos.Outro, /inquilino/);
});
