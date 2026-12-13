// Procura moradores no cadastro pelo nome: o que a IA leu na etiqueta e o que o porteiro digita.
// Testes: node --test db/testes/moradores.test.mjs
(function (raiz) {
  const LIGACAO = ["de", "da", "do", "das", "dos", "di", "du", "e"];
  const RUIDO = ["sr", "sra", "dr", "dra", "ac", "apto", "apt", "ap", "bloco", "bl", "blc", "destinatario", "recebedor"];

  function limpar(t) {
    return String(t || "").toLowerCase().normalize("NFD").replace(/[̀-ͯ]/g, "")
      .replace(/[^a-z0-9]+/g, " ").trim();
  }
  function palavras(nome) {
    return limpar(nome).replace(/[0-9]+/g, " ").split(" ")
      .filter(function (p) { return p && LIGACAO.indexOf(p) < 0 && RUIDO.indexOf(p) < 0; });
  }
  // Grafias que soam igual: Thiago e Tiago, Luiz e Luis, Raphael e Rafael, Walter e Valter.
  function som(p) {
    return p.replace(/ph/g, "f").replace(/h/g, "").replace(/z/g, "s").replace(/y/g, "i")
      .replace(/w/g, "v").replace(/k/g, "c").replace(/(.)\1+/g, "$1");
  }
  function distancia(a, b) {
    let ant = Array.from({ length: b.length + 1 }, function (_, i) { return i; });
    for (let i = 1; i <= a.length; i++) {
      const lin = [i];
      for (let j = 1; j <= b.length; j++)
        lin[j] = Math.min(ant[j] + 1, lin[j - 1] + 1, ant[j - 1] + (a[i - 1] === b[j - 1] ? 0 : 1));
      ant = lin;
    }
    return ant[b.length];
  }
  // 1 = mesma palavra; menos que isso = parecida (letra trocada na leitura ou nome cortado na etiqueta).
  function semelhanca(lida, cadastrada, ultima) {
    if (som(lida) === som(cadastrada)) return 1;
    if (ultima && lida.length >= 3 && cadastrada.indexOf(lida) === 0) return 0.8;
    const menor = Math.min(lida.length, cadastrada.length);
    if (menor >= 5 && distancia(lida, cadastrada) <= (menor >= 8 ? 2 : 1)) return 0.8;
    return 0;
  }

  function comparar(lidas, cadastradas) {
    const livres = cadastradas.slice();
    const c = { iguais: 0, parecidas: 0, sobrou: 0 };
    lidas.forEach(function (l, i) {
      let melhor = -1, valor = 0;
      livres.forEach(function (p, j) {
        const s = l.length === 1 ? (p[0] === l ? 0.1 : 0) : semelhanca(l, p, i === lidas.length - 1);
        if (s > valor) { valor = s; melhor = j; }
      });
      if (melhor < 0) { c.sobrou++; return; }
      livres.splice(melhor, 1);
      if (valor === 1) c.iguais++; else if (valor > 0.5) c.parecidas++;
    });
    c.faltaram = livres.length;
    c.primeiro = som(lidas[0]) === som(cadastradas[0]);
    return c;
  }

  // A portaria recebe só se há e-mail; a gestão, o endereço.
  function temEmail(m) { return m.email || m.tem_email; }

  // Só o nome idêntico na mesma unidade é cadastro repetido. "Maria Santos" e "Maria Clara
  // Santos" podem ser mãe e filha.
  function juntarRepetidos(lista) {
    const vistos = {}, saida = [];
    lista.forEach(function (c) {
      const chave = c.m.unidade_id + "|" + c.palavras.map(som).join(" ");
      if (!(chave in vistos)) { vistos[chave] = saida.length; saida.push(c); }
      else if (!temEmail(saida[vistos[chave]].m) && temEmail(c.m)) saida[vistos[chave]] = c;
    });
    return saida;
  }

  // Devolve { morador } só quando todo o nome da etiqueta bate com uma única pessoa. Na dúvida
  // devolve { candidatos }: o vínculo manda e-mail, e errar a pessoa é pior que pedir um toque.
  // naUnidade: a lista já é só da unidade lida na etiqueta, então basta o primeiro nome.
  function casar(nome, moradores, naUnidade) {
    const lidas = palavras(nome), nada = { morador: null, candidatos: [] };
    if (!lidas.length || lidas[0].length < 2) return nada;
    const lista = juntarRepetidos((moradores || []).map(function (m) {
      const p = palavras(m.nome);
      return p.length ? Object.assign({ m: m, palavras: p }, comparar(lidas, p)) : null;
    }).filter(Boolean));
    const ordenar = function (a, b) {
      return (b.iguais + b.parecidas * 0.8) - (a.iguais + a.parecidas * 0.8) || a.sobrou - b.sobrou || a.faltaram - b.faltaram; };

    let certos = lista.filter(function (c) { return c.primeiro && !c.sobrou && c.iguais >= (naUnidade ? 1 : 2); });
    if (naUnidade) {
      const inteiros = certos.filter(function (c) { return !c.faltaram && !c.parecidas; });
      if (inteiros.length === 1) certos = inteiros;
    }
    if (certos.length === 1) return { morador: certos[0].m, candidatos: [] };
    const duvida = certos.length ? certos
      : lista.filter(function (c) { return c.iguais + c.parecidas >= (naUnidade ? 1 : 2); });
    return { morador: null, candidatos: duvida.sort(ordenar).slice(0, 6).map(function (c) { return c.m; }) };
  }

  // Busca de quem digita: começo de qualquer nome, do bloco ou do apartamento ("joa cos", "capri 307").
  function buscar(texto, moradores, limite) {
    const termos = limpar(texto).split(" ").filter(function (p) { return p && LIGACAO.indexOf(p) < 0; });
    if (termos.join("").length < 2) return [];
    return (moradores || []).map(function (m) {
      const nome = limpar(m.nome).split(" "), tudo = nome.concat(limpar(m.unidade).split(" "));
      const serve = termos.every(function (t) { return tudo.some(function (p) { return p.indexOf(t) === 0; }); });
      return serve ? { m: m, ordem: nome[0].indexOf(termos[0]) === 0 ? 0 : 1 } : null;
    }).filter(Boolean).sort(function (a, b) { return a.ordem - b.ordem || limpar(a.m.nome).localeCompare(limpar(b.m.nome)); })
      .slice(0, limite || 6).map(function (x) { return x.m; });
  }

  const api = { casar: casar, buscar: buscar };
  if (typeof module !== "undefined" && module.exports) module.exports = api; else raiz.MORADORES_BUSCA = api;
})(typeof window !== "undefined" ? window : globalThis);
