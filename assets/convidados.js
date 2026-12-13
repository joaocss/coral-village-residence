// Transforma a lista colada (WhatsApp, bloco de notas) em nomes, um por pessoa que vai chegar.
// Puro, sem tela: testes em db/testes/convidados.test.mjs.
(function (raiz) {
  "use strict";
  const NUMEROS = { um: 1, uma: 1, dois: 2, duas: 2, tres: 3, "três": 3, quatro: 4, cinco: 5, seis: 6 };
  const NUM = "(\\d{1,2}|" + Object.keys(NUMEROS).join("|") + ")";
  const PARENTE = "(?:espos[oa]|marido|mulher|namorad[oa]|noiv[oa]|companheir[oa]|filh(?:o|a|inho|inha)s?|crianças?|criancas?|beb[eê]s?|pai|m[aã]e|pais|av[oóô]s?|net[oa]s?|irm[aã](?:o|os|s)?|sogr[oa]s?|prim[oa]s?|ti[oa]s?|bab[aá]|acompanhantes?|adultos?|pessoas?|convidados?|amig[oa]s?)";
  const ARTIGO = "(?:(?:o|a|os|as|seu|sua|seus|suas|meu|minha|mais)\\s+)*";
  // "esposa", "2 filhos", "mais 1 acompanhante", "+2"
  const SO_PARENTE = new RegExp("^\\+?\\s*" + ARTIGO + "(?:" + NUM + "\\s*)?" + PARENTE + "$", "i");
  const SO_MAIS = new RegExp("^(?:\\+|mais)\\s*" + NUM + "$", "i");
  const TOTAL = new RegExp("^" + NUM + "\\s*pessoas?$", "i");
  const IDADE = /^\d{1,2}\s*(?:a|anos?|aninhos?|m|mes|mês|meses)$/i;
  const UNIDADE = /^(?:(?:apto?|ap|apartamento|bloco|bl|casa|torre)\b.*|\p{L}+\s*-?\s*\d{2,4}|\d{2,4})$/iu;
  const CONVERSA = /^(?:bom dia|boa (?:tarde|noite)|oi+|ol[aá]|pessoal|obrigad[oa]|segue.*|lista(?:\s.*)?|convidad[oa]s?(?:\s+(?:d[aoe]s?|confirmad).*)?|confirmad[oa]s?|(?:total|data|hor[aá]rio|local|endere[cç]o|obs|observa[cç][aã]o)\b.*|<?\s*(?:m[ií]dia|imagem|v[ií]deo|[aá]udio|figurinha|arquivo)\b.*(?:ocult|omit|anexad).*|.*mensagem (?:foi )?apagada.*|.*criptografia de ponta.*)[\s!.,:]*$/i;

  function chave(nome) {
    return nome.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/\s+/g, " ").trim();
  }
  function semCabecalho(linha) {
    return linha
      .replace(/[\u00ad\u200b-\u200f\u202a-\u202e\u2060-\u2069\ufeff]/g, "").replace(/[\u00a0\u202f]/g, " ")
      .replace(/^\s*\[[^\]]{6,30}\]\s*[^:]{1,60}:\s*/, "")                                                   // [10:32, 13/12/2026] Fulana: Ana
      .replace(/^\s*\d{1,2}\/\d{1,2}\/\d{2,4},? (?:às )?\d{1,2}:\d{2}(?::\d{2})?\s*[-–]\s*[^:]{1,60}:\s*/, ""); // 13/12/2026 10:32 - Fulana: Ana
  }
  function limpar(linha) {
    return linha
      .replace(/[\p{Extended_Pictographic}\u{1F3FB}-\u{1F3FF}\ufe0f\u20e3]/gu, " ")
      .replace(/^[\s\-–—•·*_>✓✔☑)(.,;]+/, "")
      .replace(/^\d{1,3}\s*(?:[.)\-–—:ºª°]+|\s)\s*(?=\S)/, "")                                               // 1. Ana, 02 - Ana, 3 Ana
      .replace(/[\s\-–—•·*_,;.]+$/, "").replace(/[*_]/g, "").replace(/\s+/g, " ").trim();
  }
  function quantos(t, padrao) { return t ? NUMEROS[t.toLowerCase()] || Number(t) : padrao; }
  // Quantas pessoas a mais o trecho representa; null quando ele não é acompanhante.
  function acompanhantes(t) {
    t = t.trim();
    let m;
    if ((m = t.match(TOTAL))) return Math.max(quantos(m[1], 1) - 1, 0); // "3 pessoas" já conta quem deu o nome
    if ((m = t.match(SO_MAIS)) || (m = t.match(SO_PARENTE))) return quantos(m[1], 1);
    return null;
  }

  // Lê um pedaço que começa por um nome: "Ana +2", "João e esposa", "Rui (3 pessoas)", "Pedro e Maria".
  function lerPessoa(t, pessoas, conferir) {
    let mais = 0, nome = t;
    nome = nome.replace(/\(([^)]*)\)/g, function (tudo, dentro) {
      const d = dentro.trim();
      if (/^acompanhante \d+$/i.test(d)) return tudo; // nome que o próprio sistema gerou
      if (IDADE.test(d) || UNIDADE.test(d)) return " ";
      if (/^(?:\+|\d|mais\b)/i.test(d) || TOTAL.test(d)) { const n = acompanhantes(d); if (n !== null) { mais += n; return " "; } }
      return tudo;
    }).replace(/\s+/g, " ").trim();
    for (let i = 0; i < 4; i++) {
      const m = nome.match(/^(.+?)\s*(?:\s(?:e|com)\s+|\s*\+\s*|\s+(?=(?:mais|\d{1,2})\s))(.+)$/i);
      if (!m) break;
      // "e 2 filhos e esposa": cada trecho precisa ser acompanhante.
      const partes = m[2].split(/\s+e\s+|\s*\+\s*/i), ns = partes.map(function (p) { return acompanhantes(/^\d{1,2}$/.test(p.trim()) ? "+" + p.trim() : p); });
      if (ns.some(function (n) { return n === null; })) break;
      mais += ns.reduce(function (a, b) { return a + b; }, 0); nome = m[1].trim();
    }
    const e = nome.match(/^(.+?)\s+(?:e|\+|&)\s+(.+)$/i);
    if (e && !/\(/.test(nome)) {
      const esq = e[1].split(" ").length, dir = e[2].split(" ").length;
      // "Pedro e Maria", "João Lima e Ana Souza" são duas pessoas; "Ana Silva e Souza" pode ser uma só.
      if (esq === 1 || dir > 1 || !/\se\s/i.test(nome)) { lerPessoa(e[1], pessoas, conferir); lerPessoa(e[2] + (mais ? " +" + mais : ""), pessoas, conferir); return; }
      conferir.push(nome);
    } else if (/^fam[ií]lia\b/i.test(nome)) conferir.push(nome);
    pessoas.push({ nome: nome, mais: Math.min(mais, 20) });
  }

  // Devolve { nomes, repetidos, ignorados, recusados, conferir }. "Ana +2" vira Ana e dois
  // acompanhantes, para a contagem da portaria bater com quem chega.
  function separarNomes(texto) {
    const r = { nomes: [], repetidos: [], ignorados: [], recusados: [], conferir: [] }, vistos = {};
    String(texto || "").split(/\r?\n/).forEach(function (original) {
      const l = semCabecalho(original).trim();
      if (!l) return;
      if (/[❌✖🚫❎👎]/u.test(l) || /^\W*~.+~\W*$/.test(l)) { r.recusados.push(limpar(l.replace(/~/g, ""))); return; }
      const limpa = limpar(l.replace(/~/g, ""));
      if (!limpa) return;
      if (/:$/.test(limpa) || CONVERSA.test(limpa) || CONVERSA.test(l) || !/\p{L}.*\p{L}/u.test(limpa) || limpa.length > 600) { r.ignorados.push(original.trim().slice(0, 60)); return; }
      const pessoas = [];
      limpa.replace(/\sc\/\s*/gi, " com ").split(/[,;/]/).forEach(function (p) {
        p = p.trim().replace(/[\s.]+$/, ""); // sem limpar() aqui: tiraria o número de "2 filhos"
        if (!p) return;
        const ultima = pessoas[pessoas.length - 1];
        // Depois de um nome, "esposo e 2 filhos" são pessoas dele; "5 anos" e "Capri 302" não são gente.
        if (ultima) {
          const ns = p.replace(/^e\s+/i, "").split(/\s+e\s+/i).map(acompanhantes);
          if (ns.every(function (n) { return n !== null; })) { ultima.mais += ns.reduce(function (a, b) { return a + b; }, 0); return; }
          if (IDADE.test(p) || UNIDADE.test(p)) return;
          p = p.replace(/^e\s+/i, "");
        }
        p = limpar(p);
        if (!p) return;
        lerPessoa(p, pessoas, r.conferir);
      });
      pessoas.forEach(function (p) {
        if (!/\p{L}.*\p{L}/u.test(p.nome) || p.nome.length > 100) { r.ignorados.push(p.nome); return; }
        const todos = [p.nome];
        for (let i = 1; i <= Math.min(p.mais, 20); i++) todos.push(p.nome + " (acompanhante " + i + ")");
        todos.forEach(function (n, i) {
          const c = chave(n);
          if (vistos[c]) { if (!i) r.repetidos.push(n); return; }
          vistos[c] = true; r.nomes.push(n);
        });
      });
    });
    return r;
  }

  const api = { separarNomes: separarNomes, chave: chave };
  if (typeof module !== "undefined" && module.exports) module.exports = api;
  else raiz.CONVIDADOS_LISTA = api;
})(typeof window !== "undefined" ? window : globalThis);
