// Coral Village Residence — Service Worker (PWA).
// Faz o app instalável funcionar: cacheia a "casca" (abre rápido/offline no básico),
// nunca cacheia a API, e recebe as notificações push (etapa 2).
const CACHE = "coral-v1";
const SHELL = [
  "/", "/index.html", "/entrar.html", "/painel.html", "/definir-senha.html",
  "/estilo.css", "/manifest.json", "/logo-simbolo.svg", "/favicon.svg", "/icon-192.png"
];

self.addEventListener("install", function (e) {
  e.waitUntil(
    caches.open(CACHE).then(function (c) { return c.addAll(SHELL).catch(function () {}); })
      .then(function () { return self.skipWaiting(); })
  );
});

self.addEventListener("activate", function (e) {
  e.waitUntil(
    caches.keys().then(function (keys) {
      return Promise.all(keys.filter(function (k) { return k !== CACHE; }).map(function (k) { return caches.delete(k); }));
    }).then(function () { return self.clients.claim(); })
  );
});

self.addEventListener("fetch", function (e) {
  const req = e.request;
  const url = new URL(req.url);
  // Nunca intercepta API, outros domínios (Supabase/OpenAI/fontes) ou não-GET.
  if (req.method !== "GET" || url.origin !== location.origin || url.pathname.indexOf("/api/") === 0) return;
  // Navegação de página: rede primeiro; sem rede, cai no cache (ou no index).
  if (req.mode === "navigate") {
    e.respondWith(fetch(req).catch(function () {
      return caches.match(req).then(function (r) { return r || caches.match("/index.html"); });
    }));
    return;
  }
  // Estáticos: cache primeiro, atualiza em segundo plano (stale-while-revalidate).
  e.respondWith(caches.match(req).then(function (cached) {
    const net = fetch(req).then(function (res) {
      if (res && res.ok) { const copy = res.clone(); caches.open(CACHE).then(function (c) { c.put(req, copy); }); }
      return res;
    }).catch(function () { return cached; });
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
    data: { url: d.url || "/painel.html" }, tag: d.tag || undefined, renotify: !!d.tag
  };
  e.waitUntil(self.registration.showNotification(title, options));
});

self.addEventListener("notificationclick", function (e) {
  e.notification.close();
  const alvo = (e.notification.data && e.notification.data.url) || "/painel.html";
  e.waitUntil(clients.matchAll({ type: "window", includeUncontrolled: true }).then(function (lista) {
    for (var i = 0; i < lista.length; i++) {
      if (lista[i].url.indexOf(alvo) > -1 && "focus" in lista[i]) return lista[i].focus();
    }
    if (clients.openWindow) return clients.openWindow(alvo);
  }));
});
