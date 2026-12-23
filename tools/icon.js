/* The app icon. Draws every size the site and the Android app use:
   NODE_PATH=$(npm root -g) node tools/icon.js   (needs Playwright, and the internet for the Outfit font) */
const { chromium } = require('playwright'), path = require('path');
const root = path.join(__dirname, '..'), site = path.join(root, 'site/icons/'), android = path.join(root, 'android/app/src/main/res/drawable-nodpi/');

const back = 'linear-gradient(155deg, #fafefb 0%, #e9f8ef 55%, #d7f1e3 100%)';
const grid = `<path d="${[12.5, 25, 37.5, 50, 62.5, 75, 87.5].map((n) => `M${n} 0V100M0 ${n}H100`).join('')}" stroke="#0a7a4e" stroke-opacity=".075" stroke-width=".6"/>`;
const arrow = 'M43.12 54.46L63.11 36.30L69.87 42.23L83.98 29.59L82.22 27.65L90.33 26.24L88.86 34.41L86.92 32.65L69.87 47.94L63.11 42.06L49.29 54.46z';
/* FLAG's x puts its left edge exactly under the edge of the I. No extra letter spacing */
const word = `<defs><linearGradient id="g" gradientUnits="userSpaceOnUse" x1="17" y1="54" x2="84" y2="26"><stop offset="0" stop-color="#0a7a4e"/><stop offset="1" stop-color="#2cc587"/></linearGradient>
<mask id="cut" maskUnits="userSpaceOnUse" x="0" y="0" width="100" height="100"><rect width="100" height="100" fill="#fff"/><path d="${arrow}"/><path d="M48.11 55.52L63.11 42.06L64.46 43.59L49.47 57.05z"/><path d="M73.10 45.06L88.10 31.59L89.45 33.12L74.46 46.59z"/></mask>
<clipPath id="ip"><rect width="51.7" height="100"/></clipPath></defs>
<g clip-path="url(#ip)"><text x="49.7" y="54.3" font-size="40" font-weight="600" letter-spacing=".2" text-anchor="middle" fill="url(#g)">IPO</text></g>
<circle cx="68.4" cy="40.2" r="12.1" fill="none" stroke="url(#g)" stroke-width="5" mask="url(#cut)"/>
<path d="${arrow}" fill="#0b3a28"/>
<text x="17.29" y="73.5" font-size="15.8" font-weight="700" fill="#0b3a28">FLAG</text>`;
const svg = (art, scale = 1) => `<svg viewBox="0 0 100 100" font-family="Outfit" style="position:absolute;inset:0;width:100%;height:100%;transform:scale(${scale})">${art}</svg>`;

(async () => {
  const browser = await chromium.launch();
  const draw = async (file, size, art, background = back) => {
    const page = await browser.newPage({ viewport: { width: size, height: size } });
    await page.setContent(`<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Outfit:wght@600;700&display=block"><body style="margin:0;background:${background}">${art}`, { waitUntil: 'networkidle' });
    await page.evaluate(() => document.fonts.ready);
    if (!await page.evaluate(() => [...document.fonts].some((f) => f.status === 'loaded')) && art.includes('<text')) throw new Error('The Outfit font did not load');
    await page.screenshot({ path: file, omitBackground: background === 'transparent' });
    await page.close();
  };
  await Promise.all([
    ...[180, 192, 512].map((n) => draw(`${site}${n}.png`, n, svg(grid + word))),
    draw(`${site}mask.png`, 512, svg(grid) + svg(word, .8)),
    draw(`${android}icon_back.png`, 432, svg(grid)),
    draw(`${android}icon_front.png`, 432, svg(word, .65), 'transparent'),
  ]);
  await browser.close();
})();
