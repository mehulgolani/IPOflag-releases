/* Always tries the internet first; falls back to the last saved copy. The app itself lies in w-…/, where a file never changes,
   so its saved copy is used at once. */
const BOX = 'ipo-flag-2', APP = 'ipo-flag-app';
self.addEventListener('install', () => self.skipWaiting());
self.addEventListener('activate', (e) => e.waitUntil(Promise.all([self.clients.claim(), caches.delete('ipo-flag-1')])));
const app = (path) => path.match(/\/(w-\w+)\//)?.[1];
async function own(req, key) {
  const box = await caches.open(APP), had = await box.match(key);
  if (had) return had;
  const res = await fetch(req);
  if (res.ok) {
    await box.put(key, res.clone());
    const now = app(key);
    if (key.endsWith('/flutter_bootstrap.js')) for (const old of await box.keys()) if (app(old.url) !== now) box.delete(old); // the version before
  }
  return res;
}
self.addEventListener('fetch', (e) => {
  const url = new URL(e.request.url);
  if (e.request.method !== 'GET' || url.origin !== location.origin || url.pathname.endsWith('.apk')) return;
  const key = url.origin + url.pathname;
  if (app(key)) return e.respondWith(own(e.request, key));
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
