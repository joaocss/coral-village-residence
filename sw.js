// Coral Village Residence — Service Worker (PWA).
// Faz o app instalável funcionar: cacheia a "casca" (abre rápido/offline no básico),
// nunca cacheia a API, e recebe as notificações push (etapa 2).
// Trocar a versao limpa o cache antigo de quem ja tem o app instalado.
const CACHE = "coral-v7";
// Enderecos sem extensao: o site redireciona /painel.html para /painel, e uma
// resposta redirecionada guardada no cache nao serve para navegacao offline.
const SHELL = [
  "/", "/entrar", "/painel", "/definir-senha", "/offline",
  "/estilo.css", "/assets/site.js", "/assets/config.js", "/assets/vendor/supabase.js", "/assets/moradores.js", "/assets/convidados.js", "/manifest.json",
  "/logo-simbolo.svg", "/favicon.svg", "/icon-192.png"
];

self.addEventListener("install", function (e) {
  e.waitUntil(
    caches.open(CACHE).then(function (c) {
      // Um arquivo que falhe nao impede os outros de entrar no cache.
      return Promise.allSettled(SHELL.map(function (u) { return c.add(u); }));
    }).then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener("activate", function (e) {
  e.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.filter(function (k) { return k !== CACHE; }).map(function (k) { return caches.delete(k); }));
    }).then(function () { return self.clients.claim(); })
  );
});

function guardar(req, res) {
  // Endereco com query (ex.: definir-senha?token_hash=...) nao vai para o cache do aparelho.
  if (res && res.ok && !res.redirected && !new URL(req.url).search) {
    const copia = res.clone();
    caches.open(CACHE).then(function (c) { c.put(req, copia); });
  }
  return res;
}

// Pagina, JS, CSS e manifest: rede primeiro, para nunca rodar HTML novo com JS
// velho depois de um deploy; o cache so entra sem conexao.
function redePrimeiro(req, reserva) {
  return fetch(req).then(function (res) { return guardar(req, res); }).catch(function () {
    return caches.match(req).then(function (r) { return r || (reserva ? caches.match(reserva) : undefined); });
  });
}

self.addEventListener("fetch", function (e) {
  const req = e.request;
  const url = new URL(req.url);
  // Nunca intercepta API, outros dominios (Supabase/OpenAI/fontes) ou nao-GET.
  if (req.method !== "GET" || url.origin !== location.origin || url.pathname.indexOf("/api/") === 0) return;
  if (req.mode === "navigate") { e.respondWith(redePrimeiro(req, "/offline")); return; }
  if (/\.(js|css|json)$/.test(url.pathname)) { e.respondWith(redePrimeiro(req)); return; }
  // Imagens, fontes e bibliotecas: cache primeiro, atualiza em segundo plano.
  e.respondWith(caches.match(req).then(function (cached) {
    const net = fetch(req).then(function (res) { return guardar(req, res); }).catch(function () { return cached; });
    return cached || net;
  }));
});

// ---- PUSH (usado na etapa 2; handler já pronto) ----
self.addEventListener("push", function (e) {
  let d = {};
  try { d = e.data ? e.data.json() : {}; } catch (err) { d = { body: e.data ? e.data.text() : "" }; }
  const title = d.title || "Coral Village Residence";
  const options = {
    body: d.body || "", icon: "/icon-192.png", badge: "/icon-192.png",
    data: { url: d.url || "/painel" }, tag: d.tag || undefined, renotify: !!d.tag
  };
  e.waitUntil(self.registration.showNotification(title, options));
});

// O site redireciona /painel.html para /painel: compara so o caminho, sem .html.
function semHtml(u) { return u.pathname.replace(/\.html$/, ""); }

self.addEventListener("notificationclick", function (e) {
  e.notification.close();
  const bruto = (e.notification.data && e.notification.data.url) || "/painel";
  const destino = new URL(bruto, self.location.origin);
  const alvo = semHtml(destino) + destino.search + destino.hash;
  e.waitUntil(clients.matchAll({ type: "window", includeUncontrolled: true }).then(function (lista) {
    for (var i = 0; i < lista.length; i++) {
      const c = lista[i];
      if (semHtml(new URL(c.url)) === semHtml(destino) && "focus" in c) {
        return c.focus().then(function (janela) {
          // Sem # nem ?, navegar recarregaria a pagina e apagaria o que a pessoa digitava.
          if (!destino.hash && !destino.search) return undefined;
          return janela && janela.navigate ? janela.navigate(alvo).catch(function () {}) : undefined;
        });
      }
    }
    if (clients.openWindow) return clients.openWindow(alvo);
  }));
});
