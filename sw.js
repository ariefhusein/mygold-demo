const CACHE_NAME = 'mygold-id-v2.17';
const ASSETS = [
  './',
  './index.html',
  './manifest.json',
  './privacy.html',
  './vendor/tailwind.css',
  './vendor/chart-4.4.1.min.js',
  './vendor/inter-latin.woff2',
  './icon-180.png',
  './icon-192.png',
  './icon-512.png',
  './icon-512-maskable.png'
];

self.addEventListener('install', (event) => {
  event.waitUntil(
    caches.open(CACHE_NAME).then((cache) => cache.addAll(ASSETS)).then(() => self.skipWaiting())
  );
});

self.addEventListener('activate', (event) => {
  event.waitUntil(
    caches.keys().then((keys) =>
      Promise.all(keys.filter((k) => k !== CACHE_NAME).map((k) => caches.delete(k)))
    ).then(() => self.clients.claim())
  );
});

self.addEventListener('fetch', (event) => {
  const req = event.request;
  if (req.method !== 'GET') return;
  const url = new URL(req.url);

  // Network-first for prices, navigation, and manifest so updates appear immediately
  if (
    req.mode === 'navigate' ||
    url.pathname.endsWith('prices.json') ||
    url.pathname.endsWith('manifest.json') ||
    url.pathname.endsWith('index.html')
  ) {
    // 'no-cache' = selalu tanya server, supaya versi baru muncul tanpa menunggu cache 10 menit
    // Alamat harga memakai ?t=... yang selalu berubah; simpan satu salinan saja
    const key = url.pathname.endsWith('prices.json') ? url.origin + url.pathname : req;
    event.respondWith(
      fetch(new Request(req, { cache: 'no-cache' }))
        .then((res) => {
          if (res && res.ok) {
            const clone = res.clone();
            caches.open(CACHE_NAME).then((cache) => cache.put(key, clone));
          }
          return res;
        })
        .catch(() => caches.match(key).then((c) => c || caches.match('./index.html')))
    );
    return;
  }

  // Cache-first for static icons & assets
  event.respondWith(
    caches.match(req).then((cached) => {
      if (cached) return cached;
      return fetch(req).then((res) => {
        if (res && res.ok && url.origin === self.location.origin) {
          const clone = res.clone();
          caches.open(CACHE_NAME).then((cache) => cache.put(req, clone));
        }
        return res;
      });
    })
  );
});
