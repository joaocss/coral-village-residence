// Rodar: node --test db/testes/convidados.test.mjs (nomes fictícios)
import test from "node:test"; import assert from "node:assert/strict"; import { createRequire } from "node:module";
const { separarNomes } = createRequire(import.meta.url)("../../assets/convidados.js");
const n = (t) => separarNomes(t).nomes;
test("lista numerada, com marcador ou emoji", () => {
  assert.deepEqual(n("Convidados:\n1. Ana Souza\n2 - João Lima\n03) Bia\n• Caio Reis\n- Duda\n✅ Eva Dias\n6️⃣ Fábio\n*Gil*\n\n"),
    ["Ana Souza", "João Lima", "Bia", "Caio Reis", "Duda", "Eva Dias", "Fábio", "Gil"]);
});
test("conversa do WhatsApp colada", () => {
  assert.deepEqual(n("[10:32, 13/12/2026] Maria: Ana Souza\n13/12/2026 10:33 - Maria: Caio Reis"), ["Ana Souza", "Caio Reis"]);
});
test("nomes na mesma linha", () => {
  assert.deepEqual(n("Ana, João Lima, Bia e Caio"), ["Ana", "João Lima", "Bia", "Caio"]);
  assert.deepEqual(n("Maria de Fátima e Silva"), ["Maria de Fátima e Silva"]);
});
test("acompanhantes contam como pessoas", () => {
  assert.deepEqual(n("Ana +2\nBia (+1)"), ["Ana", "Ana (acompanhante 1)", "Ana (acompanhante 2)", "Bia", "Bia (acompanhante 1)"]);
  // Ao alterar o evento, a lista volta para o campo e é lida de novo.
  assert.deepEqual(n(n("Ana +2").join("\n")), ["Ana", "Ana (acompanhante 1)", "Ana (acompanhante 2)"]);
});
test("repetido sai e é avisado", () => {
  const r = separarNomes("Ana Souza\nana  souza\nAná Souza"); assert.deepEqual(r.nomes, ["Ana Souza"]); assert.equal(r.repetidos.length, 2);
});
test("linha que não é nome é ignorada e avisada", () => {
  const r = separarNomes("Lista da festa:\n79 99999-0000\n???\nX\nRui"); assert.deepEqual(r.nomes, ["Rui"]); assert.ok(r.ignorados.length >= 3);
});
test("nome com apóstrofo e hífen continua inteiro", () => { assert.deepEqual(n("Ana-Clara D'Ávila"), ["Ana-Clara D'Ávila"]); });
test("vazio não quebra", () => { assert.deepEqual(separarNomes(null), { nomes: [], repetidos: [], ignorados: [], recusados: [], conferir: [] }); });
const ac = (nome, k) => [nome].concat(Array.from({ length: k }, (_, i) => nome + " (acompanhante " + (i + 1) + ")"));
test("parentes contam com quem os trouxe", () => {
  assert.deepEqual(n("Ana, esposo e 2 filhos\nBia, esposo e filha"), [...ac("Ana", 3), ...ac("Bia", 2)]);
  for (const [t, k] of [["João e esposa", 1], ["Ana + 2 filhos", 2], ["Rui (3 pessoas)", 2], ["Lia e mais 2", 2], ["Caio com a namorada", 1], ["Eva mais 1", 1], ["Davi +1 acompanhante", 1], ["Ana e 2 crianças", 2], ["Rui, esposa, 1 bebê", 2], ["Ana, 2 filhos", 2], ["Lia c/ esposo", 1], ["Davi e 2 filhos e esposa", 3]])
    assert.equal(n(t).length, k + 1, t + " => " + n(t));
});
test("duas pessoas na linha; sobrenome com e fica para conferir", () => {
  assert.deepEqual(n("Pedro e Maria"), ["Pedro", "Maria"]); assert.deepEqual(n("João Lima e Ana Souza"), ["João Lima", "Ana Souza"]); assert.deepEqual(n("Ana/João"), ["Ana", "João"]);
  const r = separarNomes("Ana Silva e Souza"); assert.deepEqual(r.nomes, ["Ana Silva e Souza"]); assert.equal(r.conferir.length, 1);
  assert.deepEqual(separarNomes("José Carlos e família").conferir, ["José Carlos e família"]);
});
test("idade e apartamento não são gente", () => {
  assert.deepEqual(n("Pedro, 5 anos\nCaio, Capri 302\nLia (7 anos)\nRui - apto 201, 3 meses"), ["Pedro", "Caio", "Lia", "Rui - apto 201"]);
});
test("recusado não entra", () => {
  const r = separarNomes("✅ Ana\n❌ Bia\n~Caio~"); assert.deepEqual(r.nomes, ["Ana"]); assert.deepEqual(r.recusados, ["Bia", "Caio"]);
});
test("conversa em volta da lista fica de fora", () => {
  assert.deepEqual(n("Boa tarde!\nLista de convidados\nConvidados confirmados\n<Mídia oculta>\nTotal: 20 pessoas\nMensagem apagada\nAna Lista"), ["Ana Lista"]);
});
test("iPhone: caractere invisível antes do cabeçalho", () => {
  assert.deepEqual(n("\u200e[13/12/2026, 10:33:01] Maria: Caio\n[13/12/26 10:33:01] Maria: 2. Lia"), ["Caio", "Lia"]);
});
test("ler de novo a própria lista não muda nada", () => {
  const a = n("Ana, esposo e 2 filhos\nPedro e Maria\nRui (3 pessoas)\nLia Prado"); assert.deepEqual(n(a.join("\n")), a);
});
