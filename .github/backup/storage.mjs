// Baixa todos os arquivos de todos os buckets do Storage para uma pasta.
// Usa SUPABASE_URL e SUPABASE_SERVICE_KEY do ambiente. Uso: node storage.mjs pasta
import { mkdir, writeFile } from "node:fs/promises";
import { dirname, join } from "node:path";

const url = (process.env.SUPABASE_URL || "").replace(/\/$/, "");
const chave = process.env.SUPABASE_SERVICE_KEY || "";
const pasta = process.argv[2];
if (!url || !chave || !pasta) { console.error("Uso: SUPABASE_URL e SUPABASE_SERVICE_KEY no ambiente e node storage.mjs pasta"); process.exit(2); }
const cab = { Authorization: "Bearer " + chave, apikey: chave };

async function pedir(caminho, opcoes) {
  const r = await fetch(url + "/storage/v1" + caminho, { ...opcoes, headers: { ...cab, ...(opcoes && opcoes.headers) } });
  if (!r.ok) throw new Error(caminho.split("?")[0] + " respondeu " + r.status);
  return r;
}

// Pagina a listagem; item sem id e pasta.
async function listar(bucket, prefixo) {
  const arquivos = [];
  for (let offset = 0; ; offset += 100) {
    const r = await pedir("/object/list/" + encodeURIComponent(bucket), {
      method: "POST", headers: { "Content-Type": "application/json" },
      body: JSON.stringify({ prefix: prefixo, limit: 100, offset, sortBy: { column: "name", order: "asc" } })
    });
    const itens = await r.json();
    for (const i of itens) {
      const caminho = prefixo ? prefixo + "/" + i.name : i.name;
      if (i.id) arquivos.push(caminho); else arquivos.push(...await listar(bucket, caminho));
    }
    if (itens.length < 100) return arquivos;
  }
}

const buckets = await (await pedir("/bucket")).json();
await mkdir(pasta, { recursive: true });
await writeFile(join(pasta, "buckets.json"), JSON.stringify(buckets, null, 1));
let total = 0;
for (const b of buckets) {
  const nomes = await listar(b.name, "");
  for (const n of nomes) {
    if (n.split("/").includes("..")) continue;
    const r = await pedir("/object/authenticated/" + encodeURIComponent(b.name) + "/" + n.split("/").map(encodeURIComponent).join("/"));
    const destino = join(pasta, "arquivos", b.name, n);
    await mkdir(dirname(destino), { recursive: true });
    await writeFile(destino, Buffer.from(await r.arrayBuffer()));
    total++;
  }
  console.log("bucket " + b.name + ": " + nomes.length + " arquivo(s)");
}
console.log("Storage: " + buckets.length + " bucket(s), " + total + " arquivo(s)");
