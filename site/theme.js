/* Runs before the page shows, so a dark theme never flashes white. The new website keeps its things under "flutter.", as text inside text */
try {
  const now = localStorage.getItem('flutter.look');
  const l = JSON.parse(now ? JSON.parse(now) : localStorage.getItem('look')) || {};
  if (l.theme === 'Dark') document.documentElement.dataset.theme = 'Dark';
} catch { /* first visit */ }
