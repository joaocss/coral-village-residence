// Rito da multa, mes publicado, resposta sinalizada e exclusao de conta no Worker, com tudo simulado.
// Nomes ficticios. Rode: node --test db/testes/ciclo-2-multa.test.mjs
import test from "node:test"; import assert from "node:assert/strict";
import worker from "../../src/index.js";

const ID = { sindico: "00000000-0000-4000-8000-000000000001", morador: "00000000-0000-4000-8000-000000000002" };
const env = { SUPABASE_URL: "http://banco.test", SUPABASE_SERVICE_KEY: "chave", RESEND_API_KEY: "r", OPENAI_API_KEY: "o",
  ORIGEM_PERMITIDA: "http://site.test", ASSETS: { fetch: async () => new Response("") } };
const realFetch = globalThis.fetch, realLog = console.log;
const hoje = (n) => new Date(Date.now() + (n || 0) * 86400000).toLocaleString("sv-SE", { timeZone: "America/Maceio" }).slice(0, 10);
const br = (d) => d.split("-").reverse().join("/");

function simular(extra) {
  const chamadas = [];
  console.log = () => {};
  globalThis.fetch = async (u, o) => {
    const url = String(u.url || u), metodo = (o && o.method) || "GET";
    let corpo = null; try { corpo = o && o.body ? JSON.parse(o.body) : null; } catch (e) { corpo = String(o.body); }
    const c = { url, metodo, corpo, headers: (o && o.headers) || {} }; chamadas.push(c);
    if (url.includes("/auth/v1/user")) {
      const papel = String(c.headers.Authorization || "").replace("Bearer ", "");
      return ID[papel] ? Response.json({ id: ID[papel], email: papel + "@exemplo.test" }) : new Response("{}", { status: 401 });
    }
    if (url.includes("/rest/v1/perfis?") && url.includes("id=eq.")) {
      const papel = Object.keys(ID).find((p) => url.includes(ID[p])); return Response.json(papel ? [{ id: ID[papel], papel, ativo: true }] : []);
    }
    if (url.includes("/rest/v1/moradores?select=email")) return Response.json([{ email: "ana@exemplo.test" }]);
    const r = extra ? await extra(c) : undefined;
    if (r instanceof Response) return r;
    if (r !== undefined) return Response.json(r);
    if (metodo === "PATCH" || metodo === "DELETE") return new Response(null, { status: 204 });
    return Response.json(metodo === "GET" ? [] : [{ id: 99 }]);
  };
  return chamadas;
}
function chamar(caminho, corpo, token, metodo, outroEnv) {
  const cab = { "Content-Type": "application/json" }; if (token) cab.Authorization = "Bearer " + token;
  return worker.fetch(new Request("http://site.test" + caminho, { method: metodo || "POST", headers: cab,
    body: metodo === "GET" ? undefined : JSON.stringify(corpo || {}) }), outroEnv || env, { waitUntil() {} });
}
const email = (ch) => ch.filter((c) => c.url.includes("api.resend.com"));
const marca = (ch) => ch.find((c) => c.metodo === "PATCH" && c.url.includes("/rest/v1/advertencias"));
test.afterEach(() => { globalThis.fetch = realFetch; console.log = realLog; });

const vazia = { defesa_ate: null, defesa_texto: null, defesa_em: null, defesa_resposta: null, recurso_ate: null, entrega_em: null, entrega_meio: null, decisao: null };
const antiga = { id: 7, tipo: "multa", titulo: "Barulho", valor: 395, notificado_em: null };
const pedido = { advertencia_id: 7, email: "ana@exemplo.test", nome: "Ana", tipo: "multa", titulo: "Barulho", descricao: "Festa", valor: 395 };
const comAdv = (adv) => (c) => {
  if (c.url.includes("/rest/v1/advertencias?select=")) return adv ? [adv] : [];
  if (c.metodo === "PATCH") return [{ id: 7 }];
  if (c.url.includes("/rpc/somar_dias_uteis")) return Response.json("2030-01-08");
};

test("abrir defesa: e-mail com o prazo, sem marcar a multa como notificada", async () => {
  const ch = simular(comAdv({ ...antiga, ...vazia, defesa_ate: "2030-01-10" }));
  const r = await chamar("/api/admin/notificar", { ...pedido, etapa: "defesa" }, "sindico");
  assert.equal(r.status, 200);
  const e = email(ch); assert.equal(e.length, 1); assert.match(e[0].corpo.subject, /^Prazo de defesa/);
  assert.match(e[0].corpo.html, /10\/01\/2030/); assert.match(e[0].corpo.html, /ainda não foi aplicada/); assert.match(e[0].corpo.html, /Valor previsto/);
  assert.equal(marca(ch), undefined);
});

test("defesa so vale para multa com prazo aberto e ainda nao notificada", async () => {
  for (const adv of [antiga, { ...antiga, ...vazia }, { ...antiga, ...vazia, defesa_ate: "2030-01-10", notificado_em: "2029-12-01T00:00:00Z" }]) {
    const ch = simular(comAdv(adv));
    assert.equal((await chamar("/api/admin/notificar", { ...pedido, etapa: "defesa" }, "sindico")).status, 409);
    assert.equal(email(ch).length, 0);
  }
});

test("multa em defesa nao sai sem o sindico mandar seguir", async () => {
  const adv = { ...antiga, ...vazia, defesa_ate: hoje(2) };
  let ch = simular(comAdv(adv));
  const r = await chamar("/api/admin/notificar", pedido, "sindico");
  assert.equal(r.status, 409); assert.ok((await r.json()).erro.includes(br(hoje(2)))); assert.equal(email(ch).length, 0);
  ch = simular(comAdv({ ...adv, defesa_resposta: "Lemos <a> sua defesa" }));
  assert.equal((await chamar("/api/admin/notificar", { ...pedido, seguir: true }, "sindico")).status, 200);
  assert.match(email(ch)[0].corpo.html, /Lemos &lt;a&gt; sua defesa/);
});

test("multa enviada grava entrega e prazo do recurso, e o e-mail traz a data", async () => {
  const ch = simular(comAdv({ ...antiga, ...vazia }));
  const r = await chamar("/api/admin/notificar", pedido, "sindico");
  assert.equal((await r.json()).recurso_ate, "2030-01-08");
  assert.deepEqual(ch.find((c) => c.url.includes("somar_dias_uteis")).corpo, { d: hoje(), n: 5 });
  assert.match(email(ch)[0].corpo.html, /Prazo para o recurso: até 08\/01\/2030/); assert.match(email(ch)[0].corpo.html, /art\. 271, II/);
  const m = marca(ch).corpo; assert.equal(m.entrega_em, hoje()); assert.equal(m.entrega_meio, "e-mail"); assert.equal(m.recurso_ate, "2030-01-08"); assert.ok(m.notificado_em);
});

test("quem ja foi notificado nao recebe de novo, e o prazo nao recomeca", async () => {
  const ch = simular(comAdv({ ...antiga, ...vazia, notificado_em: "2029-12-01T12:00:00Z" }));
  const r = await chamar("/api/admin/notificar", { ...pedido, seguir: true }, "sindico");
  assert.equal(r.status, 409); assert.match((await r.json()).erro, /já foi notificado em 01\/12\/2029/);
  assert.equal(marca(ch), undefined); assert.equal(email(ch).length, 0);
});

test("defesa sem resposta segura a multa", async () => {
  const ch = simular(comAdv({ ...antiga, ...vazia, defesa_ate: hoje(-1), defesa_em: "2026-01-01T00:00:00Z" }));
  const r = await chamar("/api/admin/notificar", { ...pedido, seguir: true }, "sindico");
  assert.equal(r.status, 409); assert.match((await r.json()).erro, /leia e responda/); assert.equal(email(ch).length, 0);
});

test("dois toques juntos: quem nao marcou nao envia", async () => {
  const ch = simular((c) => c.metodo === "PATCH" ? [] : comAdv({ ...antiga, ...vazia })(c));
  assert.equal((await chamar("/api/admin/notificar", pedido, "sindico")).status, 409);
  assert.match(marca(ch).url, /notificado_em=is\.null/); assert.equal(email(ch).length, 0);
});

test("e-mail falhou: a marca e desfeita", async () => {
  const ch = simular((c) => c.metodo === "PATCH" ? [{ id: 7 }] : c.url.includes("api.resend.com") ? new Response("{}", { status: 500 }) : comAdv({ ...antiga, ...vazia })(c));
  assert.equal((await chamar("/api/admin/notificar", pedido, "sindico")).status, 400);
  const p = ch.filter((c) => c.metodo === "PATCH"); assert.equal(p.length, 2);
  assert.deepEqual(p[1].corpo, { notificado_em: null, entrega_em: null, entrega_meio: null, recurso_ate: null });
});

test("sem o SQL novo: envia e grava so notificado_em", async () => {
  const ch = simular(comAdv(antiga));
  assert.equal((await chamar("/api/admin/notificar", pedido, "sindico")).status, 200);
  assert.deepEqual(Object.keys(marca(ch).corpo), ["notificado_em"]);
  assert.equal(ch.filter((c) => c.url.includes("somar_dias_uteis")).length, 0);
  assert.ok(!/Prazo para o recurso/.test(email(ch)[0].corpo.html));
});

test("cancelada, inexistente ou id estranho nao sai; advertencia nao ganha prazo de recurso", async () => {
  let ch = simular(comAdv({ ...antiga, ...vazia, decisao: "cancelada" }));
  assert.equal((await chamar("/api/admin/notificar", pedido, "sindico")).status, 409); assert.equal(email(ch).length, 0);
  for (const id of [7, "7&select=*"]) {
    ch = simular(comAdv(null));
    assert.equal((await chamar("/api/admin/notificar", { ...pedido, advertencia_id: id }, "sindico")).status, 404); assert.equal(email(ch).length, 0);
  }
  ch = simular(comAdv({ ...antiga, ...vazia, tipo: "advertencia" }));
  await chamar("/api/admin/notificar", { ...pedido, tipo: "advertencia" }, "sindico");
  assert.ok(!("recurso_ate" in marca(ch).corpo)); assert.match(email(ch)[0].corpo.html, /art\. 268/);
});

test("banco recusou a marca: com o rito nada sai; sem o SQL novo a resposta avisa", async () => {
  const recusa = (adv) => (c) => c.metodo === "PATCH" ? Response.json({ message: "O morador enviou uma defesa." }, { status: 400 }) : comAdv(adv)(c);
  const ch = simular(recusa({ ...antiga, ...vazia }));
  const r = await chamar("/api/admin/notificar", pedido, "sindico");
  assert.equal(r.status, 409); assert.match((await r.json()).erro, /enviou uma defesa/); assert.equal(email(ch).length, 0);
  simular(recusa(antiga));
  const d = await (await chamar("/api/admin/notificar", pedido, "sindico")).json();
  assert.equal(d.ok, true); assert.match(d.aviso, /não foi gravada/);
});

test("defesa e recurso parados viram um aviso a gestao", async () => {
  const ch = simular((c) => c.url.includes("/rest/v1/advertencias?select=") ? [{ id: 1, recurso_em: null, recurso_papel_em: null }, { id: 2, recurso_em: "x", recurso_papel_em: null }] : undefined), espera = [];
  await worker.scheduled({ cron: "0,20 12 * * *", scheduledTime: Date.UTC(2026, 0, 1, 12, 20) }, env, { waitUntil(p) { espera.push(p); } }); await Promise.allSettled(espera);
  const c = ch.find((x) => x.url.includes("/rest/v1/advertencias?select=")); assert.match(decodeURIComponent(c.url), /decisao=is\.null&or=\(recurso_em\.not\.is\.null/);
});

const publicado = (c) => {
  if (c.url.includes("financeiro_resumos")) { assert.match(c.url, /publicado=eq\.true/); return [{ mes: "2026-12-01", saldo: 1500.5, saldo_em: "2026-12-31", receita: 2000, observacao: "Troca da bomba." }]; }
  if (c.url.includes("financeiro_lancamentos")) { if (!c.url.includes("competencia=gte.")) return []; assert.match(c.url, /gte\.2026-12-01&competencia=lt\.2027-01-01/); return [{ categoria: "seguranca", item: "CFTV", valor: 900 }, { categoria: "agua", item: null, valor: 100 }]; }
  if (c.url.includes("financeiro_categorias")) return [{ chave: "seguranca", rotulo: "Segurança" }, { chave: "agua", rotulo: "Água" }];
  if (c.url.includes("api.openai.com")) return { choices: [{ message: { content: "ok" } }] };
};
test("financeiro usa o ultimo mes publicado, no mesmo formato", async () => {
  simular(publicado); const d = await (await chamar("/api/financeiro", null, "morador", "GET")).json();
  assert.equal(d.mes, "dezembro de 2026"); assert.equal(d.demonstrativo.saldo, 1500.5); assert.equal(d.demonstrativo.saldo_em, "2026-12-31"); assert.equal(d.demonstrativo.cftv, 900);
  assert.deepEqual(d.despesas, [["Segurança", "CFTV", 900], ["Água", "", 100]]); assert.equal(d.taxa.ordinaria, 395);
});

test("pergunta financeira leva o mes publicado a IA e devolve o mes", async () => {
  const ch = simular(publicado); const d = await (await chamar("/api/financeiro/perguntar", { pergunta: "qual o saldo?" }, "morador")).json();
  assert.equal(d.mes, "dezembro de 2026");
  const t = JSON.stringify(ch.find((c) => c.url.includes("chat/completions")).corpo);
  assert.match(t, /Saldo em 31\/12\/2026: R\$ 1500\.50/); assert.ok(!t.includes("108911"));
});

test("sem mes publicado ou sem a tabela, valem os numeros fixos", async () => {
  for (const f of [undefined, (c) => c.url.includes("financeiro_resumos") ? new Response("{}", { status: 404 }) : undefined]) {
    simular(f); const d = await (await chamar("/api/financeiro", null, "morador", "GET")).json();
    assert.equal(d.demonstrativo.saldo, 108911.99); assert.equal(d.demonstrativo.saldo_em, "2026-03-31"); assert.equal(d.despesas.length, 12);
  }
});

test("sinalizar resposta: sem login grava sem usuario; com login grava quem foi; HTML sai", async () => {
  for (const [token, id] of [[null, null], ["morador", ID.morador]]) {
    const ch = simular();
    const r = await chamar("/api/ia/sinalizar", { pergunta: "p".repeat(900), resposta: "<p>Errada</p>" + "x".repeat(9000), motivo: "m".repeat(900) }, token);
    assert.equal(r.status, 200);
    const g = ch.find((c) => c.url.includes("ia_sinalizacoes") && c.metodo === "POST").corpo;
    assert.equal(g.usuario_id, id); assert.equal(g.pergunta.length, 500); assert.equal(g.resposta.length, 4000); assert.match(g.resposta, /^Errada/); assert.equal(g.motivo.length, 500);
  }
});

test("sinalizar: vazio, limite de envios e banco sem a tabela", async () => {
  simular(); assert.equal((await chamar("/api/ia/sinalizar", { resposta: "<p></p>" })).status, 400);
  const ch = simular(); const cheio = { ...env, CHAT_LIMITER: { limit: async () => ({ success: false }) } };
  assert.equal((await chamar("/api/ia/sinalizar", { resposta: "x" }, null, "POST", cheio)).status, 429);
  assert.equal(ch.filter((c) => c.url.includes("ia_sinalizacoes")).length, 0);
  simular((c) => c.url.includes("ia_sinalizacoes") ? new Response("{}", { status: 404 }) : undefined);
  assert.deepEqual(await (await chamar("/api/ia/sinalizar", null, null, "GET")).json(), { ativo: false });
});

test("rotina diaria apaga as sinalizadas com mais de 90 dias", async () => {
  const ch = simular(), espera = [];
  await worker.scheduled({ cron: "0,20 12 * * *", scheduledTime: Date.UTC(2026, 0, 1, 12, 20) }, env, { waitUntil(p) { espera.push(p); } }); await Promise.allSettled(espera);
  const d = ch.filter((c) => c.metodo === "DELETE" && c.url.includes("ia_sinalizacoes")); assert.equal(d.length, 1);
  const dias = (Date.now() - Date.parse(d[0].url.split("criado_em=lt.")[1])) / 86400000; assert.ok(Math.abs(dias - 90) < 0.1, String(dias));
});

test("excluir conta: grava com a sessao da pessoa; sem login nao entra; erro do banco nao vaza", async () => {
  let ch = simular();
  assert.equal((await chamar("/api/conta/excluir", { motivo: " Mudei " }, "morador")).status, 200);
  const g = ch.find((c) => c.url.includes("rpc/pedir_exclusao")); assert.equal(g.headers.Authorization, "Bearer morador"); assert.deepEqual(g.corpo, { p_motivo: "Mudei" });
  ch = simular(); assert.equal((await chamar("/api/conta/excluir", {}, null)).status, 403); assert.ok(!ch.some((c) => c.url.includes("pedir_exclusao")));
  simular((c) => c.url.includes("pedir_exclusao") ? Response.json({ code: "23505", message: "segredo" }, { status: 400 }) : undefined);
  assert.ok(!(await (await chamar("/api/conta/excluir", {}, "morador")).text()).includes("segredo"));
});
