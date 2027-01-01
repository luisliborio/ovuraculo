// Deixa o app abrir sem internet. Só guarda os arquivos do próprio site: os
// registros ficam no banco do aparelho e nunca passam por aqui.
const CACHE = 'ovuraculo';
const ESPERA = 5000;

// O endereço sem "?v=...": cada arquivo tem uma só cópia guardada, a última.
const semVersao = (url) => url.split('?')[0];

self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));

// Busca na internet; se falhar ou demorar demais, usa a cópia guardada.
async function buscar(e) {
  const cache = await caches.open(CACHE);
  const guardada = await cache.match(semVersao(e.request.url));
  // "no-cache": pergunta sempre ao site se mudou. Sem isso o navegador repete
  // por 10 minutos o arquivo antigo, e uma versão nova parece não ter saído.
  const rede = fetch(e.request, { cache: 'no-cache' }).then((r) => {
    // A página só é guardada depois que o app abriu (veja "message"): assim a
    // cópia nunca aponta para um programa que ainda não foi baixado.
    if (r.ok && e.request.mode !== 'navigate') {
      e.waitUntil(cache.put(semVersao(e.request.url), r.clone()));
    }
    // Programa de uma versão que já saiu do site: vale a cópia guardada.
    return r.ok ? r : guardada ?? r;
  });
  if (!guardada) return rede;
  const demora = new Promise((ok) => setTimeout(() => ok(guardada), ESPERA));
  return Promise.race([rede.catch(() => guardada), demora]);
}

self.addEventListener('fetch', (e) => {
  const mesmoSite = new URL(e.request.url).origin === self.location.origin;
  // "no-store" é a página procurando versão nova: a cópia guardada não serve.
  if (e.request.method === 'GET' && mesmoSite && e.request.cache !== 'no-store') {
    e.respondWith(buscar(e));
  }
});

// O app abriu e manda a lista do que usou: guarda tudo para abrir sem internet.
self.addEventListener('message', (e) => {
  const guardar = async () => {
    const cache = await caches.open(CACHE);
    await Promise.all(e.data.map(async (u) => {
      const chave = semVersao(u);
      if (await cache.match(chave)) return;
      const r = await fetch(u).catch(() => null);
      if (r?.ok) await cache.put(chave, r);
    }));
    const pagina = await fetch(self.registration.scope, { cache: 'no-cache' });
    if (!pagina.ok) return;
    const versao = (await pagina.clone().text()).match(/data-versao="([\d.]+)"/)?.[1];
    const url = (programa) => `${self.registration.scope}${programa}.${versao}.js`;
    for (const p of ['flutter_bootstrap', 'main.dart']) {
      if (versao && !(await cache.match(url(p)))) return;
    }
    await cache.put(self.registration.scope, pagina);
    // Os programas das outras versões (main.dart.0.4.1.js) não servem mais.
    for (const r of await cache.keys()) {
      if (/\.\d+\.\d+\.\d+\.js$/.test(r.url) && !r.url.endsWith(`.${versao}.js`)) await cache.delete(r);
    }
  };
  e.waitUntil(guardar().catch(() => {}));
});

// Lembrete diário. O iPhone exige que toda notificação recebida seja mostrada.
self.addEventListener('push', (e) => {
  let n = {};
  try { n = e.data.json().notification; } catch { /* mostra o texto padrão */ }
  e.waitUntil(self.registration.showNotification(n.title ?? 'Ovuráculo', {
    body: n.body ?? 'Como foi hoje? Toque para registrar.',
    tag: 'lembrete',
    lang: 'pt-BR',
    icon: 'icons/Icon-192.png',
  }));
});

self.addEventListener('notificationclick', (e) => {
  e.notification.close();
  const abrir = async () => {
    const janelas = await self.clients.matchAll({ type: 'window', includeUncontrolled: true });
    // Uma aba com link de leitura (#v=...) não é o app.
    const app = janelas.find((j) => !j.url.includes('#v='));
    return app ? app.focus() : self.clients.openWindow(self.registration.scope);
  };
  e.waitUntil(abrir());
});
