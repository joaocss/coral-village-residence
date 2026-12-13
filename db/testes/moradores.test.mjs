// Nomes fictícios. Rode: node --test db/testes/moradores.test.mjs
import test from "node:test"; import assert from "node:assert/strict"; import { readFileSync } from "node:fs";
const modulo = { exports: {} };
new Function("module", readFileSync(new URL("../../assets/moradores.js", import.meta.url), "utf8"))(modulo);
const { casar, buscar } = modulo.exports;

const M = (id, nome, unidade_id, unidade, email) => ({ id, nome, unidade_id, unidade, email: email || null });
const lista = [
  M(1, "JOÃO PEDRO LIMA DE ARAÚJO", 10, "Capri 307", "joao@x.com"), M(2, "João Batista Nunes", 11, "Bali 101"),
  M(3, "Maria da Silva Santos", 12, "Bali 102"), M(4, "Maria Helena Santos", 13, "Bali 103"),
  M(5, "Pedro da Silva", 14, "Maldivas 001"), M(6, "Thiago Raphael Moura", 15, "Maldivas 002"),
  M(7, "Ana Beatriz Rocha", 16, "Capri 004"), M(8, "Ana Beatriz Rocha Dias", 17, "Capri 005"),
  M(9, "Carlos Menezes", 18, "Bali 201"), M(10, "Carlos Eduardo Menezes", 18, "Bali 201", "carlos@x.com"),
  M(11, "Mário Teles Prado", 19, "Bali 301")
];
const id = (nome, l = lista, u = false) => casar(nome, l, u).morador?.id ?? null;
const ids = (nome, l = lista, u = false) => casar(nome, l, u).candidatos.map((m) => m.id).sort((a, b) => a - b);

test("acha pelo nome completo, abreviado, sem acento e com ruído da etiqueta", () => {
  for (const n of ["JOAO PEDRO LIMA DE ARAUJO", "João Araújo", "joao p. araujo", "JOAO PEDRO LIMA DE ARA", "Sr. João Pedro Lima - Apto 307"]) assert.equal(id(n), 1, n);
});
test("aceita grafia que soa igual e letra trocada na leitura", () => {
  assert.equal(id("Tiago Rafael Moura"), 6); assert.equal(id("JOAO PEDRO LIMA ARAUIO"), 1);
});
test("sobrenome comum não vincula a pessoa errada", () => {
  assert.equal(id("Antonio da Silva"), null); assert.equal(id("Maria da Conceição"), null); assert.equal(id("João Ferreira"), null);
});
test("nome que contradiz o cadastro vira opção, não vínculo", () => {
  assert.equal(id("João Pedro Nogueira"), null); assert.deepEqual(ids("João Pedro Nogueira"), [1]);
});
test("primeiro nome parecido não vincula sozinho", () => {
  assert.equal(id("Maria Teles Prado"), null); assert.deepEqual(ids("Maria Teles Prado"), [11]);
});
test("empate entre unidades oferece as duas", () => {
  assert.equal(id("Maria Santos"), null); assert.deepEqual(ids("Maria Santos"), [3, 4]);
  // A etiqueta costuma cortar o último nome: "Ana Beatriz Rocha" pode ser qualquer uma das duas.
  assert.deepEqual(ids("Ana Beatriz Rocha"), [7, 8]); assert.equal(id("Ana Beatriz Rocha Dias"), 8);
});
test("nome idêntico repetido na unidade não é empate e fica o cadastro com e-mail", () => {
  assert.equal(id("Rosa Teles", [M(1, "Rosa Teles", 1, "Bali 001"), M(2, "ROSA TELES", 1, "Bali 001", "r@x.com")]), 2);
  assert.deepEqual(ids("Rosa Teles", [M(1, "Rosa Teles", 1, "Bali 001"), M(2, "Rosa Teles", 2, "Bali 002")]), [1, 2]);
});
test("parentes não se confundem", () => {
  const casa = [M(1, "Maria Clara Santos", 1, "Bali 001", "filha@x.com"), M(2, "Maria Santos", 1, "Bali 001", "mae@x.com")];
  for (const l of [casa, casa.slice().reverse()]) {
    assert.equal(id("Maria Santos", l, true), 2); assert.deepEqual(ids("Maria Santos", l), [1, 2]); assert.equal(id("Maria Clara Santos", l), 1);
  }
  assert.deepEqual(ids("Carlos Menezes"), [9, 10]);
});
test("sobra no nome da etiqueta nunca vincula sozinha", () => {
  for (const [lido, cadastro] of [["Maria Aparecida Oliveira Santos", "Maria Santos"], ["José Pereira Filho", "José Pereira"],
    ["Maria A. Santos", "Maria Helena Santos"], ["JOAO P SILVA", "João Carlos da Silva"], ["João Pedro Silva", "João Carlos Silva"]])
    for (const unidade of [false, true]) {
      const l = [M(1, cadastro, 1, "Bali 001")]; assert.equal(id(lido, l, unidade), null, lido); assert.deepEqual(ids(lido, l, unidade), [1], lido);
    }
});
test("nome só parecido não vincula sozinho", () => {
  for (const [lido, cadastro] of [["João Pinto", "João Pinho"], ["Ana Maria", "Ana Marta Lima"], ["José Maria", "José Mario Lima"], ["Maria Luz", "Maria Luzia Ferreira"]])
    assert.equal(id(lido, [M(1, cadastro, 1, "Bali 001")]), null, lido);
});
test("com a unidade lida, basta o primeiro nome", () => {
  const capri = lista.filter((m) => m.unidade_id === 10);
  assert.equal(id("João", capri, true), 1); assert.equal(id("João", lista), null); assert.equal(id("Fernanda Costa", capri, true), null);
});
test("entrada vazia ou sem letras não quebra", () => {
  for (const n of ["", null, undefined, "123", "J", "***"]) assert.deepEqual(casar(n, lista), { morador: null, candidatos: [] });
  assert.deepEqual(casar("João", null), { morador: null, candidatos: [] });
});
test("busca digitada por nome, bloco e apartamento", () => {
  assert.deepEqual(buscar("joa ara", lista).map((m) => m.id), [1]); assert.deepEqual(buscar("capri 307", lista).map((m) => m.id), [1]);
  assert.deepEqual(buscar("maria", lista).map((m) => m.id), [3, 4]); assert.deepEqual(buscar("j", lista), []); assert.equal(buscar("a", lista).length, 0);
  assert.equal(buscar("b", lista).length, 0); assert.equal(buscar("ba", lista, 3).length, 3);
});
