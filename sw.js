/* Grammar Daily service worker. Makes the site work offline.
   Pages and lesson data: try the network first (so updates show up), fall back to the saved copy.
   Fonts and icons: saved copy first. Build: ad78742633 */
const CACHE = 'grammar-daily-ad78742633';
const abs = p => new URL(p, self.registration.scope).href;
const SHELL = ['./', 'index.html', 'app.html', 'privacy.html', 'terms.html', 'refund.html', 'cookies.html', 'licenses.html', '404.html', 'data.json', 'manifest.webmanifest',
  'fonts/fonts.css', 'fonts/bricolage-grotesque-latin-600-normal.woff2', 'fonts/bricolage-grotesque-latin-800-normal.woff2',
  'fonts/atkinson-hyperlegible-latin-400-normal.woff2', 'fonts/atkinson-hyperlegible-latin-700-normal.woff2',
  'icons/icon-192.png', 'icons/icon-512.png', 'icons/apple-touch-icon.png', 'icons/favicon-32.png', 'icons/logo.svg'].map(abs);

self.addEventListener('install', e => {
  e.waitUntil(caches.open(CACHE).then(c => c.addAll(SHELL)).then(() => self.skipWaiting()));
});
self.addEventListener('activate', e => {
  e.waitUntil(caches.keys().then(ks => Promise.all(ks.filter(k => k.startsWith('grammar-daily-') && k !== CACHE).map(k => caches.delete(k)))).then(() => self.clients.claim()));
});

function withTimeout(p, ms) {
  return new Promise((res, rej) => { const t = setTimeout(() => rej(new Error('timeout')), ms); p.then(v => { clearTimeout(t); res(v); }, e => { clearTimeout(t); rej(e); }); });
}
async function networkFirst(req) {
  const cache = await caches.open(CACHE);
  try {
    const r = await withTimeout(fetch(req), 4000);
    if (r && r.ok && r.type === 'basic') { const u = new URL(req.url); cache.put(u.origin + u.pathname, r.clone()); }
    return r;
  } catch (err) {
    const hit = await cache.match(req, { ignoreSearch: true });
    if (hit) return hit;
    if (req.mode === 'navigate') {
      const u = new URL(req.url);
      const home = await cache.match(abs(u.href === abs('./') ? 'index.html' : 'app.html'));
      if (home) return home;
    }
    throw err;
  }
}
async function cacheFirst(req) {
  const cache = await caches.open(CACHE);
  const hit = await cache.match(req);
  if (hit) return hit;
  const r = await fetch(req);
  if (r && r.ok && r.type === 'basic') cache.put(req, r.clone());
  return r;
}
self.addEventListener('fetch', e => {
  const req = e.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);
  if (url.origin !== location.origin) return;
  if (/\/(fonts|icons)\//.test(url.pathname)) { e.respondWith(cacheFirst(req)); return; }
  e.respondWith(networkFirst(req));
});
