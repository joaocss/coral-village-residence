// Coral Village Residence — Worker (Cloudflare).
// Serve o site estático (binding ASSETS) e roda a API do Coral Assist em /api/chat.
//
// Fluxo do /api/chat: embedding da pergunta (OpenAI) -> busca no Supabase
// (pgvector) -> resposta baseada só nos trechos, citando a fonte. Sem trecho
// relevante, responde { resposta: null } e o site mostra "não sei" — nunca inventa.
//
// Secrets (Cloudflare > Worker > Settings > Variables and Secrets):
//   OPENAI_API_KEY        chave da OpenAI
//   SUPABASE_URL          https://<projeto>.supabase.co
//   SUPABASE_SERVICE_KEY  chave secreta (sb_secret_ ou service_role)
// Opcionais: MODELO_CHAT, MODELO_EMBEDDING, ORIGEM_PERMITIDA

const MODELO_CHAT_PADRAO = "gpt-4o-mini";
const MODELO_EMBEDDING_PADRAO = "text-embedding-3-small";
const QTD_TRECHOS = 5;
const LIMITE_SIMILARIDADE = 0.35;
const MAX_CARACTERES_PERGUNTA = 500;

const INSTRUCAO_SISTEMA = [
  "Você é o Coral Assist, assistente do condomínio Coral Village Residence.",
  "Responda SOMENTE com base nos TRECHOS fornecidos abaixo.",
  "Se a resposta não estiver nos trechos, diga que não encontrou essa informação",
  "e oriente falar com a administração pelo WhatsApp (79) 98149-4415 ou com a",
  "portaria pelo (79) 99105-8273. Nunca invente dados, valores, prazos ou regras.",
  "Escreva em português do Brasil, de forma direta e cordial.",
  "Formate a resposta em HTML simples usando apenas <p>, <ul>, <li> e <strong>.",
  "Não inclua a citação da fonte no corpo — ela é adicionada separadamente."
].join(" ");

function responderJson(dados, status, origem) {
  return new Response(JSON.stringify(dados), {
    status: status,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Access-Control-Allow-Origin": origem,
      "Cache-Control": "no-store"
    }
  });
}

function tratarOptions(env) {
  const origem = env.ORIGEM_PERMITIDA || "*";
  return new Response(null, {
    status: 204,
    headers: {
      "Access-Control-Allow-Origin": origem,
      "Access-Control-Allow-Methods": "POST, OPTIONS",
      "Access-Control-Allow-Headers": "Content-Type",
      "Access-Control-Max-Age": "86400"
    }
  });
}

async function tratarChat(request, env) {
  const origem = env.ORIGEM_PERMITIDA || "*";

  if (!env.OPENAI_API_KEY || !env.SUPABASE_URL || !env.SUPABASE_SERVICE_KEY) {
    return responderJson({ erro: "backend não configurado" }, 500, origem);
  }

  let pergunta;
  try {
    const corpo = await request.json();
    pergunta = (corpo && corpo.pergunta ? String(corpo.pergunta) : "").trim();
  } catch (e) {
    return responderJson({ erro: "requisição inválida" }, 400, origem);
  }
  if (!pergunta) return responderJson({ erro: "pergunta vazia" }, 400, origem);
  if (pergunta.length > MAX_CARACTERES_PERGUNTA) {
    pergunta = pergunta.slice(0, MAX_CARACTERES_PERGUNTA);
  }

  try {
    // 1) Embedding da pergunta
    const emb = await fetch("https://api.openai.com/v1/embeddings", {
      method: "POST",
      headers: {
        "Authorization": "Bearer " + env.OPENAI_API_KEY,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        model: env.MODELO_EMBEDDING || MODELO_EMBEDDING_PADRAO,
        input: pergunta
      })
    });
    if (!emb.ok) throw new Error("embedding " + emb.status);
    const embJson = await emb.json();
    const vetor = embJson.data[0].embedding;

    // 2) Busca dos trechos no Supabase (função pgvector buscar_documentos)
    const busca = await fetch(env.SUPABASE_URL + "/rest/v1/rpc/buscar_documentos", {
      method: "POST",
      headers: {
        "apikey": env.SUPABASE_SERVICE_KEY,
        "Authorization": "Bearer " + env.SUPABASE_SERVICE_KEY,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        consulta_embedding: vetor,
        qtd: QTD_TRECHOS,
        limite_similaridade: LIMITE_SIMILARIDADE,
        niveis: ["publico"]
      })
    });
    if (!busca.ok) throw new Error("supabase " + busca.status);
    const trechos = await busca.json();

    if (!Array.isArray(trechos) || trechos.length === 0) {
      return responderJson({ resposta: null }, 200, origem);
    }

    // 3) Contexto e fontes distintas
    const contexto = trechos
      .map(function (t, i) {
        return "[" + (i + 1) + "] (" + (t.fonte || "documento") + ")\n" + t.conteudo;
      })
      .join("\n\n");

    const fontes = [];
    trechos.forEach(function (t) {
      if (t.fonte && fontes.indexOf(t.fonte) === -1) fontes.push(t.fonte);
    });
    const fonte = fontes.slice(0, 2).join(" · ");

    // 4) Geração da resposta
    const chat = await fetch("https://api.openai.com/v1/chat/completions", {
      method: "POST",
      headers: {
        "Authorization": "Bearer " + env.OPENAI_API_KEY,
        "Content-Type": "application/json"
      },
      body: JSON.stringify({
        model: env.MODELO_CHAT || MODELO_CHAT_PADRAO,
        temperature: 0.2,
        max_tokens: 600,
        messages: [
          { role: "system", content: INSTRUCAO_SISTEMA },
          { role: "user", content: "TRECHOS:\n" + contexto + "\n\nPERGUNTA: " + pergunta }
        ]
      })
    });
    if (!chat.ok) throw new Error("chat " + chat.status);
    const chatJson = await chat.json();
    const texto = (chatJson.choices &&
      chatJson.choices[0] &&
      chatJson.choices[0].message &&
      chatJson.choices[0].message.content
      ? chatJson.choices[0].message.content
      : "").trim();

    if (!texto) return responderJson({ resposta: null }, 200, origem);
    return responderJson({ resposta: texto, fonte: fonte }, 200, origem);
  } catch (e) {
    return responderJson({ erro: "falha ao consultar", detalhe: String(e.message || e) }, 500, origem);
  }
}

export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    if (url.pathname === "/api/status") {
      // Diagnóstico: diz quais secrets estão presentes (sem revelar valores).
      return responderJson({
        openai: !!env.OPENAI_API_KEY,
        supabase_url: !!env.SUPABASE_URL,
        supabase_key: !!env.SUPABASE_SERVICE_KEY,
        url_valor: env.SUPABASE_URL || null
      }, 200, env.ORIGEM_PERMITIDA || "*");
    }
    if (url.pathname === "/api/chat") {
      if (request.method === "OPTIONS") return tratarOptions(env);
      if (request.method === "POST") return tratarChat(request, env);
      return responderJson({ erro: "método não permitido" }, 405, env.ORIGEM_PERMITIDA || "*");
    }
    // Tudo mais: site estático
    return env.ASSETS.fetch(request);
  }
};
