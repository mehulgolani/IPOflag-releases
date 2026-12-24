/* Runs before anything else on the page. */
if (window.IPOFlagApp) location.replace('v1.html' + location.hash); // version 1 of the Android app shows the website, and works only with the old one

/* The website before 2.2 kept everything under plain names. The new one reads the same things under "flutter.", as text inside text.
   They move over once, so that no PAN stays behind where Remove can't reach it. */
else try {
  for (const k of ['applied', 'kinds', 'bells', 'order', 'view', 'look', 'pans']) {
    const old = localStorage.getItem(k);
    if (old === null) continue;
    if (localStorage.getItem('flutter.' + k) === null) localStorage.setItem('flutter.' + k, JSON.stringify(old));
    localStorage.removeItem(k);
  }
} catch { /* private window */ }

addEventListener('flutter-first-frame', () => document.getElementById('wait')?.remove());
if ('serviceWorker' in navigator) navigator.serviceWorker.register('sw.js');

/* A page can stay open for days. Someone who comes back after a while gets the newest version. */
const mine = () => document.querySelector('script[src$="flutter_bootstrap.js"]').getAttribute('src');
let left = 0;
document.addEventListener('visibilitychange', async () => {
  if (document.hidden) { left = Date.now(); return; }
  if (!left || Date.now() - left < 600000) return;
  try {
    const now = (await (await fetch('./', { cache: 'no-cache' })).text()).match(/w-\w+\/flutter_bootstrap\.js/)?.[0];
    if (now && now !== mine()) location.reload();
  } catch { /* offline */ }
});
