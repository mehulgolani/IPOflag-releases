/* Always tries the internet first; falls back to the last saved copy. */
const BOX = 'ipo-flag-1';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(self.clients.claim()));
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin) return;
  const key = url.origin + url.pathname;
  /* The page names the version of the other files, so the phone's own copy of it is never used without asking the site */
  const ask = e.request.mode === 'navigate' ? new Request(e.request, { cache: 'no-cache' }) : e.request;
  e.respondWith(fetch(ask).then(async (res) => {
    if (res.ok) (await caches.open(BOX)).put(key, res.clone());
    return res;
  }).catch(async () => {
    const old = await caches.match(key);
    if (!old) return Response.error();
    const headers = new Headers(old.headers);
    headers.set('x-saved', '1');
    return new Response(old.body, { status: old.status, headers });
  }));
});
